# Análisis del mercado internacional de fichajes de fútbol (2005-2024)

## Proyecto final de Bases de Datos | ITAM
Valentino López Vargas  223908

### 1. Descripción del proyecto

Este proyecto tiene como finalidad diseñar, implementar y analizar una base de datos relacional sobre el mercado internacional de transferencias de futbolistas profesionales entre 2005 y 2024.

Mediante PostgreSQL se realizó la limpieza, transformación y normalización de los datos. El modelo final se justifica hasta la cuarta forma normal (4NF) bajo los contratos de dominio documentados. Se implementaron seis consultas SQL avanzadas y una API REST utilizando FastAPI.

### 2. Conjunto de datos

**Nombre:** Football Transfers Dataset (2005–2024).

**Autor:** Tiago Cumetti.

**Fuente original:** Transfermarkt.

**Licencia:** Creative Commons Attribution 4.0 (CC BY 4.0).

**Enlaces:**

- Dataset: https://doi.org/10.5281/zenodo.17921143
- Documentación: https://github.com/TiagoCumetti/football_transfers_dataset
- Fuente original: https://www.transfermarkt.com/

### 3. Origen y justificación

Los datos fueron recopilados mediante técnicas de web scraping sobre páginas públicas de Transfermarkt. El conjunto de datos busca facilitar la investigación académica del mercado futbolístico y la movilidad de jugadores entre clubes y ligas.

Se seleccionó este dataset debido a su riqueza estadística, cobertura internacional y estructura desnormalizada, que permite aplicar los conocimientos adquiridos durante el curso.

El archivo publicado presenta un preprocesamiento realizado por su autor, incluyendo la eliminación de duplicados y la generación de variables derivadas. Sin embargo, conserva información de múltiples entidades en una misma estructura tabular, así como atributos multivaluados y redundancias.

### 4. Dimensiones y cobertura

| Característica | Valor |
|---|---:|
| Transferencias | 141,538 |
| Atributos | 48 |
| Jugadores | 41,734 |
| Clubes | 1,531 |
| Ligas | 50 |
| Ventanas de transferencia | 40 |
| Periodo | 2005–2024 |

Cada registro representa una transferencia de un jugador entre dos clubes durante una ventana de fichajes.

### 5. Periodicidad de actualización

Los datos están organizados en ventanas de transferencias de verano e invierno. El archivo utilizado corresponde a una recopilación histórica con cobertura hasta 2024. No se ha identificado una frecuencia oficial de actualización del dataset publicado.

### 6. Diccionario de datos

#### Atributos del jugador

| Atributo | Descripción | Tipo propuesto |
|---|---|---|
| player_name | Nombre del jugador | TEXT |
| player_url_name | Nombre utilizado en la URL | TEXT |
| player_id | Identificador del jugador | TEXT |
| date_of_birth | Fecha de nacimiento | DATE |
| age | Edad al momento del fichaje | INTEGER |
| nationality | Nacionalidades del jugador | TEXT |
| role | Categoría general de posición | TEXT |
| position | Posición específica | TEXT |
| market_value | Valor de mercado en millones de euros | NUMERIC |
| current_club | Club registrado a febrero de 2025 o estado de retiro | TEXT |
| last_club | Último club registrado según el corte del autor | TEXT |

#### Atributos de los clubes

Los siguientes diez atributos aparecen tanto para el club de origen (prefijo `source_`) como para el club de destino (prefijo `target_`), generando veinte campos en total. Los sufijos son `country`, `league`, `league_id`, `club`, `club_id`, `club_n_players`, `club_foreigners`, `club_avg_age`, `club_avg_mv` y `club_tot_mv`.

### 7. Normalización del mercado de fichajes

Una transferencia vincula un jugador, una ventana y dos participaciones con roles distintos. Cada participación guarda el alias, la liga y la observación estadística reportados en el fichaje. Un club puede tener varios nombres y dos observaciones de un club en la misma ventana pueden tener cifras distintas. La tabla puente de nacionalidades conserva el conjunto reportado para cada jugador en el corte histórico.

#### Esquema entidad–relación (topología conservada después de la migración 11)

