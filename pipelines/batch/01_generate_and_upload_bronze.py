#!/usr/bin/env python3
"""
Capa Bronze — Ingesta de Fuentes Heterogéneas hacia Google Cloud Storage (GCS)
Proyecto: Lumina Bank (DataBank Metropolitan) — Grupo 5

Genera (o muestrea desde Kaggle si existe en data/raw/) y sube a GCS Bronze:
  1. gdrive_masters/dim_bancos.csv        (12 bancos metropolitanos unificados)
  2. gdrive_masters/dim_distritos.csv     (8 distritos de DataLandia + mapeo DMA Google Trends)
  3. gdrive_masters/dim_terminales.csv    (64 terminales/cajeros/canales)
  4. gdrive_events/calendario_eventos.csv (31 días: días de pago, cierre de mes, Cyber Monday, EDI)
  5. paysim_transactions/paysim_raw.csv   (25,000 transacciones con esquema oficial de PaySim)
  6. iot_atm_telemetry/atm_telemetry.jsonl (telemetría horaria de cajeros/servidores en JSONL)

No requiere librerías externas (100% biblioteca estándar de Python + gcloud CLI).
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import glob
import json
import os
import random
import shutil
import subprocess
import sys
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[2]
LOCAL_OUT_DIR = ROOT_DIR / "data" / "local" / "bronze"
RAW_KAGGLE_DIR = ROOT_DIR / "data" / "raw"

DEFAULT_PROJECT = os.getenv("PROJECT_ID", "grupo5-data-lakehouse-ucsur26")
DEFAULT_BUCKET = os.getenv("GCS_BUCKET_BRONZE", f"{DEFAULT_PROJECT}-bronze")

# Fecha base para mapear `step` de PaySim (horas 1..744 = 31 días)
BASE_DATE = dt.datetime(2026, 11, 1, 0, 0, 0, tzinfo=dt.timezone.utc)


def ensure_gcloud_in_path() -> str:
    """Ubica el binario gcloud incluso en shells no interactivos."""
    extra_dirs = [
        str(Path.home() / "google-cloud-sdk" / "bin"),
        str(Path.home() / ".local" / "bin"),
        "/opt/homebrew/bin",
    ]
    current_path = os.environ.get("PATH", "")
    for d in extra_dirs:
        if os.path.isdir(d) and d not in current_path:
            current_path = f"{d}:{current_path}"
    os.environ["PATH"] = current_path

    gcloud = shutil.which("gcloud")
    if not gcloud:
        raise RuntimeError(
            "No se encontró 'gcloud' en el PATH. Ejecuta `source ~/.zshrc` antes de correr el script."
        )
    return gcloud


def generate_masters(out_dir: Path) -> list[tuple[Path, str]]:
    """Genera los catálogos maestros de negocio (simula ingesta batch desde Google Drive)."""
    masters_dir = out_dir / "gdrive_masters"
    events_dir = out_dir / "gdrive_events"
    masters_dir.mkdir(parents=True, exist_ok=True)
    events_dir.mkdir(parents=True, exist_ok=True)

    # 1. Maestro de 12 Bancos Metropolitanos -> Lumina Bank
    bancos = [
        (1, "Banco Metropolitano Central", "Banca Universal", 1968, 0.00021),
        (2, "Banco del Norte DataLandia", "Consumo y Retail", 1979, 0.00024),
        (3, "Banco Pacífico Financiero", "PyME y Comercio", 1984, 0.00019),
        (4, "Banco Andes Digital", "Banca Jóvenes / Digital", 2012, 0.00014),
        (5, "Banco Comercio Urbano", "Comercios y POS", 1991, 0.00022),
        (6, "Banco Sol Naciente", "Microfinanzas", 1996, 0.00027),
        (7, "Banco Horizonte Capital", "Patrimonial y Corporativo", 1974, 0.00018),
        (8, "Banco Unión Regional", "Nóminas y Pensiones", 1981, 0.00025),
        (9, "Banco Crédito Express", "Tarjetas y Microcrédito", 2003, 0.00020),
        (10, "Banco Bahía Sur", "Retail y Remesas", 1989, 0.00023),
        (11, "Banco Futuro Móvil", "Neobanco Digital", 2018, 0.00012),
        (12, "Banco Confianza Senior", "Atención Presencial / Adulto Mayor", 1965, 0.00029),
    ]
    bancos_path = masters_dir / "dim_bancos.csv"
    with bancos_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["banco_id", "nombre_banco", "segmento_principal", "anio_fundacion", "costo_base_tx_usd"])
        w.writerows(bancos)

    # 2. Maestro de 8 Distritos Financieros de DataLandia (con dma_id real de Google Trends US)
    distritos = [
        (1, "Distrito Financiero Central", "New York NY", 501, 1650000, -12.0464, -77.0428),
        (2, "Distrito Tecnológico Norte", "San Francisco-Oakland-San Jose CA", 807, 1280000, -11.9850, -77.0610),
        (3, "Distrito Comercial Este", "Chicago IL", 602, 1420000, -12.0590, -76.9680),
        (4, "Distrito Industrial Sur", "Houston TX", 618, 1180000, -12.1550, -76.9920),
        (5, "Distrito Costero Oeste", "Los Angeles CA", 803, 1340000, -12.0780, -77.1250),
        (6, "Distrito Residencial Palma", "Miami-Ft. Lauderdale FL", 528, 980000, -12.1190, -77.0310),
        (7, "Distrito Universitario Valle", "Atlanta GA", 524, 790000, -12.0220, -77.0810),
        (8, "Distrito Logístico Puerto", "Dallas-Ft. Worth TX", 623, 860000, -12.0540, -77.1450),
    ]
    distritos_path = masters_dir / "dim_distritos.csv"
    with distritos_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow([
            "distrito_id",
            "nombre_distrito",
            "region_google_trends",
            "dma_id_trends",
            "poblacion_est",
            "lat_centro",
            "lon_centro",
        ])
        w.writerows(distritos)

    # 3. Maestro de 64 Terminales / Canales (8 por distrito)
    rng = random.Random(42)
    canales = [
        ("ATM", "NCR SelfServ 84", 120000.0),
        ("ATM", "Diebold DN 200", 100000.0),
        ("ATM", "NCR SelfServ 84", 150000.0),
        ("CORRESPONSAL", "POS Verifone V400", 25000.0),
        ("CORRESPONSAL", "POS Ingenico Move5000", 20000.0),
        ("AGENCIA", "Core Ventanilla Híbrida", 450000.0),
        ("APP_MOVIL", "Gateway Cloud Run v2", 0.0),
        ("WEB", "Gateway API REST", 0.0),
    ]
    terminales_path = masters_dir / "dim_terminales.csv"
    with terminales_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow([
            "terminal_id",
            "distrito_id",
            "canal",
            "modelo_hw",
            "capacidad_efectivo_usd",
            "latitud",
            "longitud",
        ])
        for d_id, _, _, _, _, lat_c, lon_c in distritos:
            for idx, (canal, hw, cap) in enumerate(canales, start=1):
                t_id = f"TERM-D{d_id:02d}-{idx:02d}"
                lat = round(lat_c + rng.uniform(-0.02, 0.02), 5)
                lon = round(lon_c + rng.uniform(-0.02, 0.02), 5)
                w.writerow([t_id, d_id, canal, hw, cap, lat, lon])

    # 4. Calendario de Eventos, Días de Pago y Señal Diaria de Mercado (EDI)
    eventos_path = events_dir / "calendario_eventos.csv"
    with eventos_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow([
            "fecha_id",
            "fecha",
            "es_dia_pago",
            "es_cierre_mes",
            "es_cyber_evento",
            "evento_feria_nombre",
            "factor_demanda_efectivo",
            "indice_volatilidad_edi",
        ])
        for day_offset in range(31):
            cur = BASE_DATE + dt.timedelta(days=day_offset)
            fecha_id = int(cur.strftime("%Y%m%d"))
            day_num = cur.day
            es_pago = 1 if day_num in (15, 28, 29, 30) else 0
            es_cierre = 1 if day_num in (30, 1) else 0
            es_cyber = 1 if (cur.month == 11 and day_num in (27, 28, 30)) else 0

            evento = "Operación Regular"
            factor = 1.00
            if es_cyber:
                evento = "Black Friday / Cyber Monday DataLandia"
                factor = 2.35
            elif es_pago:
                evento = "Día de Pago de Nóminas"
                factor = 1.65
            elif day_num in (7, 8, 21, 22):
                evento = "Feria Comercial Metropolitana"
                factor = 1.30

            edi_vol = round(14.5 + (5.2 if es_cyber else 0.0) + rng.uniform(-2.1, 3.4), 2)
            w.writerow([
                fecha_id,
                cur.strftime("%Y-%m-%d"),
                es_pago,
                es_cierre,
                es_cyber,
                evento,
                factor,
                edi_vol,
            ])

    return [
        (bancos_path, "gdrive_masters/dim_bancos.csv"),
        (distritos_path, "gdrive_masters/dim_distritos.csv"),
        (terminales_path, "gdrive_masters/dim_terminales.csv"),
        (eventos_path, "gdrive_events/calendario_eventos.csv"),
    ]


def generate_or_sample_paysim(out_dir: Path, sample_rows: int) -> tuple[Path, str]:
    """
    Si el usuario descargó el CSV oficial de PaySim en data/raw/, extrae una muestra estratificada.
    Si no existe todavía, genera una muestra sintética 100% fiel al esquema oficial de 11 columnas de PaySim.
    """
    tx_dir = out_dir / "paysim_transactions"
    tx_dir.mkdir(parents=True, exist_ok=True)
    out_csv = tx_dir / "paysim_raw.csv"

    kaggle_files = sorted(glob.glob(str(RAW_KAGGLE_DIR / "*PS_*.csv"))) + sorted(
        glob.glob(str(RAW_KAGGLE_DIR / "*paysim*.csv"))
    )

    if kaggle_files:
        src = Path(kaggle_files[0])
        print(f"[PaySim] Usando CSV oficial encontrado en {src} (muestra de {sample_rows:,} filas)...")
        rng = random.Random(42)
        frauds = []
        normals = []
        with src.open("r", encoding="utf-8") as fin:
            reader = csv.reader(fin)
            header = next(reader)
            for row in reader:
                if len(row) < 11:
                    continue
                if row[9] == "1":
                    if len(frauds) < max(500, sample_rows // 10):
                        frauds.append(row[:11])
                else:
                    if len(normals) < sample_rows:
                        normals.append(row[:11])
                    else:
                        idx = rng.randint(0, sample_rows * 2)
                        if idx < sample_rows:
                            normals[idx] = row[:11]
        selected = frauds + normals[: max(0, sample_rows - len(frauds))]
        rng.shuffle(selected)
        with out_csv.open("w", newline="", encoding="utf-8") as fout:
            w = csv.writer(fout)
            w.writerow(header[:11])
            w.writerows(selected)
        print(f"[PaySim] Muestra escrita: {len(selected):,} filas ({len(frauds):,} fraudes reales).")
        return (out_csv, "paysim_transactions/paysim_raw.csv")

    # Generación fiel al esquema oficial de PaySim (Kaggle) cuando no se ha descargado aún
    print(f"[PaySim] No se halló CSV en data/raw/. Generando {sample_rows:,} transacciones fieles al esquema PaySim...")
    rng = random.Random(2026)
    tx_types = ["PAYMENT", "TRANSFER", "CASH_OUT", "DEBIT", "CASH_IN"]
    tx_weights = [0.34, 0.09, 0.35, 0.02, 0.20]

    # Pool de 4,500 clientes y 1,800 comercios para generar patrones repetitivos realistas
    customers = [f"C{1000000000 + i}" for i in range(4500)]
    merchants = [f"M{2000000000 + i}" for i in range(1800)]

    header = [
        "step",
        "type",
        "amount",
        "nameOrig",
        "oldbalanceOrg",
        "newbalanceOrig",
        "nameDest",
        "oldbalanceDest",
        "newbalanceDest",
        "isFraud",
        "isFlaggedFraud",
    ]

    fraud_count = 0
    with out_csv.open("w", newline="", encoding="utf-8") as fout:
        w = csv.writer(fout)
        w.writerow(header)

        for _ in range(sample_rows):
            # Más densidad de transacciones en días de pago (horas 336..360) y Cyber Monday (horas 624..720)
            r_day = rng.random()
            if r_day < 0.22:
                step = rng.randint(624, 720)  # Black Friday / Cyber Monday / Fin de mes
            elif r_day < 0.38:
                step = rng.randint(336, 360)  # Quincena (día 15)
            else:
                step = rng.randint(1, 744)

            tx_type = rng.choices(tx_types, weights=tx_weights, k=1)[0]
            name_orig = rng.choice(customers)
            old_org = round(rng.uniform(50.0, 95000.0), 2)

            is_fraud = 0
            is_flagged = 0

            # Patrón realista de fraude PaySim (~1.8% en TRANSFER y CASH_OUT)
            if tx_type in ("TRANSFER", "CASH_OUT") and rng.random() < 0.018:
                is_fraud = 1
                fraud_count += 1
                amount = round(rng.uniform(4500.0, min(old_org, 280000.0) + 5000.0), 2)
                old_org = max(old_org, amount)
                new_org = 0.0  # Vaciado de cuenta típico de fraude en PaySim
                if tx_type == "TRANSFER" and amount > 200000.0:
                    is_flagged = 1
                name_dest = rng.choice(customers)
                old_dest = round(rng.uniform(0.0, 20000.0), 2)
                new_dest = round(old_dest + amount, 2)
            else:
                if tx_type == "PAYMENT":
                    amount = round(rng.uniform(8.0, 1200.0), 2)
                    name_dest = rng.choice(merchants)
                    new_org = round(max(0.0, old_org - amount), 2)
                    old_dest = 0.0
                    new_dest = 0.0
                elif tx_type == "CASH_IN":
                    amount = round(rng.uniform(50.0, 8500.0), 2)
                    name_dest = rng.choice(customers)
                    new_org = round(old_org + amount, 2)
                    old_dest = round(rng.uniform(100.0, 50000.0), 2)
                    new_dest = round(max(0.0, old_dest - amount), 2)
                else:
                    amount = round(rng.uniform(25.0, 14500.0), 2)
                    name_dest = rng.choice(customers)
                    new_org = round(max(0.0, old_org - amount), 2)
                    old_dest = round(rng.uniform(100.0, 65000.0), 2)
                    new_dest = round(old_dest + amount, 2)

            w.writerow([
                step,
                tx_type,
                amount,
                name_orig,
                old_org,
                new_org,
                name_dest,
                old_dest,
                new_dest,
                is_fraud,
                is_flagged,
            ])

    print(f"[PaySim] Archivo generado: {sample_rows:,} filas ({fraud_count:,} fraudes simulados).")
    return (out_csv, "paysim_transactions/paysim_raw.csv")


def generate_iot_telemetry(out_dir: Path) -> tuple[Path, str]:
    """Genera telemetría JSONL de salud de cajeros y nodos (Vertical IV)."""
    iot_dir = out_dir / "iot_atm_telemetry"
    iot_dir.mkdir(parents=True, exist_ok=True)
    out_jsonl = iot_dir / "atm_telemetry.jsonl"

    rng = random.Random(99)
    total = 0
    with out_jsonl.open("w", encoding="utf-8") as f:
        # 31 días x 4 muestras/día x 40 terminales físicas (ATMs, Corresponsales y Agencias)
        for day_offset in range(31):
            is_peak_day = (day_offset + 1) in (15, 27, 28, 29, 30)
            for hour in (9, 13, 18, 22):
                ts = BASE_DATE + dt.timedelta(days=day_offset, hours=hour)
                for d_id in range(1, 9):
                    for idx in range(1, 7):  # 6 terminales físicas por distrito
                        t_id = f"TERM-D{d_id:02d}-{idx:02d}"
                        base_cpu = 74.0 if is_peak_day else 38.0
                        cpu = round(min(99.5, max(12.0, base_cpu + rng.uniform(-14.0, 22.0))), 1)
                        lat_ms = round(max(18.0, (145.0 if is_peak_day else 52.0) + rng.uniform(-18.0, 95.0)), 1)
                        cash_pct = round(max(2.0, min(100.0, (28.0 if is_peak_day else 68.0) + rng.uniform(-24.0, 28.0))), 1)

                        alerta = 1 if (cpu > 88.0 or lat_ms > 180.0 or cash_pct < 12.0) else 0
                        estado = "DEGRADADO" if alerta else "SALUDABLE"
                        if cpu > 96.0:
                            estado = "CRITICO"

                        rec = {
                            "event_ts": ts.isoformat().replace("+00:00", "Z"),
                            "fecha_id": int(ts.strftime("%Y%m%d")),
                            "hora": hour,
                            "terminal_id": t_id,
                            "distrito_id": d_id,
                            "cpu_pct": cpu,
                            "latencia_ms": lat_ms,
                            "efectivo_disponible_pct": cash_pct,
                            "estado_nodo": estado,
                            "alerta_falla": alerta,
                        }
                        f.write(json.dumps(rec, ensure_ascii=False) + "\n")
                        total += 1

    print(f"[IoT] Telemetría generada: {total:,} eventos JSONL en {out_jsonl.name}.")
    return (out_jsonl, "iot_atm_telemetry/atm_telemetry.jsonl")


def upload_to_gcs(files: list[tuple[Path, str]], bucket: str) -> None:
    """Sube cada archivo generado al prefijo correspondiente en el bucket GCS Bronze."""
    gcloud = ensure_gcloud_in_path()
    print(f"\n=== Subiendo {len(files)} archivos a gs://{bucket} ===")
    for local_path, gcs_rel in files:
        dest = f"gs://{bucket}/{gcs_rel}"
        cmd = [gcloud, "storage", "cp", str(local_path), dest]
        print(f"  -> {local_path.name}  ==>  {dest}")
        subprocess.run(cmd, check=True)
    print("\n[OK] Capa Bronze poblada correctamente en Cloud Storage.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Genera y carga datos iniciales en GCS Bronze (Lumina Bank).")
    parser.add_argument("--bucket", default=DEFAULT_BUCKET, help=f"Bucket Bronze destino (default: {DEFAULT_BUCKET})")
    parser.add_argument("--rows", type=int, default=25000, help="Cantidad de filas de PaySim a generar/muestrear (default: 25000)")
    parser.add_argument("--local-only", action="store_true", help="Solo genera archivos locales en data/local/bronze sin subir a GCS")
    args = parser.parse_args()

    LOCAL_OUT_DIR.mkdir(parents=True, exist_ok=True)
    files_to_upload: list[tuple[Path, str]] = []
    files_to_upload.extend(generate_masters(LOCAL_OUT_DIR))
    files_to_upload.append(generate_or_sample_paysim(LOCAL_OUT_DIR, args.rows))
    files_to_upload.append(generate_iot_telemetry(LOCAL_OUT_DIR))

    if args.local_only:
        print(f"\n[OK] Archivos generados localmente en: {LOCAL_OUT_DIR}")
        return 0

    upload_to_gcs(files_to_upload, args.bucket)
    return 0


if __name__ == "__main__":
    sys.exit(main())
