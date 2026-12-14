# Pipelines Medallion y Streaming — Lumina Bank Data Lakehouse

Este directorio contiene los pipelines funcionales (Entrega 2) para **poblar el Data Lakehouse Medallion** desplegado con Terraform en `grupo5-data-lakehouse-ucsur26` con **costo ~\$0** (dentro del Free Tier de GCP y sin librerías Python pesadas).

---

## 1. Mapa de Pipelines (Qué hace cada archivo)

| Orden | Archivo | Capa | Qué hace en GCP |
| :--- | :--- | :--- | :--- |
| **1** | [`batch/01_generate_and_upload_bronze.py`](./batch/01_generate_and_upload_bronze.py) | **Bronze (GCS)** | Genera los 4 catálogos maestros (**12 bancos, 8 distritos con `dma_id` de Google Trends, 64 terminales, calendario de eventos/EDI**), 25,000 transacciones **PaySim** *(o muestrea automáticamente el CSV oficial de Kaggle si lo colocas en `data/raw/`)* y 5,952 eventos **IoT/cajeros** en JSONL, y los sube a `gs://grupo5-data-lakehouse-ucsur26-bronze/`. |
| **2** | [`batch/02_bronze_external_tables.sql`](./batch/02_bronze_external_tables.sql) | **Bronze (BigLake)** | Crea 6 **tablas externas BigLake** en `lumina_bronze` apuntando directo a GCS Bronze mediante la conexión `lumina-biglake-iceberg` (sin duplicar almacenamiento). |
| **3** | [`batch/03_silver_iceberg_medallion.sql`](./batch/03_silver_iceberg_medallion.sql) | **Silver (Apache Iceberg)** | Crea y puebla 2 tablas abiertas **Apache Iceberg** (`transactions_iceberg` y `atm_telemetry_iceberg`) en `lumina_silver`, escribiendo archivos **Parquet + metadatos Iceberg** reales en `gs://grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse/`. Aplica limpieza, **seudonimización PII SHA-256** (`nameOrig`, `nameDest`), llaves conformadas (`fecha_id`, `distrito_id`, `banco_id`, `terminal_id`) y score de riesgo antifraude. |
| **4** | [`batch/04_gold_star_schema.sql`](./batch/04_gold_star_schema.sql) | **Gold (Modelo Estrella)** | Materializa **4 dimensiones** (`dim_tiempo`, `dim_distrito_banco`, `dim_terminal_canal`, `dim_sector_benchmark`) y **4 tablas de hechos** (`fact_transacciones_fraude`, `fact_liquidez_diaria`, `fact_benchmark_sec`, `fact_salud_infraestructura`) particionadas y clusterizadas, ejecutando **zero-copy JOINs** en multi-región `US` contra `bigquery-public-data.google_trends.top_terms` y `bigquery-public-data.sec_quarterly_financials.quick_summary`. |
| **5** | [`batch/05_gold_bi_views.sql`](./batch/05_gold_bi_views.sql) | **Gold (Vistas BI)** | Crea **4 vistas analíticas pre-cruzadas** (`vw_bi_v1_fraude_operaciones`, `vw_bi_v2_liquidez_distrito`, `vw_bi_v3_benchmark_sec`, `vw_bi_v4_infraestructura_iot`) con costo \$0 de almacenamiento. |
| **6** | [`streaming/01_publish_stream_simulator.py`](./streaming/01_publish_stream_simulator.py) | **Streaming (Pub/Sub)** | Publica eventos JSON en vivo (modo `normal` o `peak` Cyber Monday) hacia `lumina-transactions-stream` y `lumina-atm-telemetry-stream` para demostrar la ingesta de baja latencia. |

> **Nota si clonaste el repositorio en otro proyecto GCP:** antes de correr los archivos `.sql`, reemplaza `grupo5-data-lakehouse-ucsur26` por tu propio `PROJECT_ID`:
> ```bash
> # Ejemplo macOS (ajusta MI_PROYECTO_GCP):
> sed -i '' 's/grupo5-data-lakehouse-ucsur26/MI_PROYECTO_GCP/g' pipelines/batch/*.sql
> ```

---

## 2. Guía Paso a Paso para Poblar el Data Lakehouse (Ejecución Manual)

Ejecuta estos comandos en orden desde la **raíz del repositorio** (`lumina-bank-data-lakehouse-grupo5`):

### Paso 1: Generar y subir datos crudos a GCS Bronze
```bash
# Genera los maestros, PaySim (25,000 filas) y telemetría IoT y los sube al bucket -bronze
python3 pipelines/batch/01_generate_and_upload_bronze.py

# Verifica que los 6 archivos ya aparecen dentro del bucket Bronze
gcloud storage ls -r gs://grupo5-data-lakehouse-ucsur26-bronze
```
> **Opcional (usar CSV oficial de Kaggle):** si descargas `PS_20174392719_1491204439457_log.csv` desde Kaggle y lo guardas en `data/raw/`, al volver a correr `python3 pipelines/batch/01_generate_and_upload_bronze.py --rows 50000` el script lo detecta automáticamente y toma una muestra estratificada preservando fraudes reales.

---

### Paso 2: Crear las Tablas Externas BigLake en `lumina_bronze`
```bash
bq query --use_legacy_sql=false --location=US < pipelines/batch/02_bronze_external_tables.sql

# Verifica que existen las 6 tablas externas en lumina_bronze
bq ls --project_id=grupo5-data-lakehouse-ucsur26 lumina_bronze
```

