# Lumina Bank — Arquitectura Data Lakehouse (DataBank Metropolitan)

> **Arquitectura Enterprise Big Data & Data Lakehouse**  
> Plataforma de **Back-End Inteligente de Datos** basada en un **Data Lakehouse (Patrón Medallion: Bronze → Silver → Gold)** con **Apache Iceberg**, **Terraform** y servicios serverless de **Google Cloud Platform (GCP)** para unificar 12 bancos metropolitanos y atender a más de 9 millones de clientes en 8 distritos financieros.

---

## Presentación Final del Proyecto (HTML5 + PDF)

La arquitectura animada, la sustentación técnica/económica y los **10 puntos obligatorios** del proyecto final están consolidados en doble formato dentro de `/docs`:

- **Presentación interactiva HTML5:** [`docs/index.html`](./docs/index.html) *(compatible con GitHub Pages o abriéndola en tu navegador)*
- **Presentación Final en PDF:** [`docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf`](./docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf) *(documento final completo con captura real del Dashboard en vivo)*
- **Exposición en Vivo (Cloud Run):**
  - **Dashboard Ejecutivo BI:** https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard
  - **API REST Swagger:** https://lumina-api-5mkftqnxqq-uc.a.run.app/docs
- **Incluye:**
  - Diagrama animado End-to-End con **iconos oficiales** de cada servicio y flujo de eventos en vivo (*Streaming* vs. *Batch*).
  - **Glosario interactivo** de servicios con explicación clara, rol en Lumina Bank y analogía práctica para cada tecnología.
  - Simulador de carga interactivo: **Día Normal** vs. **Pico Día de Pago / Cyber Monday**.
  - Inspector interactivo por servicio (haz clic en cualquier icono para ver su rol, formato, SLA y justificación).
  - Esquema visual de **Integración Multifuente** (PaySim + Google Trends + EDI + SEC + Google Drive + IoT) y **Modelo Estrella**.
  - Sustentación de **Stack Tecnológico**, **Escalabilidad**, **Optimización Económica** y **DRP/HA + Gobierno de Datos**.

---

## Arquitectura de Alto Nivel (Lakehouse Medallion + Hot Layer)

| Capa | Tecnología (GCP + Open Source) | Rol Principal |
| :--- | :--- | :--- |
| **IaC** | **Terraform** | Aprovisionamiento reproducible de buckets, BigQuery, BigLake/Iceberg, Pub/Sub, IAM, Workflows y Cloud Run. |
| **Fuentes** | PaySim, Logs IoT, Google Drive, SEC, Google Trends, EDI | Datos transaccionales, telemetría, maestros/eventos de negocio y contexto de mercado/sector. |
| **Ingesta** | **Cloud Pub/Sub** + **Cloud Run Jobs** + **Analytics Hub** | Streaming de baja latencia, extracción batch desde Google Drive y acceso *zero-copy* a datasets públicos. |
| **Procesamiento** | **Dataflow (Apache Beam)** + **Dataproc Serverless (PySpark)** + **BigQuery SQL** | Detección de fraude en tiempo real y pipelines Medallion batch hacia tablas Iceberg y Modelo Estrella. |
| **Almacenamiento** | **GCS (Bronze)** → **Apache Iceberg / BigLake (Silver)** → **BigQuery (Gold)** + **Memorystore Redis (Hot)** | Data Lake inmutable, Lakehouse ACID con *time travel*, Data Warehouse analítico y capa In-Memory `<10 ms`. |
| **Orquestación** | **Cloud Workflows + Cloud Scheduler** *(evolución: Cloud Composer / Airflow)* | Coordinación serverless y de bajo costo del flujo Medallion End-to-End. |
| **Gobierno** | **Dataplex**, **Cloud DLP / Policy Tags**, **IAM**, **Cloud KMS (CMEK)** | Data Domains, calidad de datos, enmascaramiento PII y propiedad criptográfica de datos del banco. |
| **Exposición** | **FastAPI + Dashboard Web Ejecutivo (Cloud Run)** | APIs REST en tiempo real (`/docs`) y Dashboard BI interactivo (`/dashboard`) conectados a BigQuery Gold. |

---

## Estructura del Repositorio

