# Proyecto Final: Taller de Arquitectura Big Data — DataBank Metropolitan (Lumina Bank)

**Proyecto:** Arquitectura Big Data & Data Lakehouse (Data Engineering)  
**Fecha de inicio de planificación:** 13 de diciembre de 2026  

---

## 1. Documentos de Referencia

1. **Guía de Entregables:**  
   `/Users/paolo/Desktop/Maestría Ciencia de Datos e Inteligencia Artificial/Data Engineering/Sesion 03/Desarrollo+de+Proyecto+Cientifica+%281%29.pdf`
2. **Caso de Estudio Oficial (DataBank Metropolitan / Lumina Bank):**  
   `/Users/paolo/Desktop/Maestría Ciencia de Datos e Inteligencia Artificial/Data Engineering/Sesion 03/Taller+de+Arquitectura+Big+Data_+DataBank+Metropolitan.pdf`

---

## 2. Calendario y Estructura de Entregables

### Entrega 1 — Diseño, Arquitectura y Sustentación (35% total)
* **Fecha límite:** **19 de diciembre de 2026 — 11:59 pm**
* **Componentes:**
  1. **Examen (E): Caso de Estudio y Sustentación** *(Documento de Sustentación Técnica, Económica y de Resiliencia)*:
     - [x] **Justificación de Stack Tecnológico:** priorizando componentes GCP aprendidos en clase y herramientas complementarias *(cubierto en `docs/index.html` y `terraform/README_TERRAFORM.md`)*.
     - [x] **Análisis de Escalabilidad y Performance:** soporte ante aumentos masivos de volumen/peticiones (días de pago, cierres de mes, Cyber Monday, Black Friday).
     - [x] **Justificación Económica y Optimización de Costos:** optimización del costo operativo por transacción o pedido procesado *(falta opcionalmente exportar/adjuntar informe PDF si la plataforma pide documento aparte de `docs/index.html`)*.
     - [x] **Plan de Recuperación y Alta Disponibilidad (DRP/HA):** tolerancia a fallos y recuperación ante desastres en servicios o nodos críticos.
  2. **Proyecto Parte 1 (P1): Blueprint y Diseño de Ingesta / Almacenamiento**:
     - [x] **Integración Multifuente:** estrategia para conectar, modelar y cruzar datos heterogéneos (streaming + batch).
     - [x] **Diagrama de Arquitectura End-to-End:** capas de Ingesta, Cómputo, Almacenamiento y Exposición *(animado en `docs/index.html`)*.
     - [x] **Definición de Ingesta y Storage:** mecanismos de captura (streaming/batch) y motores de almacenamiento (Data Lake, Lakehouse, Data Warehouse, NoSQL/In-Memory).

### Entrega 2 — Proyecto Parte 2 (P2): Procesamiento, Modelado y Gobierno (25% total)
* **Fecha límite:** **22 de diciembre de 2026 — 11:59 pm** *(Mid-term de Código / Avance de Pipelines)*
* **Componentes:**
  - [x] **Infraestructura IaC Desplegada:** 74 recursos reales en `grupo5-data-lakehouse-ucsur26` con Terraform (`terraform/`).
  - [x] **Pipelines de Cómputo / Transformación:** carga a GCS Bronze (6 archivos), tablas externas BigLake (`lumina_bronze`) y transformación a **Apache Iceberg** (`lumina_silver` con Parquet + `v0.metadata.json` en GCS Silver).
  - [x] **Procesamiento Híbrido:** flujos batch Medallion completos + simulador streaming en vivo hacia Cloud Pub/Sub (`lumina-transactions-stream` y `lumina-atm-telemetry-stream`) *(opcional: añadir consumidor streaming persistente / Dataflow si se desea demostrar lectura continua)*.
  - [x] **Modelado para Analítica:** Modelo Estrella completo en `lumina_gold` (4 dimensiones + 4 tablas de hechos con **zero-copy JOIN** a Google Trends y SEC: 25,000 tx, 248 registros de liquidez, 1,488 de salud IoT y benchmark SEC).
  - [x] **Gobierno de Datos:** 4 Service Accounts de mínimo privilegio, Policy Tags PII en Data Catalog, seudonimización irreversible **SHA-256** en Silver/Gold y orquestador `Cloud Workflows` validado (`SUCCEEDED`).

