# Capa de Almacenamiento GCS: Bronze (Raw), Silver (Apache Iceberg / BigLake) y Temp (Staging)

# 1. BRONZE: Data Lake inmutable con datos crudos (Parquet, Avro, CSV, JSON)
resource "google_storage_bucket" "bronze" {
  name                        = local.bucket_bronze_name
  location                    = var.data_location
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.environment != "prod"
  labels                      = merge(local.common_labels, { layer = "bronze" })

  versioning {
    enabled = true
  }

  # Optimización de costos (Autotiering / Lifecycle): datos históricos fríos pasan a Nearline y Coldline
  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type          = "SetStorageClass"
      storage_class = "NEARLINE"
    }
  }

  lifecycle_rule {
    condition {
      age = 365
    }
    action {
      type          = "SetStorageClass"
      storage_class = "COLDLINE"
    }
  }

  depends_on = [google_project_service.lakehouse_apis]
}

# Estructura lógica inicial en Bronze por origen de datos
resource "google_storage_bucket_object" "bronze_folders" {
  for_each = toset([
    "paysim_transactions/",
    "iot_atm_telemetry/",
    "gdrive_masters/",
    "gdrive_events/",
  ])

  name    = each.value
  content = " "
  bucket  = google_storage_bucket.bronze.name
}

# 2. SILVER: Almacenamiento Lakehouse para tablas abiertas Apache Iceberg / BigLake
resource "google_storage_bucket" "silver" {
  name                        = local.bucket_silver_name
  location                    = var.data_location
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.environment != "prod"
  labels                      = merge(local.common_labels, { layer = "silver", format = "iceberg" })

  versioning {
    enabled = true
  }

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_storage_bucket_object" "silver_folders" {
  for_each = toset([
    "iceberg_warehouse/",
    "curated_parquet/",
  ])

  name    = each.value
  content = " "
  bucket  = google_storage_bucket.silver.name
}

# 3. TEMP / STAGING: Bucket regional (us-central1) para Dataflow, Dataproc Serverless y artefactos de jobs
resource "google_storage_bucket" "temp" {
  name                        = local.bucket_temp_name
  location                    = var.region
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true
  labels                      = merge(local.common_labels, { layer = "temp" })

  # Limpieza automática a los 7 días para evitar acumulación de archivos temporales
  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.lakehouse_apis]
}