```text
lumina-bank-data-lakehouse-grupo5/
├── docs/                   # Presentación Final del Proyecto (GitHub Pages + PDF)
│   ├── index.html          # Presentación interactiva HTML5 final (10 puntos + arquitectura animada)
│   ├── Presentacion_Final_Lumina_Bank_Grupo5.pdf # Presentación final consolidada en PDF (10 slides)
│   └── GUION_DEMO_Y_PRESENTACION_FINAL.md        # Guion de demo en vivo (5 min)
├── terraform/              # Infraestructura como Código (74 recursos GCP)
│   └── README_TERRAFORM.md # PASO 1: Guía para crear y destruir la infraestructura en GCP
├── pipelines/              # Pipelines Medallion Batch y Streaming
│   ├── README_PIPELINES.md # PASO 2: Guía para poblar Bronze, Silver Iceberg, Gold y Pub/Sub
│   ├── streaming/          # Simulador PaySim + IoT hacia Cloud Pub/Sub
│   └── batch/              # Ingesta GCS Bronze + Apache Iceberg Silver + Modelo Estrella Gold
├── api/                    # API FastAPI + Dashboard Ejecutivo Web en Cloud Run
│   └── README_API.md       # PASO 3: Guía para construir, desplegar y apagar Cloud Run (`lumina-api`)
├── scripts/
│   └── check_gcp_env.sh    # Verificador rápido de proyecto GCP, gcloud, Terraform y ADC
├── CONTEXTO_Y_PLAN.md      # Plan maestro, entregables y estado del proyecto
└── README.md               # Portada y Guía Operativa Maestra (Levantar / Retomar / Apagar)
```

---

## Guía Operativa Maestra: Retomar, Levantar desde Cero y Apagar Todo

### Caso A — ¿Apagaste o reiniciaste tu computadora? (Cómo retomar en 10 segundos)

**No necesitas volver a levantar ningún servidor local.** Toda la plataforma corre **100% serverless en GCP** (GCS, BigQuery, Apache Iceberg, Pub/Sub, Workflows y Cloud Run siguen activos y escalan a cero sin cobrar en reposo).

Cuando enciendas tu computadora al día siguiente:
1. Abre la terminal en la carpeta del proyecto y verifica tu entorno GCP:
   ```bash
   cd lumina-bank-data-lakehouse-grupo5
   bash scripts/check_gcp_env.sh
   ```
2. Tus servicios en la nube ya responden directamente en tu navegador:
   - **Dashboard Ejecutivo BI:** https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard
   - **API Swagger:** https://lumina-api-5mkftqnxqq-uc.a.run.app/docs
   - **Presentación local:** `open docs/index.html` o `open docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf`
3. Si quieres demostrar flujo en vivo durante la clase, sigue el guion de 5 minutos en [`docs/GUION_DEMO_Y_PRESENTACION_FINAL.md`](./docs/GUION_DEMO_Y_PRESENTACION_FINAL.md).

---

### Caso B — Clonar y Levantar TODO desde Cero (Orden Exacto 0 → 1 → 2 → 3)

Cualquier persona con una cuenta de GCP (con facturación habilitada — todo corre dentro del Free Tier en reposo) puede replicar la plataforma completa en ~10 minutos siguiendo este **orden obligatorio**:

#### Paso 0: Requisitos previos y autenticación local
Tener instalados: **Google Cloud SDK (`gcloud` + `bq`)**, **Terraform (`>= 1.5`)** y **Python 3.10+**.

```bash
# 1. Clonar el repositorio
git clone https://github.com/paolo-portuguez/lumina-bank-data-lakehouse-grupo5.git
cd lumina-bank-data-lakehouse-grupo5

# 2. Copiar plantillas locales (ignoradas por Git) y colocar tu propio PROJECT_ID si usas otro proyecto
cp .env.example .env
cp terraform/terraform.tfvars.example terraform/terraform.tfvars

# 3. Autenticar tu cuenta de Google Cloud y credenciales para Terraform (ADC)
gcloud auth login
gcloud config set project grupo5-data-lakehouse-ucsur26
gcloud auth application-default login
gcloud auth application-default set-quota-project grupo5-data-lakehouse-ucsur26

# 4. Verificar que todo apunta al proyecto correcto
bash scripts/check_gcp_env.sh
```

#### Paso 1: Crear los 74 recursos base en GCP con Terraform
> Guía detallada: **[`terraform/README_TERRAFORM.md`](./terraform/README_TERRAFORM.md)**
```bash
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
```
*(Si GCP pide crear la identidad interna de Pub/Sub la primera vez, corre `gcloud beta services identity create --service=pubsub.googleapis.com --project=grupo5-data-lakehouse-ucsur26` y repite `terraform -chdir=terraform apply`).*