```mermaid
erDiagram
    pais ||--o{ liga : alberga
    club ||--o{ club_alias : tiene
    club ||--o{ observacion_club : registra
    ventana_transferencia ||--o{ observacion_club : contextualiza
    posicion ||--o{ jugador : clasifica
    jugador ||--o{ jugador_nacionalidad : tiene
    nacionalidad ||--o{ jugador_nacionalidad : identifica
    jugador ||--o{ transferencia : participa
    ventana_transferencia ||--o{ transferencia : agrupa
    transferencia ||--|{ transferencia_club : "un origen y un destino"
    liga ||--o{ transferencia_club : corresponde
    club_alias ||--o{ transferencia_club : identifica
    observacion_club ||--o{ transferencia_club : describe
```

La PK `(transfer_key,lado)` y los triggers diferidos precisan la cardinalidad del diagrama a exactamente dos participaciones. Los identificadores externos, incluido `jugador_id`, son TEXT en el esquema instalado. Los IDs de alias y observación son BIGINT generados por PostgreSQL.

#### Dependencias y forma normal: diagnóstico del esquema anterior a 11

| Regla | Alcance |
|---|---|
| `transfer_key → atributos del evento` y `(player_id,timestamp,source_club_id,target_club_id) → transfer_key` | Identidad y codificación del origen. Ambas clausuras alcanzan los 48 atributos escalares bajo estas premisas. La clave compuesta es mínima en la muestra. Su unicidad requiere una regla entre tablas para futuras escrituras. |
| `player_id → ficha del jugador`, `position → role`, `league_id → nombre, país`, `timestamp → descriptores temporales` | Reglas del corte histórico y de sus catálogos. El rol se deduce también desde jugador por transitividad. |
| `player_id ↠ nacionalidad individual` | DMV no trivial en la relación expandida. La nacionalidad es independiente del evento bajo la semántica del corte. Por Fagin se separan membresías y fichajes. |
| `anio → temporada` | Se deduce si las fórmulas observadas son obligatorias. Año tiene dos períodos. Bajo ese contrato, `ventana_transferencia` queda en **3NF** y requiere separar o derivar la temporada para alcanzar 4NF. |
| `fee_texto → importe` | Compatible con los 3,845 estados de texto observados, incluido el ausente. Si la interpretación es determinista, `transferencia` queda en **2NF** y requiere una regla única para obtener el importe. |
| `jugador.nombre → nombre_url` | Los 800 nombres compartidos por varios jugadores cumplen esta DF en la muestra. Si la fuente exige que el nombre fije la URL, la ficha también queda en **2NF**. |

En el esquema anterior a 11, las otras nueve relaciones alcanzaban 4NF bajo las dependencias de sus respectivos contratos. En el modelo final, se adoptaron las fórmulas temporales y de importes como contratos, se retiraron las tres columnas derivables y no se postuló nombre→nombre_url como regla semántica. Bajo las dependencias documentadas, las doce relaciones finales cumplen 4NF; véase la sección 16 de la demostración. La demostración desarrolla los cortes por proyección, los cambios de representación, la conservación y los contraejemplos por tabla. [Demostración y resultados por consulta](docs/normalizacion.md)

#### Verificación del paso 14 (instantánea histórica anterior a 11)

| Comprobación sobre PostgreSQL 18.6 | Resultado |
|---|---:|
| Transferencias / participaciones | 141,538 / 283,076 |
| Consulta 10 de 07, filas no reconstruidas / espurias en 38 atributos | 0 / 0 |
| Membresías transferencia–nacionalidad perdidas / adicionales, de 181,482 | 0 / 0 |
| Listas de nacionalidades cuyo texto difiere tras su reconstrucción | 18,747 |
| Discrepancias en nueve deltas con tolerancia 10⁻⁶ / error máximo absoluto | 0 / 10⁻¹³ |
| Transferencias con lados inválidos / inconsistencias de club / de ventana | 0 / 0 / 0 |