### Entrega 3 — Proyecto Parte 3 (P3): Exposición, Demo End-to-End y Sustentación (40% total)
* **Fecha límite Repositorio:** **29 de diciembre de 2026 — 5:00 pm**
* **Sustentación y Demo Final:** **29 de diciembre de 2026, en clase** *(nota individual y grupal)*
* **Componentes:**
  - [x] **Capa de Exposición y Servicios (APIs):** API REST `FastAPI` (`api/`) construida con Cloud Build, almacenada en Artifact Registry (`lumina-docker`) y desplegada en **Cloud Run** con `lumina-sa-api`:
    - **URL en vivo:** `https://lumina-api-5mkftqnxqq-uc.a.run.app` (Swagger: `https://lumina-api-5mkftqnxqq-uc.a.run.app/docs`)
    - **Verificado:** `/health` → `status: OK`, `25,000` transacciones y `210` fraudes leídos en vivo desde `lumina_gold` (`452.9 ms`).
  - [ ] **Tablero BI (Looker Studio):** conectar Looker Studio a `grupo5-data-lakehouse-ucsur26.lumina_gold` con 4 bloques/páginas para las 4 verticales de Lumina Bank.
  - [ ] **Demostración de Caso de Uso Funcional:** guion de demo en vivo End-to-End (Streaming Pub/Sub → Silver Apache Iceberg → BigQuery Gold → API FastAPI Swagger → Looker Studio).
  - [ ] **Paquete Final en Plataforma:**
    - Informe detallado con capturas de pantalla reales (GCP Storage/Iceberg, BigQuery Gold, Cloud Run Swagger, Looker Studio y Terraform).
    - Código de despliegue estructurado en GitHub *(prácticamente 100% completo)*.
    - Presentación final (PowerPoint / Google Slides + `docs/index.html`) con los **10 puntos obligatorios**:
      1. Resumen ejecutivo — Alcance de la Migración/Implementación
      2. Situación actual
      3. Criterios de éxito, performance, en formato KPI
      4. Productos tecnológicos a usar
      5. Dependencias / supuestos o fuera de scope
      6. Arquitectura final *(la que genera la estimación de consumo del primer año)*
      7. Calculadora de consumo
      8. Demo End-to-End de implementación
      9. Conclusiones
      10. Next Steps

---

## 3. Resumen del Caso de Estudio: DataBank Metropolitan → Lumina Bank

### Contexto del Negocio
* **Región:** DataLandia — **>9 millones de clientes** en **8 distritos financieros**, atendidos originalmente por **12 bancos independientes y desconectados**.
* **Desafíos actuales:**
  * Expansión digital y dispersión de clientes (dependencia casi total de canales digitales).
  * Congestión y latencia en días de pago y cierres de mes.
  * Brecha demográfica (adultos mayores prefieren atención humana; jóvenes piden hiperpersonalización 100% digital).
  * Fragmentación entre los 12 bancos (no comparten alertas de fraude ni perfilamiento de riesgo).
  * Infraestructura física subutilizada (89% vive/trabaja a <8 km de un punto físico, sin conexión "última milla digital").
* **Iniciativa Financiera Lumina (Lumina Bank):** Unifica las 12 entidades en una sola plataforma compartida, eficiente y bajo demanda.
* **Alcance de nuestro equipo (RFP Back-End Inteligente):** El Front-End (apps, cajeros, biometría) ya fue adjudicado. Nuestro rol es diseñar e implementar el **Back-End Inteligente de Datos** (priorizando tecnologías Open Source y componentes GCP, reteniendo Lumina Bank la propiedad de los datos).

### Las 4 Verticales de Servicios y Datasets Asignados

| Vertical de Negocio | Requerimiento Clave | Velocidad | Dataset Oficial del PDF |
| :--- | :--- | :--- | :--- |
| **I. Decisiones en Tiempo Real** | Autorización de transacciones, detección de fraude, límites/saldos al instante, geolocalización, patrones de gasto. | Streaming (ms / s) | **PaySim** (Kaggle): `https://www.kaggle.com/datasets/stealthknight/paysim` |
| **II. Planes Diarios de Liquidez** | Predecir diariamente el efectivo y recursos por distrito según mercados, eventos futuros y tendencias de gasto. | Batch diario | **Google Trends** (`bigquery-public-data.google_trends.top_terms`) + **EDI** (Analytics Hub en GCP) + históricos de **PaySim** |
| **III. Informes Operativos Bajo Demanda** | Tiempos promedio de aprobación, costo operativo por transacción, ingresos por producto, salud financiera vs. banca tradicional. | Batch / OLAP | **SEC Public Dataset** (`bigquery-public-data.sec_quarterly_financials`) + agregaciones de **PaySim** |
| **IV. Mantenimiento y Planificación de Infraestructura** | Monitoreo de salud de servidores/terminales, análisis predictivo de caídas, rutas de alta congestión para nuevas oficinas/nodos. | Streaming + Batch | Logs/telemetría simulada de terminales + volumen transaccional de **PaySim** por distrito/hora |

