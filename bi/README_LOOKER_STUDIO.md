# Guía del Tablero Ejecutivo en Looker Studio — Lumina Bank (Entrega 3)

Esta guía te permite construir en **~15 minutos** un tablero ejecutivo profesional en **Looker Studio** conectado en vivo a tu Data Warehouse **`grupo5-data-lakehouse-ucsur26.lumina_gold`**, cubriendo las **4 Verticales de Negocio** de Lumina Bank sin costo de licencias (\$0).

---

## 1. Paso Previo: Crear las 4 Vistas Optimizadas para BI en BigQuery

Ejecuta este comando desde la raíz del repositorio para crear las vistas pre-cruzadas (costo \$0):

```bash
bq query --use_legacy_sql=false --location=US < pipelines/batch/05_bi_looker_views.sql

# Verifica que aparecen las 4 vistas vw_bi_* en lumina_gold
bq ls --project_id=grupo5-data-lakehouse-ucsur26 lumina_gold
```

Las 4 vistas creadas son:
1. `vw_bi_v1_fraude_operaciones` *(Vertical I — Fraude, Latencia y Ahorro por Banco/Distrito)*
2. `vw_bi_v2_liquidez_distrito` *(Vertical II — Liquidez Diaria + Google Trends + EDI)*
3. `vw_bi_v3_benchmark_sec` *(Vertical III — Lumina Bank vs. Banca Tradicional SEC)*
4. `vw_bi_v4_infraestructura_iot` *(Vertical IV — Salud IoT, Congestión y Coordenadas de Terminales)*

---

## 2. Conectar BigQuery con Looker Studio

1. Entra a **https://lookerstudio.google.com** con tu misma cuenta de GCP (`silverpaolo09@gmail.com`).
2. Haz clic en **Crear → Informe** (*Blank Report*).
3. Selecciona el conector **BigQuery**.
4. Navega en: **Mis proyectos → `grupo5-data-lakehouse-ucsur26` → `lumina_gold`**.
5. Agrega primero la vista `vw_bi_v1_fraude_operaciones` y haz clic en **Añadir al informe**.
6. Para sumar las otras 3 vistas al mismo tablero: menú superior **Recurso → Gestionar fuentes de datos añadidas → Añadir una fuente de datos → BigQuery** y añade `vw_bi_v2_liquidez_distrito`, `vw_bi_v3_benchmark_sec` y `vw_bi_v4_infraestructura_iot`.
7. **Título sugerido del informe:** `Lumina Bank — Executive Data Lakehouse Dashboard (Grupo 5)`.

---

## 3. Diseño Recomendado del Tablero (4 Páginas — 1 por Vertical)

### Página 1: Vertical I — Decisiones en Tiempo Real y Fraude
*Fuente de datos:* `vw_bi_v1_fraude_operaciones`

- **Filtros superiores (Controles desplegables):** `nombre_distrito`, `nombre_banco`, `tipo_tx`, `evento_feria_nombre`.
- **4 Tarjetas de Resultados (Scorecards):**
  1. `SUM(total_transacciones)` → **Total Transacciones (25,000)**
  2. `SUM(fraudes_confirmados)` → **Fraudes Detectados (210)**
  3. `SUM(monto_fraude_evitado_usd)` → **Monto de Fraude Bloqueado (USD)**
  4. `AVG(latencia_promedio_ms)` → **Latencia Media de Aprobación (ms)**
- **Gráfico 1 (Serie temporal / Líneas):** Dimensión `fecha` | Métricas `SUM(total_transacciones)` y `SUM(fraudes_confirmados)` *(resalta los picos de Quincena y Cyber Monday)*.
- **Gráfico 2 (Barras horizontales):** Dimensión `tipo_tx` | Métricas `SUM(total_transacciones)` y `SUM(fraudes_confirmados)`.
- **Gráfico 3 (Tabla con mapa de calor):** Dimensión `nombre_banco` | Métricas `SUM(total_transacciones)`, `SUM(fraudes_confirmados)`, `AVG(latencia_promedio_ms)`, `SUM(costo_total_lumina_usd)`.

---