Para reproducir la comprobación tras las pruebas de integridad, ejecutar [10_normalizacion.sql](sql/10_normalizacion.sql) completo. Incluye la consulta 10 literal del script 07 y se ejecuta en una sola instantánea de lectura. Los futuros cambios en transferencia, transferencia_club, club_alias y observacion_club requieren aislamiento `SERIALIZABLE`. FastAPI implementa el reintento de la transacción completa ante SQLSTATE `40001`.

#### Scripts del proyecto

| Archivo | Función |
|---|---|
| [01_staging.sql](sql/01_staging.sql) | Define el esquema de entrada y la tabla de 48 columnas de texto para los datos crudos. |
| [02_exploracion.sql](sql/02_exploracion.sql) | Perfila nulos, cardinalidades, dominios, variables numéricas y granularidad de las estadísticas. |
| [03_limpieza.sql](sql/03_limpieza.sql) | Define la vista tipada, convierte campos económicos opcionales, normaliza espacios y deriva la categoría de importe. |
| [04_dependencias.sql](sql/04_dependencias.sql) | Contrasta determinantes de estadísticas y la independencia de nacionalidades por transferencia. |
| [05_esquema_normalizado.sql](sql/05_esquema_normalizado.sql) | Define las doce tablas, sus PK, FK, restricciones de dominio y claves alternativas. |
| [06_carga_normalizada.sql](sql/06_carga_normalizada.sql) | Carga las tablas con SQL, expande nacionalidades y participantes, asigna IDs y valida cardinalidades. |
| [07_validacion.sql](sql/07_validacion.sql) | Comprueba lados, compatibilidad y conservación. Contiene el DDL de las tres vistas, incluida la final. |
| [08_integridad.sql](sql/08_integridad.sql) | Instala el validador y los ocho triggers de integridad y protección. |
| [09_pruebas_integridad.sql](sql/09_pruebas_integridad.sql) | Pruebas unitarias y concurrencia en psql; ejecutar sobre una réplica. |
| [10_normalizacion.sql](sql/10_normalizacion.sql) | Audita el catálogo, recalcula clausuras, contrasta DF y DMV y verifica reconstrucciones sin modificar datos. |


### 8. Complemento del diccionario y consideraciones éticas

Los prefijos `source_` y `target_` distinguen origen y destino. `country` identifica el país de la liga, `league` su nombre, `league_id` su identificador, `club` el nombre reportado, `club_id` su identificador, `club_n_players` la cantidad de jugadores, `club_foreigners` los extranjeros, `club_avg_age` la edad promedio, `club_avg_mv` el valor de mercado promedio y `club_tot_mv` el valor total reportado. Los valores de mercado y los importes se expresan en millones de euros.

| Campo | Significado y dominio |
|---|---|
| transfer_period | Summer o Winter; ventana de fichajes |
| year | Año entero |
| timestamp | Identificador textual de ventana, p. ej. 2005_s; no es una fecha exacta |
| season | Temporada convencional |
| adjusted_season | Temporada ajustada según ventana |
| fee | Texto de importe o tipo de operación, puede faltar |
| fee_cleaned | Importe numérico en millones de euros o NULL si no se conoce |
| transfer_key | Identificador textual del evento |
| delta_n_players, delta_foreigners | Cantidades de destino menos origen |
| delta_avg_age, delta_avg_mv, delta_tot_mv | Estadística de destino menos origen |
| delta_source_avg_age, delta_target_avg_age | Edad individual menos promedio del club correspondiente |
| delta_source_avg_mv, delta_target_avg_mv | Valor individual menos promedio del club correspondiente |

Los campos numéricos son edad, año, cantidades de plantilla, edades y valores promedio, valores totales, valor individual, importe depurado y deltas. Los identificadores, clubes, países, ligas, posiciones, roles y categorías son cualitativos; los nombres y el texto de importe pueden contener variantes textuales. Fecha de nacimiento y etiquetas de ventana son temporales. No existe día exacto de cada movimiento en este conjunto.

