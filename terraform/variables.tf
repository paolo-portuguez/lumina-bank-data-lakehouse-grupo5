variable "project_id" {
  description = "ID del proyecto de Google Cloud Platform (ej. grupo5-data-lakehouse-ucsur26)."
  type        = string
}

variable "region" {
  description = "Región de cómputo por defecto en GCP (Dataflow, Dataproc, Cloud Run, Workflows, Artifact Registry)."
  type        = string
  default     = "us-central1"
}

variable "data_location" {
  description = "Ubicación multi-región para BigQuery, BigLake/Iceberg y buckets Bronze/Silver (US permite zero-copy JOIN con SEC, Google Trends y EDI + HA multi-región)."
  type        = string
  default     = "US"
}

variable "environment" {
  description = "Entorno de despliegue (dev, stg, prod)."
  type        = string
  default     = "dev"
}

variable "enable_redis" {
  description = "Activa Memorystore for Redis (Hot Layer <10ms). Mantener en false en dev cuando no se ejecutan pruebas para evitar costo fijo por hora."
  type        = bool
  default     = false
}

variable "enable_kms" {
  description = "Activa Cloud KMS (CMEK) para cifrado gestionado por el cliente. Mantener en false en pruebas tempranas (los KeyRings en GCP no se eliminan)."
  type        = bool
  default     = false
}

variable "enable_data_masking_policy" {
  description = "Activa BigQuery Data Policy de enmascaramiento dinámico SHA256. Requiere que el proyecto pertenezca a una Organización de GCP (Google Workspace / Cloud Identity); mantener en false en proyectos sin organización (los Policy Tags de Data Catalog siguen activos)."
  type        = bool
  default     = false
}

variable "scheduler_paused" {
  description = "Mantiene pausado el Cloud Scheduler diario hasta desplegar los pipelines de Entrega 2."
  type        = bool
  default     = true
}

locals {
  common_labels = {
    project     = "lumina-bank"
    managed_by  = "terraform"
    environment = var.environment
    team        = "grupo5"
  }

  bucket_bronze_name = "${var.project_id}-bronze"
  bucket_silver_name = "${var.project_id}-silver"
  bucket_temp_name   = "${var.project_id}-temp"
}
