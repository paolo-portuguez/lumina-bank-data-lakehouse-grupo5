# Lumina Bank — Arquitectura Data Lakehouse (DataBank Metropolitan)

> **Arquitectura Enterprise Big Data & Data Lakehouse**  
> Plataforma de **Back-End Inteligente de Datos** basada en un **Data Lakehouse (Patrón Medallion: Bronze → Silver → Gold)** con **Apache Iceberg**, **Terraform** y servicios serverless de **Google Cloud Platform (GCP)** para unificar 12 bancos metropolitanos y atender a más de 9 millones de clientes en 8 distritos financieros.

---

## Presentación Final del Proyecto (HTML5 + PDF)

La arquitectura animada, la sustentación técnica/económica y los **10 puntos obligatorios** del proyecto final están consolidados en doble formato dentro de `/docs`:

- **Presentación interactiva HTML5:** [`docs/index.html`](./docs/index.html) *(compatible con GitHub Pages o abriéndola en tu navegador)*
- **Presentación Final en PDF:** [`docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf`](./docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf) *(documento final completo con captura real del Dashboard en vivo)*
- **Exposición en Vivo (Cloud Run):**
  - **Dashboard Ejecutivo BI:** https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard
  - **API REST Swagger:** https://lumina-api-5mkftqnxqq-uc.a.run.app/docs
- **Incluye:**
  - Diagrama animado End-to-End con **iconos oficiales** de cada servicio y flujo de eventos en vivo (*Streaming* vs. *Batch*).
  - **Glosario interactivo** de servicios con explicación clara, rol en Lumina Bank y analogía práctica para cada tecnología.
  - Simulador de carga interactivo: **Día Normal** vs. **Pico Día de Pago / Cyber Monday**.
  - Inspector interactivo por servicio (haz clic en cualquier icono para ver su rol, formato, SLA y justificación).
  - Esquema visual de **Integración Multifuente** (PaySim + Google Trends + EDI + SEC + Google Drive + IoT) y **Modelo Estrella**.
  - Sustentación de **Stack Tecnológico**, **Escalabilidad**, **Optimización Económica** y **DRP/HA + Gobierno de Datos**.

---

## Arquitectura de Alto Nivel (Lakehouse Medallion + Hot Layer)

| Capa | Tecnología (GCP + Open Source) | Rol Principal |
| :--- | :--- | :--- |
| **IaC** | **Terraform** | Aprovisionamiento reproducible de buckets, BigQuery, BigLake/Iceberg, Pub/Sub, IAM, Workflows y Cloud Run. |
| **Fuentes** | PaySim, Logs IoT, Google Drive, SEC, Google Trends, EDI | Datos transaccionales, telemetría, maestros/eventos de negocio y contexto de mercado/sector. |
| **Ingesta** | **Cloud Pub/Sub** + **Cloud Run Jobs** + **Analytics Hub** | Streaming de baja latencia, extracción batch desde Google Drive y acceso *zero-copy* a datasets públicos. |
| **Procesamiento** | **Dataflow (Apache Beam)** + **Dataproc Serverless (PySpark)** + **BigQuery SQL** | Detección de fraude en tiempo real y pipelines Medallion batch hacia tablas Iceberg y Modelo Estrella. |
| **Almacenamiento** | **GCS (Bronze)** → **Apache Iceberg / BigLake (Silver)** → **BigQuery (Gold)** + **Memorystore Redis (Hot)** | Data Lake inmutable, Lakehouse ACID con *time travel*, Data Warehouse analítico y capa In-Memory `<10 ms`. |
| **Orquestación** | **Cloud Workflows + Cloud Scheduler** *(evolución: Cloud Composer / Airflow)* | Coordinación serverless y de bajo costo del flujo Medallion End-to-End. |
| **Gobierno** | **Dataplex**, **Cloud DLP / Policy Tags**, **IAM**, **Cloud KMS (CMEK)** | Data Domains, calidad de datos, enmascaramiento PII y propiedad criptográfica de datos del banco. |
| **Exposición** | **FastAPI + Dashboard Web Ejecutivo (Cloud Run)** | APIs REST en tiempo real (`/docs`) y Dashboard BI interactivo (`/dashboard`) conectados a BigQuery Gold. |

---

## Estructura del Repositorio

```text
databank-metropolitan-lumina/
├── docs/                   # Presentación Final del Proyecto (GitHub Pages + PDF)
│   ├── index.html          # Presentación interactiva HTML5 final (10 puntos + arquitectura animada)
│   ├── Presentacion_Final_Lumina_Bank_Grupo5.pdf # Presentación final consolidada en PDF
│   └── GUION_DEMO_Y_PRESENTACION_FINAL.md        # Guion de demo en vivo (5 min)
├── terraform/              # Infraestructura como Código (GCP: GCS, BigQuery, Iceberg, Pub/Sub, IAM)
│   └── README_TERRAFORM.md # Guía documentada de recursos Terraform y comandos de despliegue
├── pipelines/
│   ├── README_PIPELINES.md # Guía documentada para poblar Bronze, Silver Iceberg, Gold y Streaming
│   ├── streaming/          # Simulador PaySim + IoT hacia Cloud Pub/Sub (Entrega 2)
│   └── batch/              # Ingesta GCS Bronze + Apache Iceberg Silver + Modelo Estrella Gold (Entrega 2)
├── api/                    # API FastAPI + Dashboard Ejecutivo Web en Cloud Run (Entrega 3)
│   └── README_API.md       # Guía de despliegue en Cloud Run (`lumina-api`)
├── CONTEXTO_Y_PLAN.md      # Plan maestro, entregables y estado del proyecto
└── README.md               # Portada del portafolio
```

---

## Hoja de Ruta del Proyecto

- [x] **Fase 0:** Definición de arquitectura Data Lakehouse Medallion, estructura de portafolio GitHub y portal HTML5 interactivo.
- [x] **Entrega 1 (19 Dic 2026):** Blueprint End-to-End, Integración Multifuente y Sustentación Técnica, Económica y DRP/HA (consolidado en `docs/index.html` + `docs/Presentacion_Final_Lumina_Bank_Grupo5.pdf`).
- [x] **Entrega 2 (22 Dic 2026):** Despliegue real con Terraform (74 recursos en `grupo5-data-lakehouse-ucsur26`), carga Bronze → **Apache Iceberg Silver** (`data/*.parquet` + `v0.metadata.json`) → **Modelo Estrella Gold** (25,000 tx + *zero-copy* Google Trends y SEC), Gobierno PII (SHA-256 + Policy Tags) y Streaming Pub/Sub validado (`pipelines/`).
- [x] **Entrega 3 (29 Dic 2026):** API **FastAPI** + **Dashboard Ejecutivo Web en vivo** en Cloud Run (`https://lumina-api-5mkftqnxqq-uc.a.run.app/dashboard` y `/docs`), guion de Demo End-to-End y Presentación Final consolidada (HTML5 + PDF con los 10 puntos obligatorios).
