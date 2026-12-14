output "gcp_project_id" {
  description = "ID del proyecto GCP enlazado."
  value       = data.google_project.current.project_id
}

output "gcp_project_name" {
  description = "Nombre del proyecto GCP enlazado."
  value       = data.google_project.current.name
}

output "gcp_project_number" {
  description = "Número del proyecto GCP enlazado."
  value       = data.google_project.current.number
}

output "gcp_region" {
  description = "Región de cómputo configurada."
  value       = var.region
}

output "gcp_data_location" {
  description = "Ubicación multi-región de BigQuery, BigLake/Iceberg y GCS Bronze/Silver."
  value       = var.data_location
}

# Buckets GCS
output "gcs_buckets" {
  description = "Nombres y URIs de los buckets del Data Lakehouse."
  value = {
    bronze = google_storage_bucket.bronze.url
    silver = google_storage_bucket.silver.url
    temp   = google_storage_bucket.temp.url
  }
}

# BigQuery + BigLake / Iceberg
output "bigquery_datasets" {
  description = "Datasets creados en BigQuery por capa Medallion."
  value = {
    bronze = google_bigquery_dataset.bronze.dataset_id
    silver = google_bigquery_dataset.silver.dataset_id
    gold   = google_bigquery_dataset.gold.dataset_id
  }
}

output "biglake_iceberg_connection_id" {
  description = "ID completo de la conexión BigLake para tablas Apache Iceberg en BigQuery."
  value       = google_bigquery_connection.biglake_iceberg.id
}

# Pub/Sub Streaming
output "pubsub_topics" {
  description = "Tópicos de Cloud Pub/Sub para ingesta streaming y DLQ."
  value = {
    transactions = google_pubsub_topic.transactions.id
    telemetry    = google_pubsub_topic.telemetry.id
    dlq          = google_pubsub_topic.dlq.id
  }
}

# Service Accounts
output "service_accounts" {
  description = "Cuentas de servicio creadas bajo principio de mínimo privilegio."
  value = {
    ingestion    = google_service_account.ingestion.email
    pipelines    = google_service_account.pipelines.email
    orchestrator = google_service_account.orchestrator.email
    api          = google_service_account.api.email
  }
}

# Artifact Registry & Orquestación
output "artifact_registry_docker_url" {
  description = "URL del repositorio Docker en Artifact Registry."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.docker.repository_id}"
}

output "workflow_name" {
  description = "Nombre del orquestador en Cloud Workflows."
  value       = google_workflows_workflow.medallion_orchestrator.name
}

# Gobierno de Datos (Policy Tags)
output "pii_policy_tag_account_id" {
  description = "Policy Tag de BigQuery para enmascaramiento SHA256 de cuentas bancarias (PII)."
  value       = google_data_catalog_policy_tag.pii_account_id.name
}

output "pii_data_masking_policy" {
  description = "Política de enmascaramiento dinámico SHA256 en BigQuery (solo si enable_data_masking_policy = true en proyectos con Organización GCP)."
  value       = var.enable_data_masking_policy ? google_bigquery_datapolicy_data_policy.pii_sha256_masking[0].name : "disabled (requiere Organización GCP; Policy Tags activos + enmascaramiento SHA256 vía SQL/vistas)"
}

# Hot Layer (Redis)
output "redis_host" {
  description = "Host de Memorystore Redis (solo si enable_redis = true)."
  value       = var.enable_redis ? google_redis_instance.hot_layer[0].host : "disabled (enable_redis=false)"
}
