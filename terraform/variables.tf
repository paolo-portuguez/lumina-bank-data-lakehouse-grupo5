variable "project_id" {
  description = "ID del proyecto de Google Cloud Platform (ej. grupo5-data-lakehouse-ucsur26)."
  type        = string
}

variable "region" {
  description = "Región por defecto de GCP para los recursos del Data Lakehouse."
  type        = string
  default     = "us-central1"
}

variable "environment" {
  description = "Entorno de despliegue (dev, stg, prod)."
  type        = string
  default     = "dev"
}
