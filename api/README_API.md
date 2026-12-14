# Capa de Exposición — API REST FastAPI en Cloud Run (Entrega 3)

Este directorio contiene la API REST **FastAPI** de **Lumina Bank (DataBank Metropolitan)**, diseñada para exponer en tiempo real los resultados del **Data Lakehouse (`lumina_gold`)** hacia el Front-End (apps móviles, cajeros y analistas) ejecutándose en **Google Cloud Run** con costo **\$0** dentro del Free Tier (*scale-to-zero*).

---

## 1. Endpoints Disponibles (4 Verticales de Negocio + Swagger `/docs`)

| Método | Ruta | Vertical | Descripción |
| :--- | :--- | :--- | :--- |
| `GET` | `/` | Sistema | Metadatos de la API e índice de endpoints. |
| `GET` | `/dashboard` | **Exposición BI** | **Dashboard Ejecutivo interactivo en vivo** (Chart.js + filtro por distrito + simulador antifraude conectado a BigQuery Gold). |
| `GET` | `/docs` | Sistema | **Swagger UI interactivo** para probar todos los endpoints en vivo durante la sustentación. |
| `GET` | `/health` | Sistema | Valida conectividad real con `lumina_gold` y devuelve el conteo de transacciones. |
| `GET` | `/v1/fraude/resumen` | **Vertical I** | Transacciones, fraudes confirmados, latencia y costo por `tipo_tx` (filtros opcionales: `distrito_id`, `banco_id`). |
| `GET` | `/v1/fraude/serie-diaria` | **Vertical I** | Evolución diaria de transacciones, fraudes y latencia destacando Quincena y Cyber Monday. |
| `POST` | `/v1/fraude/evaluar` | **Vertical I** | Evalúa riesgo antifraude en milisegundos (`APROBAR` / `REVISAR_OTP` / `BLOQUEAR_ALERTA_FRAUDE`) y devuelve la cuenta enmascarada con **SHA-256**. |
| `GET` | `/v1/liquidez/diaria` | **Vertical II** | Demanda diaria predicha de efectivo por distrito cruzando **PaySim + Google Trends (Zero-Copy) + EDI**. |
| `GET` | `/v1/operaciones/benchmark-sec` | **Vertical III** | Comparativa operativa de Lumina Bank vs. banca tradicional (**SEC Public Dataset Zero-Copy**). |
| `GET` | `/v1/infraestructura/congestion` | **Vertical IV** | Ranking de cajeros y terminales con alta congestión para mantenimiento predictivo y expansión de nodos. |

---

## 2. Seguridad y Mínimo Privilegio

- El contenedor corre con usuario no-root (`appuser`) sobre `python:3.12-slim`.
- En Cloud Run se ejecuta con la Service Account dedicada **`lumina-sa-api@grupo5-data-lakehouse-ucsur26.iam.gserviceaccount.com`**, que tiene **únicamente** permisos de lectura (`roles/bigquery.dataViewer`) sobre `lumina_gold` y `roles/bigquery.jobUser` (sin acceso de escritura ni a datos crudos de Bronze).

---

## 3. Guía Paso a Paso de Despliegue en Cloud Run (Sin Necesitar Docker Local)

Ejecuta estos comandos en orden desde la **raíz del repositorio** (`lumina-bank-data-lakehouse-grupo5`):

### Paso 1: Habilitar Cloud Build API (para construir la imagen Docker directo en GCP)
```bash
gcloud services enable cloudbuild.googleapis.com \
  --project=grupo5-data-lakehouse-ucsur26
```
> *También quedó declarada en `terraform/apis.tf` para mantener la infraestructura 100% sincronizada.*

### Paso 2: Construir y subir la imagen Docker (`v2`, con API + Dashboard) a Artifact Registry (`lumina-docker`)
```bash
gcloud builds submit ./api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 \
  --tag=us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api:v2
```
> Toma ~1 a 2 minutos. Al terminar, verás la imagen `lumina-api:v2` dentro de **Artifact Registry → `lumina-docker`**.
>
> **Nota:** Si acabas de habilitar `cloudbuild.googleapis.com` por primera vez y el primer intento responde `PERMISSION_DENIED`, espera ~30–60 segundos a que GCP propague los permisos del agente de Cloud Build y vuelve a ejecutar el mismo comando.

