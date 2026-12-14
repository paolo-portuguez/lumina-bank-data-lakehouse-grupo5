-- ============================================================================
-- CAPA BRONZE: Tablas Externas BigLake en `lumina_bronze`
-- Lee directamente desde gs://grupo5-data-lakehouse-ucsur26-bronze sin duplicar datos.
-- ============================================================================

-- 1. Transacciones crudas PaySim (CSV)
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_paysim_transactions` (
  step INT64,
  type STRING,
  amount FLOAT64,
  nameOrig STRING,
  oldbalanceOrg FLOAT64,
  newbalanceOrig FLOAT64,
  nameDest STRING,
  oldbalanceDest FLOAT64,
  newbalanceDest FLOAT64,
  isFraud INT64,
  isFlaggedFraud INT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/paysim_transactions/*.csv']
);

-- 2. Telemetría IoT / Cajeros (JSON Lines)
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_atm_telemetry` (
  event_ts TIMESTAMP,
  fecha_id INT64,
  hora INT64,
  terminal_id STRING,
  distrito_id INT64,
  cpu_pct FLOAT64,
  latencia_ms FLOAT64,
  efectivo_disponible_pct FLOAT64,
  estado_nodo STRING,
  alerta_falla INT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'NEWLINE_DELIMITED_JSON',
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/iot_atm_telemetry/*.jsonl']
);

-- 3. Maestro de 12 Bancos (Google Drive Batch)
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_bancos` (
  banco_id INT64,
  nombre_banco STRING,
  segmento_principal STRING,
  anio_fundacion INT64,
  costo_base_tx_usd FLOAT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/gdrive_masters/dim_bancos.csv']
);

-- 4. Maestro de 8 Distritos Financieros de DataLandia
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_distritos` (
  distrito_id INT64,
  nombre_distrito STRING,
  region_google_trends STRING,
  dma_id_trends INT64,
  poblacion_est INT64,
  lat_centro FLOAT64,
  lon_centro FLOAT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/gdrive_masters/dim_distritos.csv']
);

-- 5. Maestro de 64 Terminales y Canales
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_dim_terminales` (
  terminal_id STRING,
  distrito_id INT64,
  canal STRING,
  modelo_hw STRING,
  capacidad_efectivo_usd FLOAT64,
  latitud FLOAT64,
  longitud FLOAT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/gdrive_masters/dim_terminales.csv']
);

-- 6. Calendario de Eventos, Días de Pago y Señal EDI
CREATE OR REPLACE EXTERNAL TABLE `grupo5-data-lakehouse-ucsur26.lumina_bronze.ext_calendario_eventos` (
  fecha_id INT64,
  fecha DATE,
  es_dia_pago INT64,
  es_cierre_mes INT64,
  es_cyber_evento INT64,
  evento_feria_nombre STRING,
  factor_demanda_efectivo FLOAT64,
  indice_volatilidad_edi FLOAT64
)
WITH CONNECTION `grupo5-data-lakehouse-ucsur26.US.lumina-biglake-iceberg`
OPTIONS (
  format = 'CSV',
  skip_leading_rows = 1,
  uris = ['gs://grupo5-data-lakehouse-ucsur26-bronze/gdrive_events/calendario_eventos.csv']
);
