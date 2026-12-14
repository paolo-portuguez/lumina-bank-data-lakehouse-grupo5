# Infraestructura como Código (Terraform) — Lumina Bank Data Lakehouse

Este directorio define y aprovisiona de forma declarativa toda la infraestructura base del **Data Lakehouse Medallion (Bronze → Silver → Gold) + Hot Layer** sobre **Google Cloud Platform (GCP)** para el proyecto **Lumina Bank (DataBank Metropolitan)**.

---

## 1. Mapa de Archivos y Recursos que se Despliegan

| Archivo | Capa de Arquitectura | Recursos Creados en GCP | Propósito en Lumina Bank |
| :--- | :--- | :--- | :--- |
| `versions.tf` | Base IaC | Versión Terraform `>= 1.5` y provider `hashicorp/google ~> 6.0` | Garantiza reproducibilidad del despliegue entre todos los integrantes del equipo. |
| `providers.tf` | Base IaC | Provider `google` + `data.google_project.current` | Enlaza Terraform al proyecto `grupo5-data-lakehouse-ucsur26`. |
| `variables.tf` | Configuración | Variables `project_id`, `region`, `data_location`, flags de costo | Centraliza parámetros y etiquetas (`labels`) comunes. |
| `apis.tf` | Plataforma GCP | 19 `google_project_service` | Habilita APIs: BigQuery, BigLake, Analytics Hub, Pub/Sub, Dataflow, Dataproc, Cloud Run, Workflows, Scheduler, Dataplex, Data Catalog, DLP, Artifact Registry. |
| `storage.tf` | **Bronze / Silver / Temp** | 3 buckets GCS + prefijos iniciales | **Bronze** (raw inmutable + versionado + lifecycle a Nearline 90d / Coldline 365d), **Silver** (tablas Apache Iceberg / BigLake) y **Temp** (staging regional con borrado automático a los 7 días). |
| `bigquery.tf` | **Lakehouse / Warehouse** | Datasets `lumina_bronze`, `lumina_silver`, `lumina_gold` + conexión BigLake `lumina-biglake-iceberg` + IAM GCS | Soporta tablas **Apache Iceberg / BigLake** en Silver y el **Modelo Estrella** en Gold, además de *zero-copy JOIN* con Google Trends, SEC y EDI. |
| `pubsub.tf` | **Ingesta Streaming** | Tópicos `lumina-transactions-stream`, `lumina-atm-telemetry-stream`, `lumina-streaming-dlq` + suscripciones + IAM DLQ | Absorbe picos de días de pago/Cyber Monday con reintentos exponenciales y **Dead Letter Queue** para tolerancia a fallos. |
| `iam.tf` | **Seguridad y Contenedores** | 4 Service Accounts (`ingestion`, `pipelines`, `orchestrator`, `api`) + roles IAM + Artifact Registry `lumina-docker` | Aplica el **principio de mínimo privilegio** por capa y aloja imágenes Docker para Cloud Run Jobs y FastAPI. |
| `governance.tf` | **Gobierno de Datos** | Taxonomía Data Catalog, Policy Tags PII, máscara dinámica **SHA256** opcional (`enable_data_masking_policy = false`) y KMS opcional | Protege cuentas bancarias (`nameOrig`, `nameDest`) y geolocalización mediante seguridad a nivel de columna (Data Policy requiere Organización GCP). |
| `orchestration.tf` | **Orquestación** | `Cloud Workflows` (`lumina-medallion-orchestrator`) + `Cloud Scheduler` diario (pausado) | Coordina el flujo Medallion batch sin costo fijo (alternativa serverless a Cloud Composer). |
| `hot_layer.tf` | **Capa Hot (`<10 ms`)** | `Memorystore for Redis` (desactivado por defecto: `enable_redis = false`) | Se enciende únicamente durante pruebas/demo de fraude y saldos en tiempo real para evitar cargos por hora en reposo. |
| `outputs.tf` | Salidas | URIs de buckets, datasets, tópicos, Service Accounts, Policy Tag y conexión BigLake | Entrega los identificadores exactos que consumirán los pipelines y la API. |

---

## 2. Decisiones Técnicas y de Costo Clave

