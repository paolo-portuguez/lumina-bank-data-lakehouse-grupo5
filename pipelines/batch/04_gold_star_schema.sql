-- ============================================================================
-- CAPA GOLD (DATA WAREHOUSE): Modelo Estrella Analítico en `lumina_gold`
-- Materializa 4 Dimensiones Conformadas + 4 Tablas de Hechos (Verticales I-IV)
-- Ejecuta ZERO-COPY JOINs directos en multi-región US con:
--   - bigquery-public-data.google_trends.top_terms
--   - bigquery-public-data.sec_quarterly_financials.quick_summary
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. DIMENSIONES CONFORMADAS
-- ----------------------------------------------------------------------------

-- 1.1 Dimensión Tiempo + Calendario de Eventos y Señal EDI
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_tiempo` AS
SELECT
  fecha_id,
  fecha,
  EXTRACT(YEAR FROM fecha) AS anio,
  EXTRACT(MONTH FROM fecha) AS mes,
  EXTRACT(DAY FROM fecha) AS dia,
  FORMAT_DATE('%A', fecha) AS dia_semana,
  CONCAT(CAST(EXTRACT(YEAR FROM fecha) AS STRING), '-Q', CAST(EXTRACT(QUARTER FROM fecha) AS STRING)) AS trimestre_id,
  es_dia_pago,
  es_cierre_mes,
  es_cyber_evento,
  evento_feria_nombre,
  factor_demanda_efectivo,
  indice_volatilidad_edi
FROM `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_calendario_eventos`;

-- 1.2 Dimensión Conformada Distrito × Banco (8 distritos × 12 bancos = 96 llaves)
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_distrito_banco` AS
SELECT
  (d.distrito_id * 100) + b.banco_id AS distrito_banco_sk,
  d.distrito_id,
  d.nombre_distrito,
  d.region_google_trends,
  d.dma_id_trends,
  d.poblacion_est,
  b.banco_id,
  b.nombre_banco,
  b.segmento_principal,
  b.costo_base_tx_usd
FROM `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_distritos` d
CROSS JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_bancos` b;

-- 1.3 Dimensión Terminal / Canal
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_terminal_canal` AS
SELECT
  t.terminal_id,
  t.distrito_id,
  d.nombre_distrito,
  t.canal,
  t.modelo_hw,
  t.capacidad_efectivo_usd,
  t.latitud,
  t.longitud
FROM `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_terminales` t
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_distritos` d
  ON t.distrito_id = d.distrito_id;

-- 1.4 Dimensión Benchmark del Sector Bancario (ZERO-COPY desde SEC Public Dataset)
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_sector_benchmark` AS
SELECT
  CONCAT(CAST(fiscal_year AS STRING), '-', IFNULL(fiscal_period_focus, 'FY')) AS trimestre_sec_id,
  sic AS sic_code,
  CASE sic
    WHEN '6021' THEN 'National Commercial Banks'
    WHEN '6022' THEN 'State Commercial Banks'
    WHEN '6029' THEN 'Commercial Banks NEC'
    ELSE 'Savings Institutions'
  END AS subsector_bancario,
  COUNT(DISTINCT company_name) AS entidades_reportantes,
  ROUND(AVG(IF(measure_tag = 'Revenues', value, NULL)) / 1e6, 2) AS avg_ingresos_musd,
  ROUND(AVG(IF(measure_tag = 'NetIncomeLoss', value, NULL)) / 1e6, 2) AS avg_utilidad_neta_musd,
  ROUND(AVG(IF(measure_tag = 'Assets', value, NULL)) / 1e6, 2) AS avg_activos_musd,
  ROUND(
    SAFE_DIVIDE(
      AVG(IF(measure_tag = 'NetIncomeLoss', value, NULL)),
      NULLIF(AVG(IF(measure_tag = 'Assets', value, NULL)), 0)
    ) * 100,
    3
  ) AS roa_promedio_pct
FROM `bigquery-public-data.sec_quarterly_financials.quick_summary`
WHERE sic IN ('6021', '6022', '6029', '6035')
  AND fiscal_year >= 2022
  AND units = 'USD'
  AND measure_tag IN ('Revenues', 'NetIncomeLoss', 'Assets')
GROUP BY 1, 2, 3
HAVING entidades_reportantes >= 5;


