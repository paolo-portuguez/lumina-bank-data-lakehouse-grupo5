"""
Lumina Bank — API REST de Exposición del Data Lakehouse (Entrega 3)
Desplegada en Google Cloud Run con Service Account de mínimo privilegio (`lumina-sa-api`).

Conecta en tiempo real a las tablas del Modelo Estrella en BigQuery (`lumina_gold`)
para atender las 4 Verticales de Negocio de DataBank Metropolitan -> Lumina Bank.
"""

from __future__ import annotations

import hashlib
import os
import time
from pathlib import Path
from typing import Any, Literal, Optional

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
from google.cloud import bigquery
from pydantic import BaseModel, Field

BASE_DIR = Path(__file__).resolve().parent

PROJECT_ID = os.getenv("PROJECT_ID", "grupo5-data-lakehouse-ucsur26")
BQ_DATASET_GOLD = os.getenv("BQ_DATASET_GOLD", "lumina_gold")
BQ_LOCATION = os.getenv("BQ_LOCATION", "US")

app = FastAPI(
    title="Lumina Bank — Data Lakehouse API",
    description=(
        "Capa de Exposición (Entrega 3) del Back-End Inteligente de Datos de **Lumina Bank "
        "(DataBank Metropolitan)**. Consulta en vivo el Modelo Estrella en BigQuery (`lumina_gold`) "
        "y evalúa riesgo antifraude en tiempo real para las 4 Verticales del negocio."
    ),
    version="1.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)

_bq_client: Optional[bigquery.Client] = None


def get_bq_client() -> bigquery.Client:
    """Inicializa de forma perezosa el cliente BigQuery usando ADC / Service Account de Cloud Run."""
    global _bq_client
    if _bq_client is None:
        _bq_client = bigquery.Client(project=PROJECT_ID, location=BQ_LOCATION)
    return _bq_client


def run_query(sql: str, params: Optional[list[bigquery.ScalarQueryParameter]] = None) -> list[dict[str, Any]]:
    """Ejecuta una consulta parametrizada segura en BigQuery y devuelve filas serializables a JSON."""
    try:
        client = get_bq_client()
        job_config = bigquery.QueryJobConfig(query_parameters=params or [])
        rows = client.query(sql, job_config=job_config, location=BQ_LOCATION).result()
        result: list[dict[str, Any]] = []
        for row in rows:
            item: dict[str, Any] = {}
            for k, v in dict(row).items():
                if hasattr(v, "isoformat"):
                    item[k] = v.isoformat()
                else:
                    item[k] = v
            result.append(item)
        return result
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Error consultando BigQuery Gold: {exc}") from exc


# ------------------------------------------------------------------------------
# Modelos Pydantic (Vertical I — Scoring en Tiempo Real)
# ------------------------------------------------------------------------------

class TransaccionEvaluarRequest(BaseModel):
    tipo_tx: Literal["PAYMENT", "TRANSFER", "CASH_OUT", "CASH_IN", "DEBIT"] = Field(
        ..., description="Tipo de operación bancaria (esquema PaySim)"
    )
    monto_usd: float = Field(..., gt=0, description="Monto de la transacción en USD")
    cuenta_origen: str = Field(..., min_length=3, examples=["C1000001234"], description="Cuenta origen (se enmascara con SHA-256)")
    old_balance_orig: float = Field(..., ge=0, description="Saldo previo de la cuenta origen")
    new_balance_orig: float = Field(..., ge=0, description="Saldo posterior de la cuenta origen")
    distrito_id: int = Field(..., ge=1, le=8, description="Distrito financiero de DataLandia (1..8)")
    banco_id: int = Field(..., ge=1, le=12, description="Banco origen de la red Lumina (1..12)")


class TransaccionEvaluarResponse(BaseModel):
    decision: Literal["APROBAR", "REVISAR_OTP", "BLOQUEAR_ALERTA_FRAUDE"]
    score_riesgo: float
    cuenta_origen_hash_sha256: str
    motivos: list[str]
    latencia_evaluacion_ms: float
    capa_respuesta: str


# ------------------------------------------------------------------------------
# Endpoints Base y Healthcheck
# ------------------------------------------------------------------------------

@app.get("/", tags=["Sistema"])
def root() -> dict[str, Any]:
    return {
        "servicio": "Lumina Bank — Data Lakehouse API",
        "proyecto_gcp": PROJECT_ID,
        "dataset_gold": BQ_DATASET_GOLD,
        "dashboard_bi_en_vivo": "/dashboard",
        "documentacion_swagger": "/docs",
        "verticales": {
            "V1_fraude_resumen": "/v1/fraude/resumen",
            "V1_fraude_serie_diaria": "/v1/fraude/serie-diaria",
            "V1_fraude_evaluar_tiempo_real": "/v1/fraude/evaluar (POST)",
            "V2_liquidez_diaria": "/v1/liquidez/diaria",
            "V3_benchmark_sec": "/v1/operaciones/benchmark-sec",
            "V4_salud_infraestructura": "/v1/infraestructura/congestion",
        },
    }


@app.get("/dashboard", response_class=HTMLResponse, tags=["Exposición BI"])
def executive_dashboard() -> HTMLResponse:
    """Sirve el Dashboard Ejecutivo interactivo conectado en tiempo real a BigQuery Gold."""
    html_path = BASE_DIR / "dashboard.html"
    if not html_path.exists():
        raise HTTPException(status_code=404, detail="Archivo dashboard.html no encontrado.")
    return HTMLResponse(content=html_path.read_text(encoding="utf-8"))


@app.get("/health", tags=["Sistema"])
def healthcheck() -> dict[str, Any]:
    t0 = time.perf_counter()
    sql = f"""
        SELECT
            COUNT(*) AS total_transacciones,
            SUM(es_fraude_confirmado) AS total_fraudes
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_transacciones_fraude`
    """
    rows = run_query(sql)
    latency_ms = round((time.perf_counter() - t0) * 1000, 1)
    return {
        "status": "OK",
        "gcp_project": PROJECT_ID,
        "bigquery_dataset": BQ_DATASET_GOLD,
        "bigquery_latency_ms": latency_ms,
        "lakehouse_stats": rows[0] if rows else {},
    }


# ------------------------------------------------------------------------------
# Vertical I — Decisiones en Tiempo Real y Fraude
# ------------------------------------------------------------------------------

@app.get("/v1/fraude/resumen", tags=["Vertical I • Tiempo Real & Fraude"])
def resumen_fraude(
    distrito_id: Optional[int] = Query(default=None, ge=1, le=8, description="Filtrar por distrito (1..8)"),
    banco_id: Optional[int] = Query(default=None, ge=1, le=12, description="Filtrar por banco (1..12)"),
) -> dict[str, Any]:
    """Devuelve KPIs de transacciones, fraudes detectados, latencia y ahorro operativo desde `fact_transacciones_fraude`."""
    where_clauses = ["1 = 1"]
    params: list[bigquery.ScalarQueryParameter] = []

    if distrito_id is not None:
        where_clauses.append("distrito_id = @distrito_id")
        params.append(bigquery.ScalarQueryParameter("distrito_id", "INT64", distrito_id))
    if banco_id is not None:
        where_clauses.append("banco_id = @banco_id")
        params.append(bigquery.ScalarQueryParameter("banco_id", "INT64", banco_id))

    where_sql = " AND ".join(where_clauses)
    sql = f"""
        SELECT
            tipo_tx,
            COUNT(*) AS total_tx,
            SUM(es_fraude_confirmado) AS fraudes_confirmados,
            ROUND(SAFE_DIVIDE(SUM(es_fraude_confirmado), COUNT(*)) * 100, 3) AS tasa_fraude_pct,
            ROUND(SUM(monto), 2) AS volumen_usd,
            ROUND(AVG(latencia_aprob_ms), 1) AS latencia_promedio_ms,
            ROUND(AVG(score_riesgo_regla), 3) AS score_riesgo_promedio,
            ROUND(AVG(costo_op_lumina_usd), 6) AS costo_tx_lumina_usd
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_transacciones_fraude`
        WHERE {where_sql}
        GROUP BY tipo_tx
        ORDER BY total_tx DESC
    """
    data = run_query(sql, params)
    return {
        "filtros": {"distrito_id": distrito_id, "banco_id": banco_id},
        "total_tipos": len(data),
        "resultados": data,
    }


@app.get("/v1/fraude/serie-diaria", tags=["Vertical I • Tiempo Real & Fraude"])
def serie_diaria_fraude(
    distrito_id: Optional[int] = Query(default=None, ge=1, le=8, description="Filtrar por distrito (1..8)"),
) -> dict[str, Any]:
    """Devuelve la evolución diaria de transacciones, fraudes y latencia (destacando días de pago y Cyber Monday)."""
    where_sql = "f.distrito_id = @distrito_id" if distrito_id is not None else "1 = 1"
    params: list[bigquery.ScalarQueryParameter] = []
    if distrito_id is not None:
        params.append(bigquery.ScalarQueryParameter("distrito_id", "INT64", distrito_id))

    sql = f"""
        SELECT
            f.fecha,
            t.evento_feria_nombre,
            t.es_dia_pago,
            t.es_cyber_evento,
            COUNT(*) AS total_tx,
            SUM(f.es_fraude_confirmado) AS fraudes,
            ROUND(SUM(f.monto), 2) AS volumen_usd,
            ROUND(AVG(f.latencia_aprob_ms), 1) AS latencia_ms
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_transacciones_fraude` f
        JOIN `{PROJECT_ID}.{BQ_DATASET_GOLD}.dim_tiempo` t
          ON f.fecha_id = t.fecha_id
        WHERE {where_sql}
        GROUP BY 1, 2, 3, 4
        ORDER BY f.fecha ASC
    """
    return {"distrito_id": distrito_id, "resultados": run_query(sql, params)}


@app.post("/v1/fraude/evaluar", response_model=TransaccionEvaluarResponse, tags=["Vertical I • Tiempo Real & Fraude"])
def evaluar_transaccion_tiempo_real(tx: TransaccionEvaluarRequest) -> TransaccionEvaluarResponse:
    """
    Evalúa en milisegundos una transacción entrante aplicando el motor antifraude unificado
    de los 12 bancos y seudonimización PII SHA-256 (sin exponer la cuenta original).
    """
    t0 = time.perf_counter()
    score = 0.0
    motivos: list[str] = []

    if tx.tipo_tx in ("TRANSFER", "CASH_OUT"):
        score += 0.25
        motivos.append(f"Operación de alto riesgo ({tx.tipo_tx})")
    else:
        score += 0.05

    if tx.monto_usd >= 10000:
        score += 0.35
        motivos.append("Monto supera umbral crítico de $10,000 USD")
    elif tx.monto_usd >= 3000:
        score += 0.15
        motivos.append("Monto elevado (> $3,000 USD)")

    if tx.old_balance_orig > 0 and tx.new_balance_orig == 0:
        score += 0.40
        motivos.append("Patrón de vaciado total de cuenta origen (saldo final = 0)")

    score = round(min(1.0, score), 3)
    if score >= 0.70:
        decision: Literal["APROBAR", "REVISAR_OTP", "BLOQUEAR_ALERTA_FRAUDE"] = "BLOQUEAR_ALERTA_FRAUDE"
    elif score >= 0.40:
        decision = "REVISAR_OTP"
    else:
        decision = "APROBAR"
        if not motivos:
            motivos.append("Comportamiento dentro de parámetros normales")

    pii_hash = hashlib.sha256(f"LUMINA_PII_SALT_2026:{tx.cuenta_origen}".encode("utf-8")).hexdigest()
    latency_ms = round((time.perf_counter() - t0) * 1000, 3)

    return TransaccionEvaluarResponse(
        decision=decision,
        score_riesgo=score,
        cuenta_origen_hash_sha256=pii_hash,
        motivos=motivos,
        latencia_evaluacion_ms=latency_ms,
        capa_respuesta="FastAPI Cloud Run (Motor de Reglas en Memoria <10ms)",
    )


# ------------------------------------------------------------------------------
# Vertical II — Planes Diarios de Liquidez (PaySim + Google Trends + EDI)
# ------------------------------------------------------------------------------

@app.get("/v1/liquidez/diaria", tags=["Vertical II • Planes Diarios de Liquidez"])
def liquidez_diaria(
    distrito_id: Optional[int] = Query(default=None, ge=1, le=8, description="Filtrar por distrito (1..8)"),
    limit: int = Query(default=15, ge=1, le=100, description="Máximo de registros a devolver"),
) -> dict[str, Any]:
    """Devuelve la predicción diaria de efectivo por distrito cruzando PaySim, Google Trends y EDI."""
    where_sql = "distrito_id = @distrito_id" if distrito_id is not None else "1 = 1"
    params = [bigquery.ScalarQueryParameter("limit", "INT64", limit)]
    if distrito_id is not None:
        params.append(bigquery.ScalarQueryParameter("distrito_id", "INT64", distrito_id))

    sql = f"""
        SELECT
            fecha,
            distrito_id,
            nombre_distrito,
            region_google_trends,
            evento_feria_nombre,
            total_tx,
            salidas_efectivo_usd,
            entradas_efectivo_usd,
            flujo_neto_efectivo_usd,
            indice_trends_financiero,
            indice_volatilidad_edi,
            demanda_efectivo_predicha_usd
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_liquidez_diaria`
        WHERE {where_sql}
        ORDER BY demanda_efectivo_predicha_usd DESC
        LIMIT @limit
    """
    data = run_query(sql, params)
    return {
        "fuentes_cruzadas": ["PaySim Silver Iceberg", "Google Trends (Zero-Copy US)", "EDI + Calendario Drive"],
        "total_registros": len(data),
        "resultados": data,
    }


# ------------------------------------------------------------------------------
# Vertical III — Informes Operativos y Benchmark Financiero vs. SEC
# ------------------------------------------------------------------------------

@app.get("/v1/operaciones/benchmark-sec", tags=["Vertical III • Informes Operativos & SEC"])
def benchmark_sec() -> dict[str, Any]:
    """Compara el desempeño operativo de Lumina Bank frente al sector bancario estadounidense (SEC Public Dataset)."""
    resumen_sql = f"SELECT * FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_benchmark_sec`"
    sector_sql = f"""
        SELECT
            trimestre_sec_id,
            sic_code,
            subsector_bancario,
            entidades_reportantes,
            avg_ingresos_musd,
            avg_utilidad_neta_musd,
            roa_promedio_pct
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.dim_sector_benchmark`
        ORDER BY trimestre_sec_id DESC, entidades_reportantes DESC
    """
    return {
        "fuente_externa": "bigquery-public-data.sec_quarterly_financials.quick_summary (Zero-Copy US)",
        "resumen_lumina_vs_sec": run_query(resumen_sql),
        "detalle_sector_sec": run_query(sector_sql),
    }


# ------------------------------------------------------------------------------
# Vertical IV — Salud de Infraestructura y Planificación de Nodos / Oficinas
# ------------------------------------------------------------------------------

@app.get("/v1/infraestructura/congestion", tags=["Vertical IV • Infraestructura & IoT"])
def congestion_infraestructura(
    distrito_id: Optional[int] = Query(default=None, ge=1, le=8, description="Filtrar por distrito (1..8)"),
    limit: int = Query(default=12, ge=1, le=64, description="Top terminales con mayor congestión"),
) -> dict[str, Any]:
    """Identifica cajeros y terminales con alta congestión para mantenimiento predictivo y nuevas oficinas."""
    where_sql = "distrito_id = @distrito_id" if distrito_id is not None else "1 = 1"
    params = [bigquery.ScalarQueryParameter("limit", "INT64", limit)]
    if distrito_id is not None:
        params.append(bigquery.ScalarQueryParameter("distrito_id", "INT64", distrito_id))

    sql = f"""
        SELECT
            distrito_id,
            nombre_distrito,
            terminal_id,
            canal,
            modelo_hw,
            COUNTIF(estado_planificacion = 'ALTA_CONGESTION_PRIORIDAD_EXPANSION') AS dias_criticos,
            ROUND(AVG(cpu_promedio_pct), 1) AS cpu_promedio_pct,
            ROUND(MAX(latencia_pico_ms), 1) AS latencia_pico_ms,
            ROUND(MIN(efectivo_minimo_pct), 1) AS efectivo_minimo_pct,
            ROUND(AVG(uptime_saludable_pct), 1) AS uptime_promedio_pct,
            SUM(tx_dia) AS total_tx_mes
        FROM `{PROJECT_ID}.{BQ_DATASET_GOLD}.fact_salud_infraestructura`
        WHERE {where_sql}
        GROUP BY 1, 2, 3, 4, 5
        ORDER BY dias_criticos DESC, cpu_promedio_pct DESC
        LIMIT @limit
    """
    data = run_query(sql, params)
    return {
        "total_terminales_reportadas": len(data),
        "prioridad_expansion": data,
    }