### Estrategia de Integración Multifuente ("OJO: conectar las distintas fuentes")
Los 4 datasets no comparten una llave natural, por lo que se unifican mediante **enriquecimiento en la ingesta/transformación** y **dimensiones conformadas** (Modelo Estrella):
1. **Dimensión Tiempo (`fecha`, `hora`, `trimestre`):** Mapear `step` de PaySim (horas 1..744) a timestamps reales de un calendario → permite cruzar por día con **Google Trends** y **EDI**, y por trimestre con **SEC**.
2. **Dimensión Geográfica y Entidad (`distrito_id` [1..8], `banco_id` [1..12], `canal`):** Asignar determinísticamente (ej. vía hash sobre `nameOrig`) cada cliente de PaySim a uno de los 8 distritos de DataLandia, uno de los 12 bancos y un cajero/coordenada base. Mapear distritos a regiones/términos financieros de Google Trends.
3. **Dimensión Benchmark / Sector:** Cruzar KPIs agregados de Lumina Bank (calculados desde PaySim) contra promedios financieros del sector en **SEC** y señales de mercado en **EDI**.

---

## 4. Stack Definitivo Aprobado: Data Lakehouse Medallion (Open-Source-First sobre GCP + Terraform)

Alineado con lo visto en clase (**Terraform + GCS + Parquet/Avro/ORC/CSV + Apache Iceberg + BigQuery**) y los requisitos del caso **Lumina Bank** (código abierto, propiedad de datos del banco, tiempo real + batch, In-Memory + Lakehouse):

```text
[ORÍGENES DE DATOS]               [INGESTA]               [PROCESAMIENTO]              [DATA LAKEHOUSE (MEDALLION) + HOT]            [EXPOSICIÓN]

PaySim (Simulador) ───────────► Cloud Pub/Sub ──────► Dataflow (Apache Beam) ──┬──► Memorystore (Redis) ──────────────────────────► FastAPI (Cloud Run)
Logs/Cajeros (IoT)              [Streaming]           [Fraude en tiempo real]  │    [HOT / In-Memory: <10ms saldos y fraude]        [APIs tiempo real]
                                                                               │
Google Drive (CSV/Sheets) ────► Cloud Run Job ──────┐                          ├──► GCS (BRONZE - Raw: Parquet / Avro / CSV)
(Eventos, 12 bancos, 8 dist.)   [Batch API/Python]  │                          │         │
                                                    ├─► Dataproc Serverless ───┼──► GCS + Apache Iceberg / BigLake (SILVER)
SEC + Google Trends + EDI ────► BigQuery /          │   (PySpark) + BigQuery   │    [ACID, Time Travel, limpieza, PII, cruce]
(BigQuery Public &              Analytics Hub ──────┘   SQL / dbt              │         │
 Analytics Hub - Zero-Copy)     [Batch]                                        └──► BigQuery / Iceberg (GOLD - Modelo Estrella) ──► Looker Studio + API
                                                                                    [Liquidez, KPIs operativos, SEC, Congestión]

                      [ORQUESTACIÓN]: Cloud Workflows + Cloud Scheduler  (evolución enterprise: Cloud Composer / Airflow)
                      [IaC]:          Terraform (buckets, BigQuery, Iceberg/BigLake, Pub/Sub, IAM, Cloud Run, Workflows)
                      [GOBIERNO]:     Dataplex (Data Domains + Calidad) • Cloud DLP / Policy Tags (PII) • IAM + Cloud KMS (CMEK)
```