#### Paso 2: Poblar el Data Lakehouse Medallion (Bronze → Silver Iceberg → Gold + Streaming)
> Guía detallada: **[`pipelines/README_PIPELINES.md`](./pipelines/README_PIPELINES.md)**  
> *Nota si clonaste en **otro** `PROJECT_ID`: reemplaza `grupo5-data-lakehouse-ucsur26` por tu ID en los archivos `pipelines/batch/*.sql` antes de ejecutar `bq query`.*
```bash
# 2.1 Generar y subir 6 archivos crudos (maestros, PaySim 25k filas, IoT) a GCS Bronze
python3 pipelines/batch/01_generate_and_upload_bronze.py

# 2.2 Crear tablas externas BigLake en lumina_bronze
bq query --use_legacy_sql=false --location=US < pipelines/batch/02_bronze_external_tables.sql

# 2.3 Crear y poblar tablas abiertas Apache Iceberg en lumina_silver + GCS Silver
bq query --use_legacy_sql=false --location=US < pipelines/batch/03_silver_iceberg_medallion.sql

# 2.4 Materializar Modelo Estrella Gold (zero-copy con Google Trends y SEC) + 4 Vistas BI
bq query --use_legacy_sql=false --location=US < pipelines/batch/04_gold_star_schema.sql
bq query --use_legacy_sql=false --location=US < pipelines/batch/05_gold_bi_views.sql

# 2.5 Probar ingesta Streaming en tiempo real hacia Cloud Pub/Sub
python3 pipelines/streaming/01_publish_stream_simulator.py --mode peak --count 6
```

#### Paso 3: Construir y Desplegar la API FastAPI + Dashboard Ejecutivo en Cloud Run
> Guía detallada: **[`api/README_API.md`](./api/README_API.md)** *(no requiere Docker local; construye directo en Cloud Build)*
```bash
# 3.1 Construir imagen Docker en GCP y subirla a Artifact Registry (lumina-docker)
gcloud builds submit ./api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 \
  --tag=us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api:v2

# 3.2 Desplegar servicio serverless en Cloud Run (scale-to-zero, costo $0 en reposo)
gcloud run deploy lumina-api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 \
  --image=us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api:v2 \
  --service-account=lumina-sa-api@grupo5-data-lakehouse-ucsur26.iam.gserviceaccount.com \
  --set-env-vars="PROJECT_ID=grupo5-data-lakehouse-ucsur26,BQ_DATASET_GOLD=lumina_gold,BQ_LOCATION=US" \
  --min-instances=0 \
  --max-instances=10 \
  --memory=512Mi \
  --allow-unauthenticated
```

---

### Caso C — Cómo Apagar y Eliminar TODOS los Servicios (Orden Inverso — Costo \$0 Garantizado)

- **En reposo (antes de sustentar):** el entorno actual cuesta **\$0/mes** (`enable_redis = false`, `scheduler_paused = true`, Cloud Run en `--min-instances=0` y almacenamiento dentro del Free Tier).
- **Al finalizar el curso (Teardown total):** ejecuta estos **3 pasos en orden inverso** al despliegue para borrar absolutamente todo sin errores de dependencias:

```bash
# 1. Eliminar el servicio de Cloud Run (fue desplegado con gcloud, fuera de Terraform)
gcloud run services delete lumina-api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 --quiet

# 2. Eliminar la imagen Docker en Artifact Registry (permite a Terraform borrar el repositorio sin error)
gcloud artifacts docker images delete \
  us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api \
  --delete-tags --quiet

# 3. Destruir los 74 recursos administrados por Terraform (GCS, BigQuery, Pub/Sub, Workflows, IAM, Policy Tags)
terraform -chdir=terraform destroy
```

#### Verificación rápida de que no quedó ningún servicio activo
```bash
gcloud run services list --project=grupo5-data-lakehouse-ucsur26
gcloud storage buckets list --project=grupo5-data-lakehouse-ucsur26
bq ls --project_id=grupo5-data-lakehouse-ucsur26
gcloud redis instances list --region=us-central1 --project=grupo5-data-lakehouse-ucsur26 2>/dev/null || true
```
> Si los 4 comandos no listan recursos de Lumina Bank, tu cuenta queda **100% limpia y con \$0 de facturación**.

---

## Hoja de Ruta del Proyecto

- [x] **Fase 0:** Definición de arquitectura Data Lakehouse Medallion, estructura de portafolio GitHub y portal HTML5 interactivo.
- [x] **Entrega 1 (19 Dic 2026):** Blueprint End-to-End, Integración Multifuente y Sustentación Técnica, Económica y DRP/HA (consolidado en `docs/index.html` + `docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf`).
- [x] **Entrega 2 (22 Dic 2026):** Despliegue real con Terraform (74 recursos en `grupo5-data-lakehouse-ucsur26`), carga Bronze → **Apache Iceberg Silver** (`data/*.parquet` + `v0.metadata.json`) → **Modelo Estrella Gold** (25,000 tx + *zero-copy* Google Trends y SEC), Gobierno PII (SHA-256 + Policy Tags) y Streaming Pub/Sub validado (`pipelines/`).
- [x] **Entrega 3 (29 Dic 2026):** API **FastAPI** + **Dashboard Ejecutivo Web en vivo** en Cloud Run (`https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard` y `/docs`), guion de Demo End-to-End y Presentación Final consolidada (HTML5 + PDF con los 10 puntos obligatorios).
