-- ============================================================================
-- CAPA SILVER (DATA LAKEHOUSE): Tablas Abiertas Apache Iceberg / BigLake
-- Escribe archivos Parquet + metadatos Apache Iceberg directamente en:
--   gs://grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse/
-- Aplica:
--   1. Limpieza y validación de calidad (monto > 0, campos no nulos)
--   2. Seudonimización PII mediante SHA-256 sobre nameOrig y nameDest
--   3. Enriquecimiento determinístico con llaves conformadas (fecha_id, distrito_id, banco_id, terminal_id)
-- ============================================================================

-- 1. Tabla Silver Apache Iceberg: Transacciones Enriquecidas y Limpias
CREATE TABLE IF NOT EXISTS `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg` (
  tx_id STRING,
  event_ts TIMESTAMP,
  fecha DATE,
  fecha_id INT64,
  hora INT64,
  step INT64,
  tipo_tx STRING,
  monto FLOAT64,
  name_orig_hash STRING,
  name_dest_hash STRING,
  old_balance_orig FLOAT64,
  new_balance_orig FLOAT64,
  old_balance_dest FLOAT64,
  new_balance_dest FLOAT64,
  delta_balance_orig FLOAT64,
  es_fraude INT64,
  es_fraude_flagged INT64,
  distrito_id INT64,
  banco_id INT64,
  terminal_id STRING,
  score_riesgo_regla FLOAT64,
  ingestion_ts TIMESTAMP
)
CLUSTER BY distrito_id, banco_id, tipo_tx
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  file_format = 'PARQUET',
  table_format = 'ICEBERG',
  storage_uri = 'gs://grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse/transactions_iceberg'
);

