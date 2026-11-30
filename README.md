# Análisis del mercado internacional de fichajes de fútbol (2005-2024)

## Proyecto final de Bases de Datos | ITAM

### 1. Descripción del proyecto

Este proyecto tiene como finalidad diseñar, implementar y analizar una base de datos relacional sobre el mercado internacional de transferencias de futbolistas profesionales entre 2005 y 2024.

Mediante PostgreSQL, se realizará la limpieza, transformación y normalización de los datos hasta la cuarta forma normal (4NF). Posteriormente, se desarrollarán consultas SQL avanzadas y una API REST utilizando FastAPI.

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
| player_id | Identificador del jugador | BIGINT |
| date_of_birth | Fecha de nacimiento | DATE |
| age | Edad al momento del fichaje | INTEGER |
| nationality | Nacionalidades del jugador | TEXT |
| role | Categoría general de posición | TEXT |
| position | Posición específica | TEXT |
| market_value | Valor de mercado en millones de euros | NUMERIC |
| current_club | Club registrado a febrero de 2025 o estado de retiro | TEXT |
| last_club | Último club registrado según el corte del autor | TEXT |

#### Atributos de los clubes

Los siguientes diez atributos aparecen tanto para el club de origen (prefijo `source_`) como para el club de destino (prefijo `target_`), gener
