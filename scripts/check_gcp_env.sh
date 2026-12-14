#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

echo "=== Variables de entorno del proyecto ==="
echo "PROJECT_ID           : ${PROJECT_ID:-<no definido>}"
echo "GOOGLE_CLOUD_PROJECT : ${GOOGLE_CLOUD_PROJECT:-<no definido>}"
echo "CLOUDSDK_CORE_PROJECT: ${CLOUDSDK_CORE_PROJECT:-<no definido>}"
echo "GCP_REGION           : ${GCP_REGION:-<no definido>}"
echo "TF_VAR_project_id    : ${TF_VAR_project_id:-<no definido>}"
echo ""

# Asegura rutas comunes locales (gcloud SDK y binarios en ~/.local/bin)
for dir in "$HOME/google-cloud-sdk/bin" "$HOME/.local/bin" "/opt/homebrew/bin"; do
  if [ -d "$dir" ] && [[ ":$PATH:" != *":$dir:"* ]]; then
    export PATH="$dir:$PATH"
  fi
done

if ! command -v gcloud >/dev/null 2>&1; then
  echo "ERROR: 'gcloud' no está en el PATH. Ejecuta: source ~/.zshrc"
  exit 1
fi

GCLOUD_PROJECT="$(gcloud config get-value project 2>/dev/null || true)"
GCLOUD_ACCOUNT="$(gcloud config get-value account 2>/dev/null || true)"

echo "=== Configuración activa de gcloud ==="
echo "Cuenta activa        : ${GCLOUD_ACCOUNT:-<no autenticada>}"
echo "Proyecto en gcloud   : ${GCLOUD_PROJECT:-<no definido>}"

if [ -n "${PROJECT_ID:-}" ] && [ "$GCLOUD_PROJECT" != "$PROJECT_ID" ]; then
  echo "AVISO: gcloud apunta a '$GCLOUD_PROJECT', distinto de PROJECT_ID='$PROJECT_ID'."
  echo "       Ejecuta: gcloud config set project \"$PROJECT_ID\""
fi

echo ""
echo "=== Detalle del proyecto en GCP ==="
gcloud projects describe "${PROJECT_ID:-$GCLOUD_PROJECT}" \
  --format="table(projectId,name,projectNumber,lifecycleState)"

echo ""
echo "=== Herramientas para Terraform ==="
if command -v terraform >/dev/null 2>&1; then
  echo "Terraform            : $(terraform version | head -n 1)"
else
  echo "Terraform            : <NO instalado> (instalar en ~/.local/bin o con Homebrew)"
fi

if [ -f "$HOME/.config/gcloud/application_default_credentials.json" ]; then
  echo "GCP ADC (Terraform)  : OK ($HOME/.config/gcloud/application_default_credentials.json)"
else
  echo "GCP ADC (Terraform)  : <FALTA> — ejecuta: gcloud auth application-default login"
fi
