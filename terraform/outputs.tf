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
  description = "Región activa configurada para el Data Lakehouse."
  value       = var.region
}
