-- ============================================================================
-- CAPA DE EXPOSICIÓN BI: 4 Vistas Curadas en `lumina_gold` para Analítica y API
-- Costo de almacenamiento: $0 (vistas lógicas sobre tablas particionadas Gold).
-- Exponen nombres legibles de negocio y KPIs pre-calculados para las 4 verticales.
-- ============================================================================

-- 1. Vertical I — Fraude, Latencia y Volumen Diario por Distrito y Banco
CREATE OR REPLACE VIEW `grupo5-data-lakehouse-ucsur26.lumina_gold.vw_bi_v1_fraude_operaciones` AS
SELECT
  f.fecha,
  t.dia_semana,
  t.es_dia_pago,
  t.es_cyber_evento,
  t.evento_feria_nombre,
  d.distrito_id,
  d.nombre_distrito,
  d.banco_id,
  d.nombre_banco,
  d.segmento_principal,
  c.canal,
  f.tipo_tx,
  COUNT(*) AS total_transacciones,
  SUM(f.es_fraude_confirmado) AS fraudes_confirmados,
  ROUND(SAFE_DIVIDE(SUM(f.es_fraude_confirmado), COUNT(*)) * 100, 3) AS tasa_fraude_pct,
  ROUND(SUM(f.monto), 2) AS volumen_usd,
  ROUND(SUM(IF(f.es_fraude_confirmado = 1, f.monto, 0)), 2) AS monto_fraude_evitado_usd,
  ROUND(AVG(f.latencia_aprob_ms), 1) AS latencia_promedio_ms,
  ROUND(AVG(f.score_riesgo_regla), 3) AS score_riesgo_promedio,
  ROUND(SUM(f.costo_op_lumina_usd), 4) AS costo_total_lumina_usd,
  ROUND(SUM(f.costo_op_legacy_usd), 4) AS costo_total_legacy_usd
FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_transacciones_fraude` f
JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_tiempo` t
  ON f.fecha_id = t.fecha_id
JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_distrito_banco` d
  ON f.distrito_banco_sk = d.distrito_banco_sk
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_terminal_canal` c
  ON f.terminal_id = c.terminal_id
GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12;


-- 2. Vertical II — Planes Diarios de Liquidez (PaySim + Google Trends + EDI + Eventos)
CREATE OR REPLACE VIEW `grupo5-data-lakehouse-ucsur26.lumina_gold.vw_bi_v2_liquidez_distrito` AS
SELECT
  l.fecha,
  t.dia_semana,
  t.es_dia_pago,
  t.es_cyber_evento,
  l.distrito_id,
  l.nombre_distrito,
  l.region_google_trends,
  l.evento_feria_nombre,
  l.total_tx,
  l.salidas_efectivo_usd,
  l.entradas_efectivo_usd,
  l.flujo_neto_efectivo_usd,
  l.indice_trends_financiero,
  l.indice_volatilidad_edi,
  l.factor_demanda_efectivo,
  l.demanda_efectivo_predicha_usd,
  CASE
    WHEN l.demanda_efectivo_predicha_usd >= 2500000 THEN 'CRITICO_REFUERZO_BLINDADO'
    WHEN l.demanda_efectivo_predicha_usd >= 1200000 THEN 'ALTO_REABASTECER'
    ELSE 'NORMAL'
  END AS prioridad_efectivo
FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_liquidez_diaria` l
JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_tiempo` t
  ON l.fecha_id = t.fecha_id;


-- 3. Vertical III — Benchmark Operativo Lumina Bank vs. Sector Bancario SEC
CREATE OR REPLACE VIEW `grupo5-data-lakehouse-ucsur26.lumina_gold.vw_bi_v3_benchmark_sec` AS
SELECT
  s.trimestre_sec_id,
  s.sic_code,
  s.subsector_bancario,
  s.entidades_reportantes,
  s.avg_ingresos_musd,
  s.avg_utilidad_neta_musd,
  s.avg_activos_musd,
  s.roa_promedio_pct AS sec_roa_subsector_pct,
  b.total_transacciones AS lumina_total_tx,
  b.volumen_procesado_usd AS lumina_volumen_usd,
  b.latencia_promedio_ms AS lumina_latencia_ms,
  b.costo_promedio_tx_lumina_usd,
  b.costo_promedio_tx_legacy_usd,
  b.ahorro_costo_tx_pct AS lumina_ahorro_costo_pct,
  b.tasa_fraude_pct AS lumina_tasa_fraude_pct,
  b.ingreso_comisiones_est_usd AS lumina_ingresos_est_usd
FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_sector_benchmark` s
CROSS JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_benchmark_sec` b;


-- 4. Vertical IV — Salud de Infraestructura, Congestión y Coordenadas para Mapa Geo
CREATE OR REPLACE VIEW `grupo5-data-lakehouse-ucsur26.lumina_gold.vw_bi_v4_infraestructura_iot` AS
SELECT
  i.fecha,
  i.distrito_id,
  i.nombre_distrito,
  i.terminal_id,
  i.canal,
  i.modelo_hw,
  CONCAT(CAST(c.latitud AS STRING), ',', CAST(c.longitud AS STRING)) AS geo_coordenadas,
  c.capacidad_efectivo_usd,
  i.cpu_promedio_pct,
  i.latencia_pico_ms,
  i.efectivo_minimo_pct,
  i.uptime_saludable_pct,
  i.alertas_dia,
  i.tx_dia,
  i.monto_dia_usd,
  i.estado_planificacion
FROM `grupo5-data-lakehouse-ucsur26.lumina_gold.fact_salud_infraestructura` i
LEFT JOIN `grupo5-data-lakehouse-ucsur26.lumina_gold.dim_terminal_canal` c
  ON i.terminal_id = c.terminal_id;
