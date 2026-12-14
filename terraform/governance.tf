# Gobierno de Datos y Seguridad Criptográfica: Policy Tags (Enmascaramiento PII) y Cloud KMS (CMEK opcional)

# 1. Taxonomía de Data Catalog / Dataplex para Clasificación y Enmascaramiento Dinámico de PII en BigQuery
resource "google_data_catalog_taxonomy" "pii_taxonomy" {
  region                 = lower(var.data_location)
  display_name           = "Lumina Bank - Clasificacion PII"
  description            = "Taxonomía de gobierno de datos para proteger identificadores bancarios y datos personales (PII) en Silver/Gold."
  activated_policy_types = ["FINE_GRAINED_ACCESS_CONTROL"]

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_data_catalog_policy_tag" "pii_account_id" {
  taxonomy     = google_data_catalog_taxonomy.pii_taxonomy.id
  display_name = "PII_Alta_Cuenta_Bancaria"
  description  = "Identificadores de cuentas de clientes y comercios (nameOrig, nameDest). Requiere enmascaramiento SHA256 para analistas."
}

resource "google_data_catalog_policy_tag" "pii_geo_location" {
  taxonomy     = google_data_catalog_taxonomy.pii_taxonomy.id
  display_name = "PII_Media_Geolocalizacion"
  description  = "Coordenadas exactas de transacciones o terminales de clientes."
}

# Política de enmascaramiento dinámico (SHA256) aplicable automáticamente a columnas etiquetadas con PII_Alta_Cuenta_Bancaria.
# Desactivada por defecto (enable_data_masking_policy = false) porque BigQuery Data Policies exige que el proyecto
# pertenezca a una Organización GCP (Google Workspace / Cloud Identity). En proyectos sin organización, los Policy Tags
# de Data Catalog siguen activos y el enmascaramiento SHA256 se aplica mediante vistas autorizadas / SQL en Silver/Gold.
resource "google_bigquery_datapolicy_data_policy" "pii_sha256_masking" {
  count            = var.enable_data_masking_policy ? 1 : 0
  location         = lower(var.data_location)
  data_policy_id   = "lumina_pii_sha256_mask"
  policy_tag       = google_data_catalog_policy_tag.pii_account_id.name
  data_policy_type = "DATA_MASKING_POLICY"

  data_masking_policy {
    predefined_expression = "SHA256"
  }

  depends_on = [google_project_service.lakehouse_apis]
}

# 2. Cloud KMS (CMEK - Propiedad Criptográfica de los Datos de Lumina Bank)
# Desactivado por defecto en dev (enable_kms = false) porque los KeyRings de GCP no se pueden eliminar tras crearse.
resource "google_kms_key_ring" "lakehouse_keyring" {
  count    = var.enable_kms ? 1 : 0
  name     = "lumina-lakehouse-keyring-${var.environment}"
  location = lower(var.data_location)

  depends_on = [google_project_service.lakehouse_apis]
}

resource "google_kms_crypto_key" "lakehouse_key" {
  count           = var.enable_kms ? 1 : 0
  name            = "lumina-data-cmek"
  key_ring        = google_kms_key_ring.lakehouse_keyring[0].id
  rotation_period = "7776000s" # Rotación automática cada 90 días

  lifecycle {
    prevent_destroy = true
  }
}