-- ----------------------------------------------------------------------------
-- 2. TABLAS DE HECHOS (LAS 4 VERTICALES DE LUMINA BANK)
-- ----------------------------------------------------------------------------

-- 2.1 Vertical I y III: Hechos de Transacciones, Fraude y Costo Operativo (Particionada y Clusterizada)
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_transacciones_fraude`
PARTITION BY fecha
CLUSTER BY distrito_id, banco_id, tipo_tx AS
SELECT
  tx.tx_id,
  tx.event_ts,
  tx.fecha,
  tx.fecha_id,
  tx.hora,
  (tx.distrito_id * 100) + tx.banco_id AS distrito_banco_sk,
  tx.distrito_id,
  tx.banco_id,
  tx.terminal_id,
  tx.tipo_tx,
  tx.monto,
  tx.name_orig_hash,
  tx.name_dest_hash,
  tx.score_riesgo_regla,
  tx.es_fraude AS es_fraude_confirmado,
  tx.es_fraude_flagged,
  -- Latencia estimada de autorización en ms (menor con capa Hot Redis, leve aumento en días pico)
  ROUND(
    32.0
    + (CASE WHEN cal.es_cyber_evento = 1 THEN 38.0 WHEN cal.es_dia_pago = 1 THEN 19.0 ELSE 0.0 END)
    + (tx.score_riesgo_regla * 45.0),
    1
  ) AS latencia_aprob_ms,
  -- Costo operativo por transacción (reducción ~45% al unificar en Lumina Lakehouse serverless)
  ROUND(b.costo_base_tx_usd * 0.55, 6) AS costo_op_lumina_usd,
  b.costo_base_tx_usd AS costo_op_legacy_usd
FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg` tx
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_bancos` b
  ON tx.banco_id = b.banco_id
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_calendario_eventos` cal
  ON tx.fecha_id = cal.fecha_id;


-- 2.2 Vertical II: Planes Diarios de Liquidez por Distrito (ZERO-COPY JOIN con Google Trends + EDI + Eventos)
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_liquidez_diaria`
PARTITION BY fecha
CLUSTER BY distrito_id AS
WITH trends_por_dma AS (
  -- Consulta Zero-Copy sobre el último corte disponible de Google Trends (mínimo escaneo de partición)
  SELECT
    dma_id,
    ROUND(AVG(IFNULL(score, 50)), 2) AS indice_trends_region,
    COUNT(DISTINCT term) AS terminos_activos
  FROM `bigquery-public-data.google_trends.top_terms`
  WHERE refresh_date >= DATE_SUB(CURRENT_DATE(), INTERVAL 14 DAY)
    AND dma_id IN (501, 524, 528, 602, 618, 623, 803, 807)
  GROUP BY dma_id
),
flujo_diario AS (
  SELECT
    fecha,
    fecha_id,
    distrito_id,
    COUNT(*) AS total_tx,
    ROUND(SUM(CASE WHEN tipo_tx = 'CASH_OUT' THEN monto ELSE 0 END), 2) AS salidas_efectivo_usd,
    ROUND(SUM(CASE WHEN tipo_tx = 'CASH_IN' THEN monto ELSE 0 END), 2) AS entradas_efectivo_usd,
    ROUND(SUM(monto), 2) AS volumen_total_usd
  FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg`
  GROUP BY 1, 2, 3
)
SELECT
  f.fecha,
  f.fecha_id,
  f.distrito_id,
  d.nombre_distrito,
  d.region_google_trends,
  f.total_tx,
  f.salidas_efectivo_usd,
  f.entradas_efectivo_usd,
  ROUND(f.salidas_efectivo_usd - f.entradas_efectivo_usd, 2) AS flujo_neto_efectivo_usd,
  IFNULL(tr.indice_trends_region, 55.0) AS indice_trends_financiero,
  cal.indice_volatilidad_edi,
  cal.factor_demanda_efectivo,
  cal.evento_feria_nombre,
  -- Predicción operativa de efectivo requerido por distrito (con colchón por Trends, EDI y eventos)
  ROUND(
    GREATEST(f.salidas_efectivo_usd, 50000.0)
    * cal.factor_demanda_efectivo
    * (1.0 + (IFNULL(tr.indice_trends_region, 55.0) / 500.0))
    * (1.0 + (cal.indice_volatilidad_edi / 200.0)),
    2
  ) AS demanda_efectivo_predicha_usd