1. **Multi-región `US` para Datos (`data_location = "US"`) vs. `us-central1` para Cómputo (`region = "us-central1"`):**
   - Los datasets públicos oficiales del caso (`bigquery-public-data.google_trends`, `sec_quarterly_financials` y Analytics Hub EDI) viven en **`US`**.
   - Colocar BigQuery y los buckets Bronze/Silver en `US` permite:
     - **Zero-copy JOIN** directo desde SQL sin copiar datos entre regiones.
     - Compatibilidad 100% con **BigQuery Managed Tables for Apache Iceberg** (exige misma ubicación entre dataset y bucket GCS).
     - **Alta Disponibilidad (HA/DRP)** multi-región real.
   - Los servicios de cómputo (Dataflow, Dataproc Serverless, Cloud Run, Workflows, Artifact Registry) y el bucket `temp` operan en `us-central1` (bajo costo y baja latencia).
2. **Costo \$0 en reposo en entorno `dev`:**
   - Todos los recursos activos por defecto son *serverless* o de pago por uso.
   - `enable_redis = false` evita cargos por hora de Memorystore hasta que hagamos pruebas en vivo.
   - `enable_kms = false` evita crear KeyRings irreversibles en etapas tempranas.
   - `enable_data_masking_policy = false` omite `google_bigquery_datapolicy_data_policy` en proyectos personales/académicos sin Organización GCP (los Policy Tags de Data Catalog siguen activos y el enmascaramiento SHA256 se aplica mediante vistas/SQL).
   - `scheduler_paused = true` evita ejecuciones diarias automáticas mientras desarrollamos los pipelines de Entrega 2.

---

## 3. Guía Paso a Paso de Comandos (Ejecución Manual)

Ejecuta estos comandos desde la **raíz del repositorio** (`lumina-bank-data-lakehouse-grupo5`):

> **Importante:** Si tu terminal ya está dentro de la carpeta `terraform/` (prompt `... terraform %`), primero vuelve a la raíz con `cd ..`, **o bien** omite `-chdir=terraform` en los comandos (por ejemplo: `terraform plan -out=tfplan`, `terraform apply tfplan`, `terraform output`).

### Paso 1: Verificar entorno, proyecto GCP, Terraform y credenciales ADC
```bash
bash scripts/check_gcp_env.sh
```
> Confirma que `gcloud`, `terraform` y `application_default_credentials.json` apuntan a `grupo5-data-lakehouse-ucsur26`.

### Paso 2: Inicializar Terraform y descargar providers
```bash
terraform -chdir=terraform init
```
> Lee `versions.tf`, descarga el plugin oficial `hashicorp/google` en `terraform/.terraform/` y genera el archivo de bloqueo `.terraform.lock.hcl`. No modifica nada en GCP.

### Paso 3: Validar sintaxis y consistencia de archivos `.tf`
```bash
terraform -chdir=terraform validate
```
> Verifica localmente que no existan errores de sintaxis, referencias rotas ni tipos incorrectos antes de consultar la nube.

### Paso 4: Generar y revisar el plan de ejecución (sin crear nada todavía)
```bash
terraform -chdir=terraform plan -out=tfplan
```
> Consulta el estado real de GCP, lo compara con tus archivos `.tf` y guarda el plan exacto (`74 to add, 0 to change, 0 to destroy` con flags por defecto) en `terraform/tfplan`.

### Paso 5: Aplicar la infraestructura real en GCP
```bash
terraform -chdir=terraform apply tfplan
```
> Crea los 74 recursos en orden de dependencias (primero APIs, luego buckets/datasets/tópicos/Service Accounts/IAM/políticas y orquestador) y guarda el estado en `terraform/terraform.tfstate` (ignorado por Git).
>
> **Nota sobre Pub/Sub DLQ (si ocurre en el primer `apply`):** en proyectos GCP recién creados, el agente interno de Pub/Sub (`gcp-sa-pubsub`) puede tardar unos segundos en aparecer la primera vez que se habilita `pubsub.googleapis.com`. Si Terraform indica que esa Service Account aún no existe, ejecuta:
> ```bash
> gcloud beta services identity create --service=pubsub.googleapis.com --project=grupo5-data-lakehouse-ucsur26
> terraform -chdir=terraform apply
> ```