-- BigQuery Managed Tables for Apache Iceberg no soporta TRUNCATE TABLE; se usa DELETE DML (ACID)
DELETE FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg` WHERE TRUE;

INSERT INTO `grupo5-data-lakehouse-ucsur26.lumina_silver.transactions_iceberg`
WITH base AS (
  SELECT
    step,
    UPPER(TRIM(type)) AS tipo_tx,
    amount AS monto,
    TRIM(nameOrig) AS name_orig,
    TRIM(nameDest) AS name_dest,
    oldbalanceOrg AS old_balance_orig,
    newbalanceOrig AS new_balance_orig,
    oldbalanceDest AS old_balance_dest,
    newbalanceDest AS new_balance_dest,
    isFraud AS es_fraude,
    isFlaggedFraud AS es_fraude_flagged,
    -- Mapeo de `step` (horas 1..744) a calendario real de DataLandia (Nov 2026)
    TIMESTAMP_ADD(TIMESTAMP '2026-11-01 00:00:00 UTC', INTERVAL (step - 1) HOUR) AS event_ts,
    -- Asignación determinística de distrito (1..8) y banco origen (1..12) por hash de cliente
    MOD(ABS(FARM_FINGERPRINT(TRIM(nameOrig))), 8) + 1 AS distrito_id,
    MOD(ABS(FARM_FINGERPRINT(CONCAT('BANCO_', TRIM(nameOrig)))), 12) + 1 AS banco_id,
    -- Índice de terminal dentro del distrito según el tipo de operación
    CASE
      WHEN UPPER(TRIM(type)) IN ('CASH_OUT', 'CASH_IN')
        THEN MOD(ABS(FARM_FINGERPRINT(CONCAT('T_', TRIM(nameOrig)))), 6) + 1 -- ATMs, Corresponsales o Agencia
      ELSE MOD(ABS(FARM_FINGERPRINT(CONCAT('T_', TRIM(nameOrig)))), 2) + 7   -- App Móvil (7) o Web (8)
    END AS terminal_slot
  FROM `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_paysim_transactions`
  WHERE amount > 0
    AND step BETWEEN 1 AND 744
    AND nameOrig IS NOT NULL
    AND nameDest IS NOT NULL
)
SELECT
  TO_HEX(SHA256(CONCAT(CAST(step AS STRING), '|', name_orig, '|', name_dest, '|', CAST(monto AS STRING)))) AS tx_id,
  event_ts,
  DATE(event_ts) AS fecha,
  CAST(FORMAT_DATE('%Y%m%d', DATE(event_ts)) AS INT64) AS fecha_id,
  EXTRACT(HOUR FROM event_ts) AS hora,
  step,
  tipo_tx,
  ROUND(monto, 2) AS monto,
  -- Protección PII: seudonimización irreversible SHA-256 con salt corporativo
  TO_HEX(SHA256(CONCAT('LUMINA_PII_SALT_2026:', name_orig))) AS name_orig_hash,
  TO_HEX(SHA256(CONCAT('LUMINA_PII_SALT_2026:', name_dest))) AS name_dest_hash,
  ROUND(old_balance_orig, 2) AS old_balance_orig,
  ROUND(new_balance_orig, 2) AS new_balance_orig,
  ROUND(old_balance_dest, 2) AS old_balance_dest,
  ROUND(new_balance_dest, 2) AS new_balance_dest,
  ROUND(old_balance_orig - new_balance_orig, 2) AS delta_balance_orig,
  es_fraude,
  es_fraude_flagged,
  distrito_id,
  banco_id,
  FORMAT('TERM-D%02d-%02d', distrito_id, terminal_slot) AS terminal_id,
  -- Regla heurística de riesgo antifraude (0.0 a 1.0)
  ROUND(
    LEAST(
      1.0,
      (CASE WHEN tipo_tx IN ('TRANSFER', 'CASH_OUT') THEN 0.25 ELSE 0.05 END)
      + (CASE WHEN monto >= 10000 THEN 0.35 WHEN monto >= 3000 THEN 0.15 ELSE 0.0 END)
      + (CASE WHEN old_balance_orig > 0 AND new_balance_orig = 0 THEN 0.40 ELSE 0.0 END)
    ),
    3
  ) AS score_riesgo_regla,
  CURRENT_TIMESTAMP() AS ingestion_ts
FROM base;


-- 2. Tabla Silver Apache Iceberg: Telemetría Limpia de Cajeros y Nodos IoT
CREATE TABLE IF NOT EXISTS `grupo5-data-lakehouse-ucsur26.lumina_silver.atm_telemetry_iceberg` (
  event_ts TIMESTAMP,
  fecha DATE,
  fecha_id INT64,
  hora INT64,
  terminal_id STRING,
  distrito_id INT64,
  cpu_pct FLOAT64,
  latencia_ms FLOAT64,
  efectivo_disponible_pct FLOAT64,
  estado_nodo STRING,
  alerta_falla INT64,
  ingestion_ts TIMESTAMP
)
CLUSTER BY distrito_id, terminal_id
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  file_format = 'PARQUET',
  table_format = 'ICEBERG',
  storage_uri = 'gs://grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse/atm_telemetry_iceberg'
);

-- BigQuery Managed Tables for Apache Iceberg no soporta TRUNCATE TABLE; se usa DELETE DML (ACID)
DELETE FROM `grupo5-data-lakehouse-ucsur26.lumina_silver.atm_telemetry_iceberg` WHERE TRUE;

INSERT INTO `grupo5-data-lakehouse-ucsur26.lumina_silver.atm_telemetry_iceberg`
SELECT
  event_ts,
  DATE(event_ts) AS fecha,
  fecha_id,
  hora,
  TRIM(terminal_id) AS terminal_id,
  distrito_id,
  ROUND(cpu_pct, 1) AS cpu_pct,
  ROUND(latencia_ms, 1) AS latencia_ms,
  ROUND(efectivo_disponible_pct, 1) AS efectivo_disponible_pct,
  UPPER(TRIM(estado_nodo)) AS estado_nodo,
  alerta_falla,
  CURRENT_TIMESTAMP() AS ingestion_ts
FROM `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_atm_telemetry`
WHERE terminal_id IS NOT NULL
  AND cpu_pct BETWEEN 0 AND 100
  AND latencia_ms > 0;
