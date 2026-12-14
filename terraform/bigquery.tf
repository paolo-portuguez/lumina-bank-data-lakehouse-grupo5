# Capa Analítica BigQuery + Conexión BigLake / Apache Iceberg (Medallion: Bronze Ext → Silver → Gold)

# 1. Dataset BRONZE (tablas externas / staging sobre GCS Bronze)
resource "google_bigquery_dataset" "bronze" {
  dataset_id                  = "lumina_bronze"
  friendly_name               = "Lumina Bank - Bronze (Raw / External)"
  description                 = "Capa Bronze: tablas externas y staging sin transformar sobre gs://${local.bucket_bronze_name}."
  location                    = var.data_location
  delete_contents_on_destroy  = var.environment != "prod"
  labels                      = merge(local.common_labels, { layer = "bronze" })

  depends_on = [google_project_service.lakehouse_apis]
}

# 2. Dataset SILVER (Data Lakehouse: tablas Apache Iceberg / BigLake limpias, enriquecidas y con enmascaramiento PII)
resource "google_bigquery_dataset" "silver" {
  dataset_id                  = "lumina_silver"
  friendly_name               = "Lumina Bank - Silver (Lakehouse Iceberg / Curated)"
  description                 = "Capa Silver: tablas abiertas Apache Iceberg / BigLake con transacciones ACID, limpieza, enriquecimiento multifuente y gobierno PII."
  location                    = var.data_location
  delete_contents_on_destroy  = var.environment != "prod"
  labels                      = merge(local.common_labels, { layer = "silver", format = "iceberg" })

  depends_on = [google_project_service.lakehouse_apis]
}

# 3. Dataset GOLD (Data Warehouse: Modelo Estrella listo para BI, Looker Studio y FastAPI)
resource "google_bigquery_dataset" "gold" {
  dataset_id                  = "lumina_gold"
  friendly_name               = "Lumina Bank - Gold (Star Schema Analytics)"
  description                 = "Capa Gold: Modelo Estrella (hechos y dimensiones conformadas) para Liquidez Diaria, KPIs Operativos, Benchmark SEC y Congestión de Infraestructura."
  location                    = var.data_location
  delete_contents_on_destroy  = var.environment != "prod"
  labels                      = merge(local.common_labels, { layer = "gold" })

  depends_on = [google_project_service.lakehouse_apis]
}

# 4. Conexión BigLake (Cloud Resource) para leer/escribir tablas Apache Iceberg en GCS desde BigQuery
resource "google_bigquery_connection" "biglake_iceberg" {
  connection_id = "lumina-biglake-iceberg"
  location      = var.data_location
  friendly_name = "Lumina Bank BigLake Iceberg Connection"
  description   = "Conexión gestionada para tablas BigLake / Apache Iceberg sobre GCS Bronze y Silver."
  cloud_resource {}

  depends_on = [google_project_service.lakehouse_apis]
}

# Permisos IAM para que la conexión BigLake acceda a GCS Silver (lectura/escritura Iceberg) y Bronze (solo lectura)
resource "google_storage_bucket_iam_member" "biglake_silver_admin" {
  bucket = google_storage_bucket.silver.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_bigquery_connection.biglake_iceberg.cloud_resource[0].service_account_id}"
}

resource "google_storage_bucket_iam_member" "biglake_bronze_viewer" {
  bucket = google_storage_bucket.bronze.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_bigquery_connection.biglake_iceberg.cloud_resource[0].service_account_id}"
}