### Página 2: Vertical II — Planes Diarios de Liquidez (PaySim + Trends + EDI)
*Fuente de datos:* `vw_bi_v2_liquidez_distrito`

- **Filtros superiores:** `nombre_distrito`, `prioridad_efectivo`, `evento_feria_nombre`.
- **3 Tarjetas de Resultados:**
  1. `SUM(demanda_efectivo_predicha_usd)` → **Demanda Total Predicha de Efectivo**
  2. `AVG(indice_trends_financiero)` → **Índice Promedio Google Trends**
  3. `AVG(indice_volatilidad_edi)` → **Volatilidad Promedio de Mercado (EDI)**
- **Gráfico 1 (Barras apiladas / agrupadas):** Dimensión `nombre_distrito` | Métricas `SUM(salidas_efectivo_usd)` vs. `SUM(demanda_efectivo_predicha_usd)`.
- **Gráfico 2 (Combinado — Barras + Línea):** Dimensión `fecha` | Barra: `SUM(demanda_efectivo_predicha_usd)` | Línea: `AVG(indice_volatilidad_edi)`.
- **Gráfico 3 (Tabla operativa diaria):** `fecha`, `nombre_distrito`, `evento_feria_nombre`, `demanda_efectivo_predicha_usd`, `prioridad_efectivo`.

---

### Página 3: Vertical III — Informes Operativos y Benchmark vs. SEC
*Fuente de datos:* `vw_bi_v3_benchmark_sec`

- **4 Tarjetas de Resultados:**
  1. `MAX(lumina_ahorro_costo_pct)` → **Ahorro Costo/Tx Lumina (45%)**
  2. `MAX(costo_promedio_tx_lumina_usd)` → **Costo/Tx Lumina Lakehouse**
  3. `MAX(lumina_ingresos_est_usd)` → **Ingresos Estimados por Comisiones (USD)**
  4. `AVG(sec_roa_subsector_pct)` → **ROA Promedio Banca SEC (%)**
- **Gráfico 1 (Barras):** Dimensión `subsector_bancario` | Métrica `AVG(avg_ingresos_musd)` *(Benchmark de ingresos en millones USD del sector bancario SEC)*.
- **Gráfico 2 (Tabla comparativa):** `trimestre_sec_id`, `subsector_bancario`, `entidades_reportantes`, `avg_ingresos_musd`, `avg_utilidad_neta_musd`, `sec_roa_subsector_pct`.

---

### Página 4: Vertical IV — Salud de Infraestructura y Expansión de Nodos (IoT)
*Fuente de datos:* `vw_bi_v4_infraestructura_iot`

- **Filtros superiores:** `nombre_distrito`, `canal`, `estado_planificacion`.
- **3 Tarjetas de Resultados:**
  1. `AVG(uptime_saludable_pct)` → **Uptime Promedio de Red (%)**
  2. `AVG(cpu_promedio_pct)` → **CPU Promedio Terminales (%)**
  3. `SUM(alertas_dia)` → **Total Alertas de Congestión / Falla**
- **Gráfico 1 (Mapa de burbujas / Google Maps):** Campo geográfico `geo_coordenadas` *(en Looker Studio cambia su tipo de dato a **Geográfico → Latitud, Longitud**)* | Tamaño: `SUM(tx_dia)` | Color: `AVG(cpu_promedio_pct)`.
- **Gráfico 2 (Barras horizontales — Top 10 nodos críticos):** Dimensión `terminal_id` | Métrica `SUM(alertas_dia)` y `MAX(latencia_pico_ms)`.
- **Gráfico 3 (Tabla de planificación):** `nombre_distrito`, `terminal_id`, `canal`, `AVG(cpu_promedio_pct)`, `MIN(efectivo_minimo_pct)`, `estado_planificacion`.

---

## 4. Cómo Compartirlo para la Entrega Final y la Demo

1. Haz clic en **Compartir → Gestionar acceso → Cualquier persona con el enlace puede ver**.
2. Toma capturas de las 4 páginas del tablero para incluirlas en tu **Informe Final** y en la **Presentación de Sustentación**.
3. Guarda el enlace público del tablero en `README.md` y en `docs/index.html` para abrirlo en un clic durante la demo en vivo.
