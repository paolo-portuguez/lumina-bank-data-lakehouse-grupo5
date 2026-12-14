# Habilitación declarativa de APIs de GCP requeridas por el Data Lakehouse de Lumina Bank

locals {
  base_apis = toset([
    "analyticshub.googleapis.com",
    "artifactregistry.googleapis.com",
    "biglake.googleapis.com",
    "bigquery.googleapis.com",
    "bigqueryconnection.googleapis.com",
    "bigquerydatapolicy.googleapis.com",
    "bigquerystorage.googleapis.com",
    "cloudbuild.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "cloudscheduler.googleapis.com",
    "datacatalog.googleapis.com",
    "dataflow.googleapis.com",
    "dataplex.googleapis.com",
    "dataproc.googleapis.com",
    "dlp.googleapis.com",
    "iam.googleapis.com",
    "pubsub.googleapis.com",
    "run.googleapis.com",
    "storage.googleapis.com",
    "workflows.googleapis.com",
  ])

  optional_apis = toset(concat(
    var.enable_redis ? ["redis.googleapis.com"] : [],
    var.enable_kms ? ["cloudkms.googleapis.com"] : []
  ))

  enabled_apis = setunion(local.base_apis, local.optional_apis)
}

resource "google_project_service" "lakehouse_apis" {
  for_each = local.enabled_apis

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}