### Paso 6: Ver los outputs generados y comprobar idempotencia
```bash
terraform -chdir=terraform output
terraform -chdir=terraform plan
```
> `output` muestra las URIs de buckets, datasets, tópicos, Service Accounts, conexión BigLake/Iceberg y Policy Tag PII. El segundo `plan` debe responder `No changes. Your infrastructure matches the configuration.`

---

## 4. Comandos de Verificación en GCP (Comprobar lo Creado)

Una vez finalizado `terraform apply`, puedes inspeccionar los recursos reales desde la CLI de Google Cloud:

```bash
# 1. Ver buckets GCS (Bronze, Silver, Temp)
gcloud storage buckets list --project=grupo5-data-lakehouse-ucsur26

# 2. Ver datasets de BigQuery (lumina_bronze, lumina_silver, lumina_gold)
bq ls --project_id=grupo5-data-lakehouse-ucsur26

# 3. Ver la conexión BigLake / Apache Iceberg
bq ls --connection --location=US --project_id=grupo5-data-lakehouse-ucsur26

# 4. Ver tópicos y suscripciones de Cloud Pub/Sub
gcloud pubsub topics list --project=grupo5-data-lakehouse-ucsur26
gcloud pubsub subscriptions list --project=grupo5-data-lakehouse-ucsur26

# 5. Ver Service Accounts de mínimo privilegio
gcloud iam service-accounts list --project=grupo5-data-lakehouse-ucsur26

# 6. Ver el repositorio Docker en Artifact Registry
gcloud artifacts repositories list --location=us-central1 --project=grupo5-data-lakehouse-ucsur26

# 7. Ver el orquestador en Cloud Workflows y el trigger en Cloud Scheduler (PAUSED)
gcloud workflows list --location=us-central1 --project=grupo5-data-lakehouse-ucsur26
gcloud scheduler jobs list --location=us-central1 --project=grupo5-data-lakehouse-ucsur26
```

### Prueba en vivo del orquestador (costo \$0)
```bash
gcloud workflows run lumina-medallion-orchestrator \
  --location=us-central1 \
  --project=grupo5-data-lakehouse-ucsur26
```
> **Resultado esperado:** `state: SUCCEEDED` y `"status": "READY"` devolviendo el ID de `lumina_gold` (confirma conectividad real entre Cloud Workflows, IAM y BigQuery).

---

## 5. Guardar y Subir la Infraestructura a GitHub

```bash
# Verifica que NO aparezcan archivos sensibles (terraform.tfvars, tfplan, *.tfstate)
git status

# Commit y push de la infraestructura documentada
git add .gitignore README.md scripts/check_gcp_env.sh terraform/
git commit -m "feat(terraform): infraestructura Data Lakehouse Medallion en GCP"
git push origin main
```

---

## 6. Activar Recursos Opcionales o Eliminar Toda la Infraestructura (Teardown \$0)

- **Encender Memorystore Redis solo para demo en vivo:**
  ```bash
  terraform -chdir=terraform apply -var="enable_redis=true"
  ```
- **Apagar Redis al terminar la demo (volver a \$0 en reposo):**
  ```bash
  terraform -chdir=terraform apply -var="enable_redis=false"
  ```
- **Destruir toda la infraestructura al finalizar el curso (en orden correcto):**
  > **Importante:** si ya desplegaste la API `lumina-api` en Cloud Run (Paso 3), primero elimina el servicio de Cloud Run y la imagen Docker (ver [`../api/README_API.md`](../api/README_API.md#6-apagar-y-eliminar-el-servicio-de-cloud-run-teardown)), y luego ejecuta:
  ```bash
  terraform -chdir=terraform destroy
  ```

---

## Siguiente Paso en el Flujo Completo

Una vez creada la infraestructura, continúa con **[`../pipelines/README_PIPELINES.md`](../pipelines/README_PIPELINES.md)** para poblar Bronze, Silver Apache Iceberg, Gold Modelo Estrella y Streaming Pub/Sub.