### Paso 3: Desplegar el servicio en Google Cloud Run (Serverless, scale-to-zero)
```bash
gcloud run deploy lumina-api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 \
  --image=us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api:v2 \
  --service-account=lumina-sa-api@grupo5-data-lakehouse-ucsur26.iam.gserviceaccount.com \
  --set-env-vars="PROJECT_ID=grupo5-data-lakehouse-ucsur26,BQ_DATASET_GOLD=lumina_gold,BQ_LOCATION=US" \
  --min-instances=0 \
  --max-instances=10 \
  --memory=512Mi \
  --allow-unauthenticated
```
> Al terminar, Cloud Run imprimirá la **Service URL** pública HTTPS (en este proyecto: `https://lumina-api-5mkftqnxqq-uc.a.run.app`). Abre **`/dashboard`** para el Dashboard Ejecutivo en vivo y **`/docs`** para Swagger UI.

---

## 4. Comandos para Probar la API en Vivo (Todas las Verticales)

Guarda la URL real de tu servicio en una variable y prueba todos los endpoints:

```bash
# Obtener automáticamente la URL desplegada en Cloud Run
export API_URL=$(gcloud run services describe lumina-api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 \
  --format="value(status.url)")

echo "Swagger UI interactivo: ${API_URL}/docs"

# 1. Healthcheck conectado a BigQuery Gold
curl -s "${API_URL}/health" | python3 -m json.tool

# 2. Vertical I — Resumen de fraude y latencia
curl -s "${API_URL}/v1/fraude/resumen" | python3 -m json.tool

# 3. Vertical I — Evaluación antifraude en tiempo real (POST — caso sospechoso de vaciado de cuenta)
curl -s -X POST "${API_URL}/v1/fraude/evaluar" \
  -H "Content-Type: application/json" \
  -d '{
    "tipo_tx": "CASH_OUT",
    "monto_usd": 18500.0,
    "cuenta_origen": "C1000001234",
    "old_balance_orig": 18500.0,
    "new_balance_orig": 0.0,
    "distrito_id": 1,
    "banco_id": 4
  }' | python3 -m json.tool

# 4. Vertical II — Top 5 días/distritos de liquidez diaria (PaySim + Google Trends + EDI)
curl -s "${API_URL}/v1/liquidez/diaria?limit=5" | python3 -m json.tool

# 5. Vertical III — Benchmark operativo de Lumina Bank vs. SEC Public Dataset
curl -s "${API_URL}/v1/operaciones/benchmark-sec" | python3 -m json.tool

# 6. Vertical IV — Top 5 terminales con mayor congestión para expansión
curl -s "${API_URL}/v1/infraestructura/congestion?limit=5" | python3 -m json.tool
```

> **Tip para tu sustentación:** abre `${API_URL}/dashboard` para mostrar los gráficos conectados en vivo a BigQuery Gold y `${API_URL}/docs` para probar el motor antifraude en Swagger UI.

---

## 5. Subir la Capa de Exposición a GitHub

```bash
git status
git add api/ terraform/apis.tf
git commit -m "feat(api): FastAPI y Dashboard Ejecutivo en Cloud Run"
git push origin main
```

---

## 6. Apagar y Eliminar el Servicio de Cloud Run (Teardown)

Cloud Run está configurado con `--min-instances=0` (escala a cero y cuesta **\$0** cuando nadie consulta la URL). Si al terminar el curso deseas eliminar completamente el servicio y la imagen Docker (paso previo obligatorio antes de `terraform destroy`):

```bash
# 1. Eliminar el servicio Cloud Run
gcloud run services delete lumina-api \
  --project=grupo5-data-lakehouse-ucsur26 \
  --region=us-central1 --quiet

# 2. Eliminar la imagen Docker en Artifact Registry
gcloud artifacts docker images delete \
  us-central1-docker.pkg.dev/grupo5-data-lakehouse-ucsur26/lumina-docker/lumina-api \
  --delete-tags --quiet
```

Luego continúa con `terraform -chdir=terraform destroy` como se indica en [`../README.md`](../README.md#caso-c--cómo-apagar-y-eliminar-todos-los-servicios-orden-inverso--costo-0-garantizado).