FROM flujo_diario f
JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_distritos` d
  ON f.distrito_id = d.distrito_id
JOIN `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_calendario_eventos` cal
  ON f.fecha_id = cal.fecha_id
LEFT JOIN trends_por_dma tr
  ON d.dma_id_trends = tr.dma_id;


-- 2.3 Vertical III: Informes Operativos y Benchmark Financiero vs. SEC Public Dataset
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_benchmark_sec` AS
WITH lumina_kpis AS (
  SELECT
    '2026-Q4' AS trimestre_id,
    COUNT(*) AS total_transacciones,
    ROUND(SUM(monto), 2) AS volumen_procesado_usd,
    ROUND(AVG(latencia_aprob_ms), 2) AS latencia_promedio_ms,
    ROUND(AVG(costo_op_lumina_usd), 6) AS costo_promedio_tx_lumina_usd,
    ROUND(AVG(costo_op_legacy_usd), 6) AS costo_promedio_tx_legacy_usd,
    ROUND(SAFE_DIVIDE(SUM(es_fraude_confirmado), COUNT(*)) * 100, 3) AS tasa_fraude_pct,
    ROUND(SUM(monto) * 0.0085, 2) AS ingreso_comisiones_est_usd,
    ROUND(SUM(costo_op_lumina_usd), 2) AS costo_plataforma_est_usd
  FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_transacciones_fraude`
),
sec_ref AS (
  SELECT
    ROUND(AVG(roa_promedio_pct), 3) AS sec_roa_banca_pct,
    ROUND(AVG(avg_ingresos_musd), 2) AS sec_avg_ingresos_musd,
    SUM(entidades_reportantes) AS sec_muestras_bancos
  FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_sector_benchmark`
)
SELECT
  l.*,
  ROUND((1 - SAFE_DIVIDE(l.costo_promedio_tx_lumina_usd, l.costo_promedio_tx_legacy_usd)) * 100, 1) AS ahorro_costo_tx_pct,
  s.sec_roa_banca_pct,
  s.sec_avg_ingresos_musd,
  s.sec_muestras_bancos
FROM lumina_kpis l
CROSS JOIN sec_ref s;


-- 2.4 Vertical IV: Salud de Infraestructura y Congestión para Planificación de Nodos/Oficinas
CREATE OR REPLACE TABLE `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_salud_infraestructura`
PARTITION BY fecha
CLUSTER BY distrito_id, terminal_id AS
WITH carga_terminal AS (
  SELECT
    fecha,
    terminal_id,
    COUNT(*) AS tx_dia,
    ROUND(SUM(monto), 2) AS monto_dia_usd
  FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg`
  GROUP BY 1, 2
)
SELECT
  tel.fecha,
  tel.fecha_id,
  tel.distrito_id,
  term.nombre_distrito,
  tel.terminal_id,
  term.canal,
  term.modelo_hw,
  ROUND(AVG(tel.cpu_pct), 1) AS cpu_promedio_pct,
  ROUND(MAX(tel.latencia_ms), 1) AS latencia_pico_ms,
  ROUND(MIN(tel.efectivo_disponible_pct), 1) AS efectivo_minimo_pct,
  ROUND((1 - AVG(tel.alerta_falla)) * 100, 1) AS uptime_saludable_pct,
  SUM(tel.alerta_falla) AS alertas_dia,
  IFNULL(c.tx_dia, 0) AS tx_dia,
  IFNULL(c.monto_dia_usd, 0.0) AS monto_dia_usd,
  CASE
    WHEN AVG(tel.cpu_pct) >= 80 OR MAX(tel.latencia_ms) >= 185 OR MIN(tel.efectivo_disponible_pct) <= 15
      THEN 'ALTA_CONGESTION_PRIORIDAD_EXPANSION'
    WHEN AVG(tel.cpu_pct) >= 60
      THEN 'CARGA_MEDIA_MONITOREAR'
    ELSE 'NORMAL'
  END AS estado_planificacion
FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.atm_telemetry_iceberg` tel
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_terminal_canal` term
  ON tel.terminal_id = term.terminal_id
LEFT JOIN carga_terminal c
  ON tel.fecha = c.fecha
 AND tel.terminal_id = c.terminal_id
GROUP BY 1, 2, 3, 4, 5, 6, 7, 13, 14;
