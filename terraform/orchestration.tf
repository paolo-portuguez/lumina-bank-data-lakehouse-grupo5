# Orquestación Serverless: Cloud Workflows + Cloud Scheduler (costo $0 en reposo)

resource "google_workflows_workflow" "medallion_orchestrator" {
  name                = "lumina-medallion-orchestrator"
  region              = var.region
  description         = "Orquestador serverless End-to-End del Lakehouse Medallion (Bronze -> Silver Iceberg -> Gold Modelo Estrella)."
  service_account     = google_service_account.orchestrator.id
  deletion_protection = var.environment == "prod"
  labels              = merge(local.common_labels, { layer = "orchestration" })

  source_contents = <<-EOF
    main:
      params: [args]
      steps:
        - init:
            assign:
              - project_id: $${sys.get_env("GOOGLE_CLOUD_PROJECT_ID")}
              - run_date: $${default(map.get(args, "run_date"), text.split(time.format(sys.now()), "T")[0])}
        - log_start:
            call: sys.log
            args:
              text: $${"Iniciando pipeline Medallion de Lumina Bank para fecha " + run_date}
              severity: INFO
        - verify_gold_dataset:
            call: googleapis.bigquery.v2.datasets.get
            args:
              projectId: $${project_id}
              datasetId: "${google_bigquery_dataset.gold.dataset_id}"
            result: gold_info
        - return_status:
            return:
              status: "READY"
              project: $${project_id}
              run_date: $${run_date}
              gold_dataset: $${gold_info.id}
  EOF

  depends_on = [google_project_service.lakehouse_apis]
}

# Trigger diario (05:00 AM Lima) para Planes Diarios de Liquidez e Informes Operativos
# Se mantiene pausado (scheduler_paused = true) hasta desplegar los pipelines de Entrega 2
resource "google_cloud_scheduler_job" "daily_liquidity_trigger" {
  name        = "lumina-daily-liquidity-trigger"
  description = "Dispara diariamente el orquestador Medallion de Lumina Bank (05:00 America/Lima)."
  region      = var.region
  schedule    = "0 5 * * *"
  time_zone   = "America/Lima"
  paused      = var.scheduler_paused

  http_target {
    http_method = "POST"
    uri         = "https://workflowexecutions.googleapis.com/v1/projects/${var.project_id}/locations/${var.region}/workflows/${google_workflows_workflow.medallion_orchestrator.name}/executions"
    body        = base64encode(jsonencode({ argument = "{}" }))

    oauth_token {
      service_account_email = google_service_account.orchestrator.email
    }
  }

  depends_on = [
    google_project_service.lakehouse_apis,
    google_project_iam_member.orchestrator_roles,
  ]
}
