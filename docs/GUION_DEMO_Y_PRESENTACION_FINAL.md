# Guion de Demo End-to-End y Presentación Final (Entrega 3 — 29 Dic 2026)

**Proyecto:** Lumina Bank (DataBank Metropolitan) — Grupo 5  
**Proyecto GCP Activo:** `grupo5-data-lakehouse-ucsur26`  
**API & Dashboard en Vivo:** `https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard`  
**Swagger Interactivo:** `https://lumina-api-5mkftqnxqq-uc.a.run.app/docs`

---

## 1. Guion de Demo End-to-End en Vivo (5 Minutos Exactos)

### Preparación 2 minutos antes de exponer (pestañas listas)
1. **Pestaña 1:** `docs/index.html` (portada interactiva de arquitectura).
2. **Pestaña 2:** Consola GCP — **Cloud Storage** (`grupo5-data-lakehouse-ucsur26-silver/iceberg_warehouse/transactions_iceberg/`).
3. **Pestaña 3:** Consola GCP — **BigQuery Studio** (`lumina_gold`).
4. **Pestaña 4:** **Dashboard Ejecutivo en Vivo** (`https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard`).
5. **Pestaña 5:** **Swagger API** (`https://lumina-api-5mkftqnxqq-uc.a.run.app/docs`) *(y opcionalmente tu enlace de Looker Studio)*.
6. **Terminal abierta** en la raíz del repositorio `lumina-bank-data-lakehouse-grupo5`.

---

### Minuto 0:00 – 0:45 | Infraestructura como Código (Terraform) + Orquestación
- **Qué mostrar (Terminal):**
  ```bash
  terraform -chdir=terraform state list | wc -l
  gcloud workflows run lumina-medallion-orchestrator --location=us-central1 --project=grupo5-data-lakehouse-ucsur26
  ```
- **Qué decir:** *"Toda la plataforma (74 recursos en GCP: Storage, BigQuery, BigLake Iceberg, Pub/Sub, IAM de mínimo privilegio, Policy Tags PII y Workflows) está declarada en Terraform sin pasos manuales y con costo \$0 en reposo en dev. Aquí vemos el orquestador validando conectividad real con `lumina_gold` (`SUCCEEDED`)."*

---

### Minuto 0:45 – 1:45 | Ingesta Streaming en Tiempo Real (Cloud Pub/Sub)
- **Qué mostrar (Terminal):**
  ```bash
  python3 pipelines/streaming/01_publish_stream_simulator.py --mode peak --count 4
  gcloud pubsub subscriptions pull lumina-transactions-dataflow-sub \
    --project=grupo5-data-lakehouse-ucsur26 --limit=2 --auto-ack
  ```
- **Qué decir:** *"Simulamos un pico de Cyber Monday / Día de Pago publicando transacciones PaySim y telemetría IoT de cajeros en Cloud Pub/Sub. Las cuentas origen ya viajan seudonimizadas con SHA-256 y la suscripción cuenta con Dead Letter Queue para cero pérdida de eventos."*

---

### Minuto 1:45 – 2:45 | Data Lakehouse Medallion: Bronze → Silver Apache Iceberg → Gold Estrella
- **Qué mostrar (Pestañas 2 y 3 — GCS + BigQuery):**
  - Mostrar en **GCS Silver** (`iceberg_warehouse/transactions_iceberg/`) las carpetas reales **`data/*.parquet`** y **`metadata/v0.metadata.json`**.
  - Mostrar en **BigQuery (`lumina_gold`)** las 8 tablas del Modelo Estrella (`fact_transacciones_fraude` con 25,000 filas, `fact_liquidez_diaria` con Google Trends, `fact_benchmark_sec` con SEC Public Dataset y `fact_salud_infraestructura` con 1,488 filas).
