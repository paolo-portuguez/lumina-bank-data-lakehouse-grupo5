#!/usr/bin/env python3
"""
Simulador Streaming en Tiempo Real — Cloud Pub/Sub (Verticales I y IV)
Proyecto: Lumina Bank (DataBank Metropolitan) — Grupo 5

Publica eventos JSON en tiempo real hacia:
  - lumina-transactions-stream  (transacciones PaySim + score antifraude)
  - lumina-atm-telemetry-stream (salud de cajeros/terminales IoT)

No requiere librerías externas (Python estándar + gcloud CLI).
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import random
import shutil
import subprocess
import sys
import uuid
from pathlib import Path

DEFAULT_PROJECT = os.getenv("PROJECT_ID", "grupo5-data-lakehouse-ucsur26")
TOPIC_TX = os.getenv("PUBSUB_TOPIC_TRANSACTIONS", "lumina-transactions-stream")
TOPIC_IOT = os.getenv("PUBSUB_TOPIC_TELEMETRY", "lumina-atm-telemetry-stream")


def ensure_gcloud() -> str:
    extra_dirs = [
        str(Path.home() / "google-cloud-sdk" / "bin"),
        str(Path.home() / ".local" / "bin"),
        "/opt/homebrew/bin",
    ]
    path = os.environ.get("PATH", "")
    for d in extra_dirs:
        if os.path.isdir(d) and d not in path:
            path = f"{d}:{path}"
    os.environ["PATH"] = path
    gcloud = shutil.which("gcloud")
    if not gcloud:
        raise RuntimeError("No se encontró 'gcloud' en PATH. Ejecuta `source ~/.zshrc`.")
    return gcloud


def sha256_pii(raw_id: str) -> str:
    return hashlib.sha256(f"LUMINA_PII_SALT_2026:{raw_id}".encode("utf-8")).hexdigest()[:20]


def build_tx_event(rng: random.Random, peak: bool) -> dict:
    tx_type = rng.choices(
        ["PAYMENT", "TRANSFER", "CASH_OUT", "CASH_IN"],
        weights=[0.25, 0.25, 0.40, 0.10] if peak else [0.40, 0.15, 0.25, 0.20],
        k=1,
    )[0]
    customer = f"C{rng.randint(1000000000, 1000004500)}"
    dest = f"M{rng.randint(2000000000, 2000001800)}" if tx_type == "PAYMENT" else f"C{rng.randint(1000000000, 1000004500)}"
    old_bal = round(rng.uniform(500.0, 65000.0), 2)

    is_fraud_sim = tx_type in ("TRANSFER", "CASH_OUT") and rng.random() < (0.35 if peak else 0.15)
    if is_fraud_sim:
        amount = round(rng.uniform(8000.0, old_bal), 2)
        new_bal = 0.0
    else:
        amount = round(rng.uniform(15.0, min(2500.0, old_bal)), 2)
        new_bal = round(max(0.0, old_bal - amount), 2)

    score = min(
        1.0,
        round(
            (0.25 if tx_type in ("TRANSFER", "CASH_OUT") else 0.05)
            + (0.35 if amount >= 10000 else (0.15 if amount >= 3000 else 0.0))
            + (0.40 if old_bal > 0 and new_bal == 0 else 0.0),
            3,
        ),
    )

    distrito_id = rng.randint(1, 8)
    banco_id = rng.randint(1, 12)
    return {
        "tx_id": str(uuid.uuid4()),
        "event_ts": dt.datetime.now(dt.timezone.utc).isoformat().replace("+00:00", "Z"),
        "escenario": "PICO_CYBER_PAGO" if peak else "NORMAL",
        "tipo_tx": tx_type,
        "monto_usd": amount,
        "name_orig_hash": sha256_pii(customer),
        "name_dest_hash": sha256_pii(dest),
        "old_balance_orig": old_bal,
        "new_balance_orig": new_bal,
        "distrito_id": distrito_id,
        "banco_id": banco_id,
        "score_riesgo": score,
        "accion_tiempo_real": "BLOQUEAR_ALERTA_FRAUDE" if score >= 0.70 else "APROBAR",
    }


def build_iot_event(rng: random.Random, peak: bool) -> dict:
    distrito_id = rng.randint(1, 8)
    term_num = rng.randint(1, 6)
    cpu = round(rng.uniform(75.0, 99.0) if peak else rng.uniform(22.0, 64.0), 1)
    lat = round(rng.uniform(130.0, 290.0) if peak else rng.uniform(25.0, 85.0), 1)
    cash = round(rng.uniform(4.0, 35.0) if peak else rng.uniform(45.0, 95.0), 1)
    alerta = 1 if (cpu > 88.0 or lat > 180.0 or cash < 12.0) else 0
    return {
        "event_ts": dt.datetime.now(dt.timezone.utc).isoformat().replace("+00:00", "Z"),
        "escenario": "PICO_CYBER_PAGO" if peak else "NORMAL",
        "terminal_id": f"TERM-D{distrito_id:02d}-{term_num:02d}",
        "distrito_id": distrito_id,
        "cpu_pct": cpu,
        "latencia_ms": lat,
        "efectivo_disponible_pct": cash,
        "estado_nodo": "CRITICO" if cpu > 95 else ("DEGRADADO" if alerta else "SALUDABLE"),
        "alerta_falla": alerta,
    }


def publish_message(gcloud: str, project: str, topic: str, payload: dict, attrs: str) -> None:
    cmd = [
        gcloud,
        "pubsub",
        "topics",
        "publish",
        topic,
        f"--project={project}",
        f"--message={json.dumps(payload, ensure_ascii=False)}",
        f"--attribute={attrs}",
        "--quiet",
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


def main() -> int:
    parser = argparse.ArgumentParser(description="Simulador de eventos Streaming hacia Cloud Pub/Sub (Lumina Bank).")
    parser.add_argument("--project", default=DEFAULT_PROJECT, help=f"GCP Project ID (default: {DEFAULT_PROJECT})")
    parser.add_argument("--count", type=int, default=6, help="Número de eventos a publicar por tópico (default: 6)")
    parser.add_argument("--mode", choices=["normal", "peak"], default="peak", help="Escenario de tráfico (normal o peak)")
    args = parser.parse_args()

    gcloud = ensure_gcloud()
    rng = random.Random()
    peak = args.mode == "peak"

    print(f"=== Publicando {args.count} eventos/tópico en modo '{args.mode.upper()}' hacia Cloud Pub/Sub ===")
    for i in range(1, args.count + 1):
        tx = build_tx_event(rng, peak)
        publish_message(
            gcloud,
            args.project,
            TOPIC_TX,
            tx,
            f"tipo_tx={tx['tipo_tx']},accion={tx['accion_tiempo_real']},distrito={tx['distrito_id']}",
        )
        print(
            f"  [TX  {i}/{args.count}] {tx['tipo_tx']:8s} | ${tx['monto_usd']:9.2f} | "
            f"Distrito {tx['distrito_id']} | Score {tx['score_riesgo']:.2f} -> {tx['accion_tiempo_real']}"
        )

        iot = build_iot_event(rng, peak)
        publish_message(
            gcloud,
            args.project,
            TOPIC_IOT,
            iot,
            f"terminal={iot['terminal_id']},estado={iot['estado_nodo']},distrito={iot['distrito_id']}",
        )
        print(
            f"  [IoT {i}/{args.count}] {iot['terminal_id']} | CPU {iot['cpu_pct']:5.1f}% | "
            f"Lat {iot['latencia_ms']:5.1f}ms | Cash {iot['efectivo_disponible_pct']:4.1f}% -> {iot['estado_nodo']}"
        )

    print("\n[OK] Eventos publicados en Cloud Pub/Sub. Para leerlos desde las suscripciones ejecuta:")
    print(f"  gcloud pubsub subscriptions pull lumina-transactions-dataflow-sub --project={args.project} --limit=5 --auto-ack")
    print(f"  gcloud pubsub subscriptions pull lumina-atm-telemetry-dataflow-sub --project={args.project} --limit=5 --auto-ack")
    return 0


if __name__ == "__main__":
    sys.exit(main())