---

### Paso 3: Construir la Capa Silver en formato **Apache Iceberg** (GCS Silver + BigQuery)
```bash
bq query --use_legacy_sql=false --location=US < pipelines/batch/03_silver_iceberg_medallion.sql

# Verifica las tablas Apache Iceberg en BigQuery
bq ls --project_id=grupo5-data-lakehouse-ucsur26 lumina_silver

# ¡Comprueba los archivos Parquet y metadatos Apache Iceberg reales escritos en tu bucket Silver!
gcloud storage ls -r gs://grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse
```
> **Qué debes ver en `gs://...-silver/iceberg_warehouse/`:** subcarpetas `data/*.parquet` y `metadata/*.metadata.json`, demostrando que los datos viven en formato abierto **Apache Iceberg** propiedad de Lumina Bank.

---

### Paso 4: Materializar el **Modelo Estrella** y las **4 Vistas BI** en `lumina_gold` (Zero-Copy con Google Trends y SEC)
```bash
bq query --use_legacy_sql=false --location=US < pipelines/batch/04_gold_star_schema.sql
bq query --use_legacy_sql=false --location=US < pipelines/batch/05_gold_bi_views.sql

# Verifica los 12 objetos en lumina_gold (4 dimensiones + 4 hechos + 4 vistas BI)
bq ls --project_id=grupo5-data-lakehouse-ucsur26 lumina_gold
```

---

### Paso 5: Verificar las 4 Verticales de Negocio con Consultas SQL Reales

```bash
# Vertical I — Fraude y latencia promedio por tipo de transacción (con PII enmascarado SHA-256)
bq query --use_legacy_sql=false --location=US "
SELECT tipo_tx, COUNT(*) AS tx, SUM(es_fraude_confirmado) AS fraudes,
       ROUND(AVG(latencia_aprob_ms),1) AS lat_ms, ROUND(AVG(score_riesgo_regla),3) AS score_prom
FROM \`grupo5-data-lakehouse-ucsur26.lumina_gold.fact_transacciones_fraude\`
GROUP BY 1 ORDER BY tx DESC"

# Vertical II — Top 5 días/distritos con mayor demanda predicha de efectivo (PaySim + Trends + EDI)
bq query --use_legacy_sql=false --location=US "
SELECT fecha, nombre_distrito, evento_feria_nombre, indice_trends_financiero,
       indice_volatilidad_edi, demanda_efectivo_predicha_usd
FROM \`grupo5-data-lakehouse-ucsur26.lumina_gold.fact_liquidez_diaria\`
ORDER BY demanda_efectivo_predicha_usd DESC LIMIT 5"

# Vertical III — Informe Operativo y Benchmark contra Banca Tradicional (SEC Public Dataset)
bq query --use_legacy_sql=false --location=US "
SELECT * FROM \`grupo5-data-lakehouse-ucsur26.lumina_gold.fact_benchmark_sec\`"

# Vertical IV — Terminales con alta congestión prioritarias para expansión de nodos
bq query --use_legacy_sql=false --location=US "
SELECT nombre_distrito, terminal_id, canal, COUNTIF(estado_planificacion = 'ALTA_CONGESTION_PRIORIDAD_EXPANSION') AS dias_criticos,
       ROUND(AVG(cpu_promedio_pct),1) AS cpu_prom, ROUND(AVG(uptime_saludable_pct),1) AS uptime_pct
FROM \`grupo5-data-lakehouse-ucsur26.lumina_gold.fact_salud_infraestructura\`
GROUP BY 1,2,3 ORDER BY dias_criticos DESC, cpu_prom DESC LIMIT 8"
```

---

### Paso 6: Probar el Flujo Streaming en Tiempo Real (Cloud Pub/Sub)

```bash
# Publica 6 transacciones y 6 eventos IoT simulando pico Cyber Monday / Día de Pago
python3 pipelines/streaming/01_publish_stream_simulator.py --mode peak --count 6

# Consume los mensajes reales desde las suscripciones de Pub/Sub
gcloud pubsub subscriptions pull lumina-transactions-dataflow-sub \
  --project=grupo5-data-lakehouse-ucsur26 --limit=5 --auto-ack

gcloud pubsub subscriptions pull lumina-atm-telemetry-dataflow-sub \
  --project=grupo5-data-lakehouse-ucsur26 --limit=5 --auto-ack
```

---

### Paso 7: Subir los Pipelines Documentados a GitHub

```bash
# Verifica que data/local/ (archivos CSV/JSONL locales) NO aparece gracias a .gitignore
git status

git add README.md pipelines/
git commit -m "feat(pipelines): poblar Lakehouse Medallion (Bronze, Silver Iceberg, Gold Estrella y Pub/Sub)"
git push origin main
```

---

## Siguiente Paso en el Flujo Completo

Con el Data Lakehouse poblado, continúa con **[`../api/README_API.md`](../api/README_API.md)** para desplegar la API **FastAPI** y el **Dashboard Ejecutivo en vivo (`/dashboard`)** en Google Cloud Run.

> Para apagar/eliminar todos los datos y servicios al terminar el curso, consulta la sección **Caso C — Teardown** en [`../README.md`](../README.md#caso-c--cómo-apagar-y-eliminar-todos-los-servicios-orden-inverso--costo-0-garantizado).