- **Qué decir:** *"La capa Silver usa tablas abiertas **Apache Iceberg / BigLake** directamente sobre GCS multi-región `US`: eso garantiza transacciones ACID, Time Travel y propiedad total de los datos del banco sin vendor lock-in. Además, al estar en `US`, cruzamos Google Trends y el SEC Public Dataset en modo **zero-copy**, sin duplicar almacenamiento."*

---

### Minuto 2:45 – 4:15 | Capa de Exposición: Dashboard Ejecutivo en Vivo + Antifraude (`Cloud Run`)
- **Qué mostrar (Pestaña 4 — `/dashboard`):**
  1. Mostrar la insignia **`LIVE • BigQuery Gold`** y los 4 KPIs reales (`25,000` transacciones, `210` fraudes, `45%` ahorro operativo).
  2. Cambiar el selector superior a **Distrito 1 — Financiero Central** para demostrar la consulta en vivo a BigQuery Gold.
  3. En la tarjeta **Evaluación en Tiempo Real (`POST /v1/fraude/evaluar`)**, hacer clic en **"Probar Vaciado Fraudulento (\$18,500)"** → aparece en milisegundos `BLOQUEAR_ALERTA_FRAUDE`, `score_riesgo: 1.0` y `cuenta_origen_hash_sha256`.
  4. Bajar brevemente para mostrar la **Liquidez Diaria (Trends + EDI)**, el **Benchmark SEC** y la tabla de **Terminales IoT con alta congestión**.
- **Qué decir:** *"Esta capa de exposición corre en FastAPI sobre Cloud Run usando una Service Account de solo lectura (`lumina-sa-api`), cumpliendo mínimo privilegio y escalando a cero cuando no hay tráfico."*

---

### Minuto 4:15 – 5:00 | Swagger `/docs` (o Looker Studio) y Cierre
- **Qué mostrar (Pestaña 5 — `/docs`):** mostrar la documentación OpenAPI autogenerada de los 6 endpoints (y tu tablero de Looker Studio si lo creaste).
- **Cierre:** *"Con esto cerramos el flujo End-to-End completo: de eventos crudos y fuentes externas heterogéneas hasta decisiones antifraude en milisegundos, liquidez diaria y gobierno PII auditable por \$0.00018 por transacción."*

---

## 2. Estructura Exacta de la Presentación Final (10 Puntos Obligatorios)