Los importes desconocidos no equivalen a cero. Las valoraciones de Transfermarkt son estimaciones, no mediciones independientes del talento. La selección de ligas y las ausencias pueden sesgar comparaciones internacionales; los clubes actuales corresponden al corte de extracción y no necesariamente al momento del fichaje. Las nacionalidades se tratan como conjuntos sin inferir prioridad. Los datos personales son públicos, pero se limitan al propósito académico. El conjunto publicado ya fue preprocesado; no se desnormalizó una BD propia para simular el ejercicio. La aceptación de la fuente bajo ese criterio de la rúbrica corresponde al profesor.

 ### 9. Replicación y corrección final

**Requisitos:** PostgreSQL (probado por el equipo en la versión 18.6), DBeaver o psql y Python 3.10+ para la API y la generación de reportes. El entorno local de prueba utilizó Python 3.13.9.

Descargar el archivo original `football_transfers_dataset.csv` desde el DOI indicado en la sección de fuentes. Renombrarlo a `football_transfers_data.csv` y guardarlo en `data/raw/`, sin modificar su contenido. No subir el CSV ni las credenciales al repositorio.

#### Procedimiento de replicación

En una base de datos nueva llamada `football_transfers`:

1. Ejecutar `sql/01_staging.sql`.
2. Importar el CSV a `staging.transferencias_raw` mediante DBeaver, utilizando encabezados, separador de coma, codificación UTF-8 y mapeo de columnas por nombre. Alternativamente, desde psql y desde la raíz del repositorio:

   `\copy staging.transferencias_raw FROM 'data/raw/football_transfers_data.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')`

3. Ejecutar `sql/03_limpieza.sql` para crear la vista tipada `staging.transferencias_limpias`.
4. Ejecutar `sql/02_exploracion.sql` y `sql/04_dependencias.sql`. El script 02 se ejecuta después del 03 porque sus últimas consultas dependen de la vista de datos limpios.
5. Ejecutar los scripts 05, 06, 07 y 08, en ese orden, para construir, poblar y validar el modelo relacional original e implementar las restricciones de integridad.
6. Ejecutar `sql/09_pruebas_integridad.sql` mediante psql sobre una réplica y `sql/10_normalizacion.sql` como auditoría del modelo anterior a la corrección final.
7. Revisar y ejecutar `sql/11_correcciones_normalizacion.sql` una sola vez, en una sesión nueva con autocommit y sin escrituras concurrentes. Si alguna comprobación falla, ejecutar `ROLLBACK` y revisar el error antes de continuar.
8. Ejecutar `sql/12_validacion_final.sql` para comprobar la conservación de los datos y la integridad del modelo corregido.
9. Ejecutar `sql/13_analisis.sql` para obtener los resultados analíticos.

**Orden completo de ejecución:** 01 → importación del CSV → 03 → 02 → 04 → 05 → 06 → 07 → 08 → 09 → 10 → 11 → 12 → 13.

#### Consideraciones sobre el modelo final

Los scripts de creación y carga están destinados a una réplica nueva. Si se trabaja sobre la base ya poblada y corregida, no deben ejecutarse nuevamente los scripts 01–11. El script 10 es una auditoría histórica y utiliza columnas eliminadas por la migración 11.

El script 11 sustituye la definición de la vista reconstruida, mantiene sus columnas de salida y los ocho triggers, incorpora el contrato de codificación del identificador y elimina tres columnas derivables redundantes de las tablas físicas. No elimina registros. Las doce entidades y el diagrama de relaciones se conservan.

**Diseño final implementado:** las temporadas se calculan a partir del año y período; `fee_cleaned` se deriva de `fee` mediante `futbol.fn_importe`, conforme al parser contrastado en N19. Se preserva `nombre_url` como descriptor del proveedor por jugador, sin imponer que el nombre visible determine la URL.

La función de integridad comprueba la clave textual canónica para impedir duplicados naturales bajo el contrato de identificadores positivos y ventana codificada.

