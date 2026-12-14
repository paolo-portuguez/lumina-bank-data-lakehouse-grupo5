# Capa Hot (In-Memory <10 ms): Memorystore for Redis
# Opcional mediante var.enable_redis (false por defecto en dev para mantener costo $0 en reposo)

resource "google_redis_instance" "hot_layer" {
  count          = var.enable_redis ? 1 : 0
  name           = "lumina-hot-redis-${var.environment}"
  display_name   = "Lumina Bank - Hot Layer Redis (Fraude y Saldos <10ms)"
  tier           = var.environment == "prod" ? "STANDARD_HA" : "BASIC"
  memory_size_gb = 1
  region         = var.region
  redis_version  = "REDIS_7_0"
  auth_enabled   = true
  labels         = merge(local.common_labels, { layer = "hot" })

  depends_on = [google_project_service.lakehouse_apis]
}
