# Seguridad IAM (Principio de Mínimo Privilegio) y Artifact Registry para contenedores

# ------------------------------------------------------------------------------
# 1. Service Accounts por Capa de la Arquitectura
# ------------------------------------------------------------------------------

resource "google_service_account" "ingestion" {
  account_id   = "lumina-sa-ingestion"
  display_name = "Lumina Bank - Ingesta (Streaming & Google Drive)"
  description  = "Publica eventos en Pub/Sub y deposita archivos crudos en GCS Bronze."
  depends_on   = [google_project_service.lakehouse_apis]
}

resource "google_service_account" "pipelines" {
  account_id   = "lumina-sa-pipelines"
  display_name = "Lumina Bank - Pipelines (Dataflow & Dataproc Serverless)"
  description  = "Ejecuta transformaciones Medallion (Bronze -> Silver Iceberg -> Gold)."
  depends_on   = [google_project_service.lakehouse_apis]
}

resource "google_service_account" "orchestrator" {
  account_id   = "lumina-sa-orchestrator"
  display_name = "Lumina Bank - Orquestación (Cloud Workflows & Scheduler)"
  description  = "Coordina la ejecución diaria de los pipelines batch y consultas SQL."
  depends_on   = [google_project_service.lakehouse_apis]
}

resource "google_service_account" "api" {
  account_id   = "lumina-sa-api"
  display_name = "Lumina Bank - Exposición (FastAPI en Cloud Run)"
  description  = "Acceso de solo lectura a la capa Gold (BigQuery) y capa Hot (Redis)."
  depends_on   = [google_project_service.lakehouse_apis]
}

# ------------------------------------------------------------------------------
# 2. Permisos de Mínimo Privilegio
# ------------------------------------------------------------------------------

# Ingesta: escribir en Bronze y publicar en Pub/Sub
resource "google_storage_bucket_iam_member" "ingestion_bronze_writer" {
  bucket = google_storage_bucket.bronze.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.ingestion.email}"
}

resource "google_pubsub_topic_iam_member" "ingestion_tx_publisher" {
  topic  = google_pubsub_topic.transactions.name
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:${google_service_account.ingestion.email}"
}

resource "google_pubsub_topic_iam_member" "ingestion_telemetry_publisher" {
  topic  = google_pubsub_topic.telemetry.name
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:${google_service_account.ingestion.email}"
}

# Pipelines (Dataflow / Dataproc): leer Bronze, gestionar Silver y Temp, consumir Pub/Sub, operar BigQuery
resource "google_storage_bucket_iam_member" "pipelines_bronze_viewer" {
  bucket = google_storage_bucket.bronze.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.pipelines.email}"
}

resource "google_storage_bucket_iam_member" "pipelines_silver_admin" {
  bucket = google_storage_bucket.silver.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.pipelines.email}"
}

resource "google_storage_bucket_iam_member" "pipelines_temp_admin" {
  bucket = google_storage_bucket.temp.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.pipelines.email}"
}

resource "google_project_iam_member" "pipelines_roles" {
  for_each = toset([
    "roles/bigquery.jobUser",
    "roles/bigquery.dataEditor",
    "roles/dataflow.worker",
    "roles/dataproc.worker",
    "roles/pubsub.subscriber",
    "roles/logging.logWriter",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.pipelines.email}"
}

# Orquestador (Cloud Workflows / Scheduler): invocar workflows y disparar jobs de BigQuery/Dataproc/Run
resource "google_project_iam_member" "orchestrator_roles" {
  for_each = toset([
    "roles/workflows.invoker",
    "roles/bigquery.jobUser",
    "roles/bigquery.metadataViewer",
    "roles/dataproc.editor",
    "roles/run.invoker",
    "roles/logging.logWriter",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.orchestrator.email}"
}

# API (FastAPI en Cloud Run): solo lectura sobre BigQuery Gold + ejecutar consultas
resource "google_bigquery_dataset_iam_member" "api_gold_viewer" {
  dataset_id = google_bigquery_dataset.gold.dataset_id
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.api.email}"
}

resource "google_project_iam_member" "api_bq_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.api.email}"
}

# ------------------------------------------------------------------------------
# 3. Artifact Registry para imágenes Docker (Cloud Run Jobs + FastAPI)
# ------------------------------------------------------------------------------

resource "google_artifact_registry_repository" "docker" {
  location      = var.region
  repository_id = "lumina-docker"
  description   = "Imágenes Docker de Lumina Bank (ingesta batch Google Drive y FastAPI en Cloud Run)."
  format        = "DOCKER"
  labels        = local.common_labels

  depends_on = [google_project_service.lakehouse_apis]
}