Véase el [addendum de la demostración](docs/normalizacion.md#16-corrección-final-implementada).

#### Evidencia experimental y alcance de la replicación

El 1 de diciembre de 2026 se ejecutó el script 11 en la instancia local y se confirmó la eliminación de las tres columnas redundantes. Posteriormente, las 14 consultas del script 12 se ejecutaron sin errores registrados y con cero discrepancias en las comprobaciones de conservación e integridad.

Los resultados confirmaron:

- 141,538 transferencias reconstruidas.
- 141,538 claves únicas.
- 48 atributos reconstruidos.
- 52,549 pares jugador-nacionalidad conservados.
- 40 ventanas de transferencia.
- Cero filas perdidas o espurias en la comparación de atributos escalares.
- Cero discrepancias en los nueve atributos derivados, bajo una tolerancia de 10⁻⁶.

La evidencia completa se encuentra en [auditoria_final_bd.txt](docs/auditoria_final_bd.txt).

Aunque los scripts necesarios para la replicación están incluidos en el repositorio, todavía no se ha certificado experimentalmente una instalación completa desde una base vacía.

### 10. Análisis de resultados

[13_analisis.sql](sql/13_analisis.sql) contiene seis consultas: evolución y cobertura de importes por año (LAG), rutas internacionales (DENSE_RANK), balance conocido por liga (CTE, UNION ALL), prima por edad y rol (percentil), concentración del gasto (sumas de ventana) y categorías por ventana. Todas usan la vista construida sobre las tablas normalizadas. Los importes son millones de euros; el saldo conocido no equivale a un balance completo.

Resultados ya acreditados en la auditoría: 141,538 transferencias; 75,472 con importe desconocido (53.32%), 40,987 con importe cero (28.96%) y 25,079 con importe positivo (17.72%). La elevada ausencia de importes obliga a reportar cobertura y evitar inferencias de gasto total. Las categorías distinguen préstamos, fines de préstamo y fichajes libres reportados sin afirmar contratos exactos.

Para generar tablas reales y hallazgos automáticamente en `docs/resultados.md` y en este README, ejecutar `python -m api.resultados` con la conexión configurada como se indica abajo. Los resultados ya fueron generados localmente y se presentan al final del README y en docs/resultados.md.

### 11. API REST (FastAPI)

Desde la raíz del repositorio:

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -r api/requirements.txt
export DATABASE_URL='postgresql://TU_USUARIO@localhost:5423/football_transfers'
# Si PostgreSQL exige contraseña, libpq puede leer ~/.pgpass (permisos 600).
python -m uvicorn api.main:app --host 127.0.0.1 --port 8000
```

No guardar la contraseña en Git. Si se usa un DSN con contraseña, establecerlo localmente sin copiarlo al repositorio. El servicio es una demo local sin autenticación, no se debe publicar en Internet.

Abrir `http://127.0.0.1:8000/docs` para Swagger; `GET /health` verifica conexión. La API usa parámetros y nombres de tabla y columna de una lista permitida, transacciones SERIALIZABLE para escrituras, reintento completo ante 40001, 409 para conflictos y 404 para filas inexistentes.

| Operación | Ruta |
|---|---|
| Listar tablas y claves | GET /tablas |
| Listar registros | GET /tablas/{table}?limit=10&offset=0 |
| Leer un registro | GET /tablas/{table}/registro?key=... |
| Crear catálogo o relación | POST /tablas/{table} |
| Actualizar registro | PATCH /tablas/{table}/registro?key=... |
| Borrar registro | DELETE /tablas/{table}/registro?key=... |
| Listar fichajes reconstruidos | GET /transferencias?anio=2024&limit=10 |
| Crear fichaje y dos lados | POST /transferencias |
| Leer fichaje | GET /transferencias/{clave} |
| Actualizar fichaje y lados | PATCH /transferencias/{clave} |
| Eliminar fichaje y dos lados | DELETE /transferencias/{clave} |

Para claves compuestas repetir `key` en el orden que devuelve GET /tablas; los IDs generados no se proporcionan al crear. La creación y el borrado de participaciones se gestionan atómicamente junto al evento, ya que un fichaje con un solo lado es inválido. Las FKs impiden eliminar referencias utilizadas. Un cambio de identidad de un fichaje requiere crear otro evento y eliminar el anterior explícitamente. Los importes son derivados: se modifica `fee_texto`, no `importe`. Ejemplo de cuerpo para POST /transferencias (sustituir los identificadores por valores existentes y una combinación libre):
```json
{"jugador_id":"123","ventana_id":"2024_s","edad":23,"valor_mercado":2.5,"fee_texto":"€1.5m","origen":{"alias_id":1,"liga_id":"L1","observacion_id":1},"destino":{"alias_id":2,"liga_id":"L2","observacion_id":2}}
```

Ejemplo de lectura: `curl 'http://127.0.0.1:8000/transferencias?anio=2024&limit=2'`. Con el servidor iniciado, en otra terminal y sobre una réplica, `python -m api.smoke_test` verifica CRUD básico, unicidad y lectura. El 1 de diciembre de 2026 se ejecutó esta prueba contra la instancia local PostgreSQL 18.6: CRUD básico sobre una nacionalidad artificial, conflicto de unicidad, lectura y listado: OK. También se verificó el arranque del servidor y Swagger. 

#### Prueba de integración CRUD de transferencias

El 2 de diciembre de 2026 se ejecutó exitosamente `api/smoke_test_transferencia.py` contra PostgreSQL 18.6 mediante FastAPI.

| Prueba | Resultado |
|---|---|
| Creación atómica de una transferencia y sus dos lados | OK |
| Lectura del evento | OK |
| Rechazo de claves duplicadas | OK |
| Actualización y reconstrucción del importe | OK |
| Activación de triggers de integridad | OK |
| Rollback ante modificaciones inválidas | OK |
| Eliminación del evento y sus participaciones | OK |
| Limpieza de registros artificiales | OK |

Posteriormente, se verificaron los conteos directamente en PostgreSQL:

| Entidad | Registros |
|---|---:|
| Transferencias | 141,538 |
| Participaciones origen-destino | 283,076 |
| Jugadores | 41,734 |
| Jugador artificial de prueba | 0 |

La prueba confirma el funcionamiento del ciclo CRUD completo de una transferencia artificial, la aplicación de las restricciones de integridad y la eliminación de los registros utilizados durante la prueba.

La replicación completa desde una base vacía permanece pendiente de certificación experimental.

### 12. Scripts adicionales

| Archivo | Función |
|---|---|
| sql/11_correcciones_normalizacion.sql | Migración transaccional con guardas y validación escalar |
| sql/12_validacion_final.sql | Auditoría posterior de reconstrucción, deltas, categorías y clave |
| sql/13_analisis.sql | Seis consultas analíticas |
| api/main.py | API REST y CRUD transaccional |
| api/resultados.py | Exporta las tablas analíticas a Markdown, no transforma los datos de origen |
| api/smoke_test.py | Prueba local de API |
| api/smoke_test_transferencia.py | Prueba de integración CRUD de transferencias, integridad y rollback |

### 13. Resultados de exploración y decisiones de diseño

Las 26 consultas de `02_exploracion.sql` se ejecutaron sobre la instancia local el 1 de diciembre de 2026. El [informe de auditoría](docs/auditoria_final_bd.txt) registra las consultas, conteos y resultados (hasta 60 filas por consulta). Las cifras monetarias están en millones de euros.

| Consulta | Resultado principal |
|---|---|
| 1–2 | 141,538 registros; 48 atributos. |
| 3 | 41,734 identificadores de jugador, 50 identificadores de liga en cada lado, 37 países en cada lado; 13 ausencias en fee y 75,472 en fee_cleaned. |
| 4–5 | Cero grupos de clave duplicada; 2005–2024 y 40 ventanas. |
| 6 | Edad 16–43 años, promedio 25.09; importe conocido de 0 a 222, media 1.40. |
| 7 | 17 posiciones; Centre-Forward (27,958), Centre-Back (24,078), Central Midfield (14,701). |
| 8 | 3,862 movimientos en 2005, 8,435 en 2022 (máximo) y 8,241 en 2024. |
| 9 | 23 atributos numéricos sin valores inválidos; fee_cleaned tiene 66,066 valores válidos y 75,472 ausentes; valor de mercado entre 0.01 y 180. |
| 10 | Ligas receptoras por movimientos: Serie A (9,147), Championship (7,599), Premier League (6,383). |
| 11 | 2,031 cadenas distintas de nacionalidad (incluyen combinaciones, no son 2,031 países). Entre las cadenas individuales: Brazil (1,991), Italy (1,879), Spain (1,855) jugadores. |
| 12–13 | Cero filas completas duplicadas y cero identificadores de jugador con nombres distintos. |
| 14, 19 | 938 clubes con varios nombres; el club 5545 tiene ocho variantes. |
| 15 | 75,472 importes desconocidos (53.32%), 40,987 ceros (28.96%) y 25,079 distintos de cero (17.72%). |
| 16 | Fechas de nacimiento entre 1963-07-21 y 2008-02-29. |
| 17–18 | Cero conflictos de liga→nombre/país y posición→rol. |
| 20 | Cero discrepancias en los nueve deltas a tolerancia 10⁻⁶. |
| 21 | 29,817 grupos club–ventana; 11,018 con más de una observación, máximo dos. |
| 22 | Ejemplos de nacionalidad múltiple: Argentina, Italy (336 jugadores); Brazil, Italy (274). |
| 23 | Entre importes desconocidos: loan transfer (30,201) y ? (12,969), además de finales de préstamo. |
| 24 | Añadir el lado o cambiar a temporada no elimina los conflictos de estadísticas; ventana + lado presenta 17,760 grupos con variantes. |
| 25 | Cero conflictos por jugador para URL, posición, rol, club actual y último club en el corte observado. |
| 26 | Cero conflictos por ventana para año, período, temporada y temporada ajustada. |

**Implicaciones:** los alias se separan de los clubes; las estadísticas se conservan como observaciones y no como una única fila por club–ventana; las nacionalidades se descomponen en una relación puente; los importes desconocidos permanecen NULL; los deltas se reconstruyen, evitando almacenar redundancias. Las regularidades observadas no constituyen automáticamente dependencias válidas para toda instancia futura.

### 14. Evidencia de validación posterior a la migración

El [informe de auditoría](docs/auditoria_final_bd.txt) contiene las 14 consultas de `12_validacion_final.sql`. Se ejecutaron en transacciones individuales de lectura, sin escrituras concurrentes reportadas; no se afirma una única instantánea común.

| Comprobación | Resultado |
|---|---:|
| Transferencias reconstruidas / claves únicas / atributos | 141,538 / 141,538 / 48 |
| Cardinalidad de lados, inconsistencias de club y ventana | 0 / 0 / 0 |
| Claves originales perdidas / adicionales | 0 / 0 |
| Filas escalares no reconstruidas / espurias | 0 / 0 |
| Jugadores sin nacionalidad | 0 |
| Pares jugador–nacionalidad originales / reconstruidos | 52,549 / 52,549 |
| Nacionalidades perdidas / adicionales | 0 / 0 |
| Discrepancias de los nueve deltas / error máximo | 0 / 10⁻¹³ |
| Discrepancias de categoría | 0 |
| Ventanas | 40 |
| Claves canónicas inválidas / grupos naturales duplicados | 0 / 0 |

Cada delta se comparó en las 141,538 transferencias. La igualdad de nacionalidades se interpreta como igualdad de conjuntos, no del texto original ni de su orden. La verificación empírica respalda el modelo final, pero no sustituye la demostración formal de 4NF bajo sus contratos. La replicación integral en una base vacía y la prueba del ciclo CRUD específico de transferencia quedan sin certificar.

<!-- RESULTADOS_GENERADOS_INICIO -->
### Resultados obtenidos

Extractos de hasta cinco filas por consulta. [Resultados completos](docs/resultados.md).

#### A1. Evolución anual y cobertura de importes

| anio | fichajes | importes_conocidos | cobertura_pct | gasto_conocido_millones | media_conocida_millones | cambio_anual_millones |
| --- | --- | --- | --- | --- | --- | --- |
| 2005 | 3862 | 2089 | 54.09 | 1469.05 | 0.70 | ND |
| 2006 | 4495 | 2393 | 53.24 | 1851.88 | 0.77 | 382.83 |
| 2007 | 5136 | 2598 | 50.58 | 2905.80 | 1.12 | 1053.92 |
| 2008 | 5765 | 2797 | 48.52 | 2844.39 | 1.02 | -61.42 |
| 2009 | 6094 | 2871 | 47.11 | 2641.94 | 0.92 | -202.45 |

El año con más movimientos fue 2022, con 8435 fichajes registrados. La cobertura de importes debe considerarse al comparar gasto.

#### A2. Flujos internacionales por número de movimientos

| origen | destino | fichajes | importes_conocidos | gasto_conocido_millones | rango |
| --- | --- | --- | --- | --- | --- |
| Scotland | England | 916 | 393 | 358.28 | 1 |
| England | Scotland | 870 | 399 | 122.27 | 2 |
| Spain | England | 587 | 287 | 3104.93 | 3 |
| England | Spain | 567 | 252 | 1814.61 | 4 |
| France | England | 556 | 325 | 3083.77 | 5 |

El flujo internacional más frecuente fue Scotland → England, con 916 movimientos.

#### A3. Balance por liga con importes conocidos

| liga | pais | entradas | salidas | entradas_con_importe | salidas_con_importe | ingresos_conocidos | gastos_conocidos | saldo_conocido | rango |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Liga Nos | Portugal | 3707 | 3784 | 1538 | 1790 | 5059.90 | 2039.38 | 3020.52 | 1 |
| Eredivisie | Netherlands | 3955 | 4185 | 1802 | 2164 | 3704.22 | 1591.22 | 2113.00 | 2 |
| Championship | England | 7599 | 7783 | 2786 | 2944 | 4772.90 | 2857.28 | 1915.62 | 3 |
| Campeonato Brasileiro Serie A | Brazil | 4552 | 4636 | 1719 | 1742 | 3510.75 | 1599.64 | 1911.11 | 4 |
| Jupiler Pro League | Belgium | 3391 | 3440 | 1498 | 1516 | 2562.26 | 1340.54 | 1221.72 | 5 |

El mayor saldo conocido de la tabla fue el de Liga Nos (3020.52 millones). No es un balance financiero completo.

#### A4. Prima por edad y rol

| edad | rol | fichajes | prima_media_millones | ratio_mediano | rango_edad |
| --- | --- | --- | --- | --- | --- |
| 16-20 | Goalkeeper | 103 | 0.702 | 1.333 | 1 |
| 16-20 | Defender | 804 | 1.166 | 1.332 | 2 |
| 16-20 | Attacker | 1107 | 1.526 | 1.250 | 3 |
| 16-20 | Midfielder | 920 | 0.802 | 1.250 | 3 |
| 21-24 | Attacker | 3756 | 0.023 | 0.875 | 1 |

El ratio mediano compara importe y valoración solo en eventos positivos; no generaliza a cesiones ni importes desconocidos.

#### A5. Concentración de gasto por liga receptora

| liga | pais | gasto_millones | conocidos | porcentaje | acumulado_pct |
| --- | --- | --- | --- | --- | --- |
| Premier League | England | 27615.89 | 2749 | 29.94 | 29.94 |
| Serie A | Italy | 14452.50 | 3667 | 15.67 | 45.61 |
| Primera Division | Spain | 10478.19 | 2338 | 11.36 | 56.97 |
| Ligue 1 | France | 8773.41 | 2214 | 9.51 | 66.49 |
| 1 Bundesliga | Germany | 8519.89 | 2478 | 9.24 | 75.73 |

La primera liga por gasto conocido fue Premier League, con una participación de 29.94% del total conocido.

#### A6. Tipos de movimiento por ventana

| anio | periodo | categoria_fee | movimientos | importes_conocidos | porcentaje_ventana |
| --- | --- | --- | --- | --- | --- |
| 2005 | Summer | Fichaje libre reportado | 1056 | 1056 | 39.64 |
| 2005 | Summer | Fin de préstamo | 499 | 0 | 18.73 |
| 2005 | Summer | Importe registrado | 432 | 432 | 16.22 |
| 2005 | Summer | Préstamo | 406 | 32 | 15.24 |
| 2005 | Summer | Sin importe conocido | 271 | 0 | 10.17 |

Las categorías son inferencias del texto y no sustituyen la clasificación contractual oficial.
<!-- RESULTADOS_GENERADOS_FIN -->