| # | Punto Obligatorio del Sílabo | Contenido Clave Listo para Copiar a tus Slides |
| :-: | :--- | :--- |
| **1** | **Resumen ejecutivo — Alcance** | Unificación del Back-End Inteligente de Datos para **Lumina Bank** (12 bancos, 8 distritos, 9M+ clientes). Alcance: Ingesta híbrida, Lakehouse Medallion abierto, Modelo Estrella, Gobierno PII y API/BI sobre GCP + Terraform. |
| **2** | **Situación actual** | 12 entidades en silos sin alertas antifraude compartidas; congestión en días de pago/Cyber Monday; 89% de clientes a `<8 km` de infraestructura física sin integración digital; alto costo por transacción en infraestructura rígida. |
| **3** | **Criterios de éxito (KPIs)** | • Latencia autorización P99 `< 150 ms` (Hot `< 10 ms`)<br/>• Escalabilidad `1,200 → 15,000 TPS` (12.5×) con `0.00%` pérdida<br/>• Costo operativo objetivo `<= $0.00018 / tx` (~45–58% ahorro)<br/>• RPO `≈ 0 s` / RTO `< 5 min` en ruta crítica<br/>• 100% cuentas PII protegidas (SHA-256 + Policy Tags) |
| **4** | **Productos tecnológicos a usar** | **IaC:** Terraform • **Ingesta:** Cloud Pub/Sub + DLQ, Cloud Run Jobs, Analytics Hub • **Procesamiento:** Dataflow (Beam), Dataproc Serverless (Spark), BigQuery SQL • **Storage:** GCS Bronze, **Apache Iceberg / BigLake Silver**, BigQuery Gold, Memorystore Redis • **Orquestación & Gobierno:** Cloud Workflows/Scheduler, Dataplex, Data Catalog Policy Tags, IAM, KMS • **Exposición:** FastAPI (Cloud Run) + Dashboard / Looker Studio. |
| **5** | **Dependencias, supuestos y fuera de scope** | **Fuera de scope:** Desarrollo del Front-End (apps móviles, UI de cajeros y biometría, ya adjudicados por Lumina Bank) y core contable legacy.<br/>**Dependencias/Supuestos:** Conectividad segura del Front-End vía HTTPS hacia FastAPI Cloud Run; provisión periódica de catálogos operativos (eventos/ferias) vía Google Drive; uso de datasets públicos US (`google_trends`, `sec_quarterly_financials`) y PaySim como proxy transaccional en el piloto. |
| **6** | **Arquitectura final** | Diagrama End-to-End de `docs/index.html` / `Entrega_1_Lumina_Bank_Grupo5.pdf` (Multi-región `US` para datos + `us-central1` para cómputo, generando la estimación del primer año). |
| **7** | **Calculadora de consumo (Año 1)** | **Producción (9M clientes, 42M tx/mes):** `$7,480 / mes` → **`$89,760 / año`** (`$0.00018 / tx`, ~58% ahorro vs. clústeres 24/7).<br/>**Entorno Piloto GCP desplegado (`grupo5-data-lakehouse-ucsur26`):** **`$0` en reposo** gracias a arquitectura serverless y flags Terraform (`enable_redis=false`, `scheduler_paused=true`). |
| **8** | **Demo End-to-End** | Seguir el guion de 5 minutos de la Sección 1 + incluir capturas de: (1) GCS Silver `data/*.parquet` + `v0.metadata.json`, (2) BigQuery Gold 8 tablas, (3) Cloud Run `/dashboard` y `/docs`, (4) Looker Studio / Pub/Sub. |
| **9** | **Conclusiones** | 1) **Apache Iceberg + BigLake** garantiza propiedad total del dato sin *vendor lock-in*; 2) El diseño híbrido (Hot + Medallion + Zero-Copy `US`) reduce el costo a `$0.00018/tx` soportando picos de 15,000 TPS; 3) **Terraform IaC** permite reproducir 74 recursos con mínimo privilegio y DRP determinístico. |
| **10** | **Next Steps** | 1) Activar `enable_redis = true` (Standard HA) y Dataflow streaming continuo en producción; 2) Conectar modelos ML de fraude y predicción de efectivo en **Vertex AI** alimentados desde `lumina_silver`; 3) Habilitar **Cloud KMS (CMEK)** y **BigQuery Data Masking Policies** a nivel de Organización GCP; 4) Evaluar migración a **Cloud Composer** si superan +100 DAGs diarios. |

---

## 3. Checklist de Capturas para el Informe Final

- [ ] **Terraform:** salida de `terraform output` y lista de servicios en GCP.
- [ ] **GCS Bronze & Silver Iceberg:** vista en consola mostrando `iceberg_warehouse/transactions_iceberg/data/*.parquet` y `metadata/v0.metadata.json`.
- [ ] **BigQuery Gold:** vista de las 8 tablas + 4 vistas BI en `lumina_gold` y resultado de una consulta *zero-copy* con SEC/Trends.
- [ ] **Cloud Pub/Sub + Workflows:** captura de ejecución `SUCCEEDED` en Cloud Workflows y mensajes publicados/consumidos.
- [ ] **Cloud Run (FastAPI):** captura del **Dashboard Ejecutivo en vivo (`/dashboard`)** mostrando los 4 gráficos + evaluación `BLOQUEAR_ALERTA_FRAUDE` y captura de **Swagger (`/docs`)**.
- [ ] **Looker Studio:** captura del tablero conectado a `vw_bi_*` en `lumina_gold`.