### Justificación Rápida por Capa
* **IaC:** `Terraform` automatiza el despliegue reproducible de toda la plataforma en GCP.
* **Ingesta:** `Cloud Pub/Sub` absorbe picos de días de pago/Cyber Monday sin pérdida de eventos; `Cloud Run Jobs (Python)` ingiere archivos operativos desde **Google Drive** (calendario de ferias/festivos y maestro de 12 bancos/8 distritos); `BigQuery Analytics Hub / Public Datasets` conecta SEC, EDI y Google Trends en modo *zero-copy*.
* **Procesamiento Híbrido:** `Cloud Dataflow (Apache Beam)` para streaming de baja latencia (fraude y telemetría) + `Dataproc Serverless (Apache Spark)` y `BigQuery SQL` para pipelines Medallion batch/Lakehouse.
* **Almacenamiento Dual (Lakehouse Medallion + Hot):**
  * **Hot (`In-Memory`):** `Memorystore for Redis` (`<10 ms`) para saldos, límites y alertas de fraude en vivo.
  * **Bronze (`Data Lake`):** `Cloud Storage (GCS)` inmutable en formatos abiertos (`Parquet`, `Avro`, `CSV`).
  * **Silver (`Data Lakehouse`):** `Apache Iceberg` sobre GCS integrado con `BigLake / BigQuery` (transacciones ACID, *time travel*, *schema evolution*, limpieza, enmascaramiento PII y cruce multifuente).
  * **Gold (`Data Warehouse / Analítica`):** Esquema Estrella en `BigQuery` particionado y clusterizado para BI y APIs.
* **Orquestación:** `Cloud Workflows + Cloud Scheduler` (serverless, bajo costo y 100% gestionado con Terraform; con ruta de evolución a `Cloud Composer / Apache Airflow`).
* **Seguridad y Gobierno:** Encriptación TLS + `Cloud KMS` (CMEK), enmascaramiento PII con `Cloud DLP / Policy Tags`, acceso `IAM` de mínimo privilegio y dominios de datos en `Dataplex` (Fraude, Liquidez, Finanzas, Infraestructura).
* **Exposición:** `FastAPI` (Python open source) en `Cloud Run` + tablero `Looker Studio`.
* **Documentación Interactiva (Portafolio):** Portal HTML5 animado en `docs/index.html` (listo para GitHub Pages).

---

## 5. Plan de Trabajo Paso a Paso

### Fase 1: Entrega 1 (13 dic → 19 dic)
1. Confirmar stack definitivo según lo visto en clase y disponibilidad de cuenta GCP.
2. Diseñar el esquema de integración de las 4 fuentes (llaves, enriquecimiento y modelo estrella).
3. Construir el **Diagrama de Arquitectura End-to-End** (Ingesta, Cómputo, Almacenamiento, Exposición + Gobierno).
4. Redactar la **Sustentación Técnica, Económica y de Resiliencia**:
   * Justificación del Stack.
   * Escalabilidad y Performance (cálculo de TPS en día normal vs. pico día de pago / Cyber Monday).
   * Justificación Económica (estimación con GCP Pricing Calculator y costo por transacción).
   * DRP / HA (multi-región, backups, RTO y RPO objetivo).

### Fase 2: Entrega 2 (20 dic → 22 dic)
1. Crear simulador de eventos streaming a partir de una muestra de PaySim.
2. Implementar pipeline de streaming (detección de fraude + actualización en Redis / persistencia).
3. Implementar pipeline batch (limpieza, enriquecimiento y cruce PaySim + Trends + EDI + SEC).
4. Materializar tablas del modelo analítico (Silver/Gold) y documentar/aplicar reglas de gobierno de datos (acceso, enmascaramiento, dominios).

### Fase 3: Entrega 3 (23 dic → 29 dic)
1. Crear API sencilla (`FastAPI`) + tablero en Looker Studio conectado a Gold.
2. Probar demo End-to-End completa y recopilar capturas de pantalla para el informe.
3. Estructurar repositorio final en GitHub con instrucciones de despliegue.
4. Armar presentación final con los 10 bullets obligatorios y la calculadora de consumo del 1er año.

---

## 6. Siguiente Paso (Preguntas Pendientes para Continuar)

Al retomar el trabajo en VS Code, definir estos 3 puntos antes de redactar la Entrega 1:
1. **Servicios GCP vistos en clase:** ¿Qué herramientas específicas usó el profesor (Dataflow, Dataproc, BigQuery, Pub/Sub, Composer/Airflow, Cloud Run, Cloud Functions)?
2. **Entorno de ejecución:** Cuenta/créditos de GCP (o sandbox cloud) para las Entregas 2 y 3, o ejecución híbrida con Docker local.
3. **Punto de arranque:** Comenzar con el diseño detallado de la **Integración Multifuente** y el **Diagrama End-to-End** para la Entrega 1.
