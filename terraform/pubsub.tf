# Capa de Ingesta Streaming: Cloud Pub/Sub (Transacciones PaySim, Telemetría IoT/Cajeros y Dead Letter Queue)

# 1. Dead Letter Topic para resiliencia y reprocesamiento de eventos fallidos
resource "google_pubsub_topic" "dlq" {
  name   = "lumina-streaming-dlq"
  labels = merge(local.common_labels, { layer = "ingestion", role = "dlq" })

  message_retention_duration = "604800s" # 7 días de retención para auditoría/reproceso

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_pubsub_subscription" "dlq_sub" {
  name   = "lumina-streaming-dlq-sub"
  topic  = google_pubsub_topic.dlq.id
  labels = merge(local.common_labels, { layer = "ingestion", role = "dlq" })

  message_retention_duration = "604800s"
  retain_acked_messages      = false
  ack_deadline_seconds       = 60
}

# 2. Tópico principal de Transacciones Financieras en Tiempo Real (PaySim Stream)
resource "google_pubsub_topic" "transactions" {
  name   = "lumina-transactions-stream"
  labels = merge(local.common_labels, { layer = "ingestion", domain = "fraud" })

  message_retention_duration = "86400s" # 24 horas de replay para DRP

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_pubsub_subscription" "transactions_dataflow" {
  name   = "lumina-transactions-dataflow-sub"
  topic  = google_pubsub_topic.transactions.id
  labels = merge(local.common_labels, { layer = "ingestion", consumer = "dataflow" })

  ack_deadline_seconds       = 60
  message_retention_duration = "86400s"

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dlq.id
    max_delivery_attempts = 5
  }

  depends_on = [
    google_pubsub_topic_iam_member.pubsub_sa_dlq_publisher,
  ]
}

# 3. Tópico de Telemetría y Salud de Cajeros / Terminales (IoT Stream)
resource "google_pubsub_topic" "telemetry" {
  name   = "lumina-atm-telemetry-stream"
  labels = merge(local.common_labels, { layer = "ingestion", domain = "infrastructure" })

  message_retention_duration = "86400s"

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_pubsub_subscription" "telemetry_dataflow" {
  name   = "lumina-atm-telemetry-dataflow-sub"
  topic  = google_pubsub_topic.telemetry.id
  labels = merge(local.common_labels, { layer = "ingestion", consumer = "dataflow" })

  ack_deadline_seconds       = 60
  message_retention_duration = "86400s"

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dlq.id
    max_delivery_attempts = 5
  }

  depends_on = [
    google_pubsub_topic_iam_member.pubsub_sa_dlq_publisher,
  ]
}

# Permisos del Pub/Sub Service Agent para enrutar mensajes fallidos hacia el DLQ
locals {
  pubsub_service_agent = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

resource "google_pubsub_topic_iam_member" "pubsub_sa_dlq_publisher" {
  topic  = google_pubsub_topic.dlq.name
  role   = "roles/pubsub.publisher"
  member = local.pubsub_service_agent
}

resource "google_pubsub_subscription_iam_member" "pubsub_sa_tx_subscriber" {
  subscription = google_pubsub_subscription.transactions_dataflow.name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_service_agent
}

resource "google_pubsub_subscription_iam_member" "pubsub_sa_telemetry_subscriber" {
  subscription = google_pubsub_subscription.telemetry_dataflow.name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_service_agent
}
