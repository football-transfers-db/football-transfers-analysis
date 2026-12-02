SELECT COUNT(*) AS registros
FROM staging.transferencias_raw;


SELECT COUNT(*) AS atributos
FROM information_schema.columns
WHERE table_schema = 'staging'
  AND table_name = 'transferencias_raw';



  SELECT
    atributo,
    COUNT(DISTINCT NULLIF(TRIM(valor), '')) AS valores_distintos,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM(valor), '') IS NULL
    ) AS valores_ausentes
FROM staging.transferencias_raw AS t
CROSS JOIN LATERAL
    jsonb_each_text(TO_JSONB(t)) AS j(atributo, valor)
GROUP BY atributo
ORDER BY valores_distintos DESC;


SELECT transfer_key, COUNT(*) AS repeticiones
FROM staging.transferencias_raw
GROUP BY transfer_key
HAVING COUNT(*) > 1;


SELECT
    MIN(year::INTEGER) AS primer_anio,
    MAX(year::INTEGER) AS ultimo_anio,
    COUNT(DISTINCT timestamp) AS ventanas
FROM staging.transferencias_raw;


SELECT
    MIN(age::INTEGER) AS edad_minima,
    MAX(age::INTEGER) AS edad_maxima,
    ROUND(AVG(age::NUMERIC), 2) AS edad_promedio,
    MIN(NULLIF(TRIM(fee_cleaned), '')::NUMERIC) AS fichaje_minimo,
    MAX(NULLIF(TRIM(fee_cleaned), '')::NUMERIC) AS fichaje_maximo,
    ROUND(
        AVG(NULLIF(TRIM(fee_cleaned), '')::NUMERIC), 2
    ) AS fichaje_promedio
FROM staging.transferencias_raw;


SELECT
    role,
    position,
    COUNT(*) AS transferencias
FROM staging.transferencias_raw
GROUP BY role, position
ORDER BY transferencias DESC;


SELECT
    year::INTEGER AS anio,
    COUNT(*) AS transferencias
FROM staging.transferencias_raw
GROUP BY year::INTEGER
ORDER BY anio;


WITH datos AS (
    SELECT
        atributo,
        NULLIF(TRIM(valor), '') AS valor
    FROM staging.transferencias_raw AS t
    CROSS JOIN LATERAL
        jsonb_each_text(TO_JSONB(t)) AS j(atributo, valor)
    WHERE atributo IN (
        'age', 'year', 'market_value', 'fee_cleaned',
        'source_club_n_players',
        'source_club_foreigners',
        'source_club_avg_age',
        'source_club_avg_mv',
        'source_club_tot_mv',
        'target_club_n_players',
        'target_club_foreigners',
        'target_club_avg_age',
        'target_club_avg_mv',
        'target_club_tot_mv'
    )
    OR atributo LIKE 'delta_%'
),
numericos AS (
    SELECT
        atributo,
        valor,
        CASE
            WHEN valor ~ '^[+-]?[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$'
            THEN valor::NUMERIC
        END AS numero
    FROM datos
)
SELECT
    atributo,
    COUNT(numero) AS datos_validos,
    COUNT(*) FILTER (WHERE valor IS NULL) AS ausentes,
    COUNT(*) FILTER (
        WHERE valor IS NOT NULL AND numero IS NULL
    ) AS invalidos,
    MIN(numero) AS minimo,
    MAX(numero) AS maximo,
    ROUND(AVG(numero), 4) AS promedio
FROM numericos
GROUP BY atributo
ORDER BY atributo;


SELECT
    target_country AS pais,
    target_league AS liga,
    COUNT(*) AS transferencias
FROM staging.transferencias_raw
GROUP BY target_country, target_league
ORDER BY transferencias DESC;


SELECT
    nationality,
    COUNT(DISTINCT player_id) AS jugadores
FROM staging.transferencias_raw
GROUP BY nationality
ORDER BY jugadores DESC;


SELECT
    TO_JSONB(t) AS registro,
    COUNT(*) AS repeticiones
FROM staging.transferencias_raw AS t
GROUP BY TO_JSONB(t)
HAVING COUNT(*) > 1;


SELECT
    player_id,
    COUNT(DISTINCT player_name) AS nombres_distintos,
    STRING_AGG(DISTINCT player_name, ' | ') AS nombres
FROM staging.transferencias_raw
GROUP BY player_id
HAVING COUNT(DISTINCT player_name) > 1;



WITH clubes AS (
    SELECT
        source_club_id AS club_id,
        source_club AS nombre
    FROM staging.transferencias_raw
    UNION ALL
    SELECT
        target_club_id,
        target_club
    FROM staging.transferencias_raw
)
SELECT
    club_id,
    COUNT(DISTINCT nombre) AS nombres_distintos,
    STRING_AGG(DISTINCT nombre, ' | ') AS nombres
FROM clubes
GROUP BY club_id
HAVING COUNT(DISTINCT nombre) > 1
ORDER BY nombres_distintos DESC;



SELECT
    CASE
        WHEN NULLIF(TRIM(fee_cleaned), '') IS NULL
            THEN 'Importe desconocido'
        WHEN fee_cleaned::NUMERIC = 0
            THEN 'Importe cero'
        ELSE 'Importe distinto de cero'
    END AS categoria,
    COUNT(*) AS total,
    ROUND(
        COUNT(*) * 100.0 /
        SUM(COUNT(*)) OVER (), 2
    ) AS porcentaje
FROM staging.transferencias_raw
GROUP BY categoria
ORDER BY total DESC;


SELECT
    MIN(date_of_birth::DATE) AS fecha_minima,
    MAX(date_of_birth::DATE) AS fecha_maxima
FROM staging.transferencias_raw;


WITH ligas AS (
    SELECT
        source_league_id AS liga_id,
        source_league AS liga,
        source_country AS pais
    FROM staging.transferencias_raw
    UNION ALL
    SELECT
        target_league_id,
        target_league,
        target_country
    FROM staging.transferencias_raw
)
SELECT liga_id
FROM ligas
GROUP BY liga_id
HAVING COUNT(DISTINCT liga) > 1
    OR COUNT(DISTINCT pais) > 1;


SELECT
    position,
    COUNT(DISTINCT role) AS roles_distintos
FROM staging.transferencias_raw
GROUP BY position
HAVING COUNT(DISTINCT role) > 1;


WITH clubes AS (
    SELECT source_club_id AS club_id,
           source_club AS nombre
    FROM staging.transferencias_raw
    UNION ALL
    SELECT target_club_id, target_club
    FROM staging.transferencias_raw
)
SELECT COUNT(*) AS clubes_con_alias
FROM (
    SELECT club_id
    FROM clubes
    GROUP BY club_id
    HAVING COUNT(DISTINCT nombre) > 1
) AS inconsistencias;



SELECT
    atributo,
    COUNT(*) FILTER (
        WHERE ABS(original - calculado) > 0.000001
    ) AS discrepancias
FROM staging.transferencias_raw AS t
CROSS JOIN LATERAL (
    VALUES
    (
        'delta_n_players',
        delta_n_players::NUMERIC,
        target_club_n_players::NUMERIC
        - source_club_n_players::NUMERIC
    ),
    (
        'delta_foreigners',
        delta_foreigners::NUMERIC,
        target_club_foreigners::NUMERIC
        - source_club_foreigners::NUMERIC
    ),
    (
        'delta_avg_age',
        delta_avg_age::NUMERIC,
        target_club_avg_age::NUMERIC
        - source_club_avg_age::NUMERIC
    ),
    (
        'delta_avg_mv',
        delta_avg_mv::NUMERIC,
        target_club_avg_mv::NUMERIC
        - source_club_avg_mv::NUMERIC
    ),
    (
        'delta_tot_mv',
        delta_tot_mv::NUMERIC,
        target_club_tot_mv::NUMERIC
        - source_club_tot_mv::NUMERIC
    ),
    (
        'delta_source_avg_age',
        delta_source_avg_age::NUMERIC,
        age::NUMERIC - source_club_avg_age::NUMERIC
    ),
    (
        'delta_target_avg_age',
        delta_target_avg_age::NUMERIC,
        age::NUMERIC - target_club_avg_age::NUMERIC
    ),
    (
        'delta_source_avg_mv',
        delta_source_avg_mv::NUMERIC,
        market_value::NUMERIC
        - source_club_avg_mv::NUMERIC
    ),
    (
        'delta_target_avg_mv',
        delta_target_avg_mv::NUMERIC,
        market_value::NUMERIC
        - target_club_avg_mv::NUMERIC
    )
) AS v(atributo, original, calculado)
GROUP BY atributo
ORDER BY atributo;


WITH clubes AS (
    SELECT
        source_club_id AS club_id,
        timestamp AS ventana,
        source_club_n_players::NUMERIC::INTEGER AS jugadores,
        source_club_foreigners::NUMERIC::INTEGER AS extranjeros,
        source_club_avg_age::NUMERIC AS edad_promedio,
        source_club_avg_mv::NUMERIC AS valor_promedio,
        source_club_tot_mv::NUMERIC AS valor_total
    FROM staging.transferencias_raw
    UNION ALL
    SELECT
        target_club_id,
        timestamp,
        target_club_n_players::NUMERIC::INTEGER,
        target_club_foreigners::NUMERIC::INTEGER,
        target_club_avg_age::NUMERIC,
        target_club_avg_mv::NUMERIC,
        target_club_tot_mv::NUMERIC
    FROM staging.transferencias_raw
),
variantes AS (
    SELECT
        club_id,
        ventana,
        COUNT(DISTINCT (
            jugadores,
            extranjeros,
            edad_promedio,
            valor_promedio,
            valor_total
        )) AS observaciones
    FROM clubes
    GROUP BY club_id, ventana
)
SELECT
    COUNT(*) AS total_combinaciones,
    COUNT(*) FILTER (
        WHERE observaciones > 1
    ) AS combinaciones_con_variantes,
    MAX(observaciones) AS maximo_variantes
FROM variantes;



SELECT
    nationality,
    COUNT(DISTINCT player_id) AS jugadores
FROM staging.transferencias_raw
WHERE nationality ~ '[,;/|]'
GROUP BY nationality
ORDER BY jugadores DESC
LIMIT 20;


SELECT
    fee,
    COUNT(*) AS transferencias
FROM staging.transferencias_raw
WHERE NULLIF(TRIM(fee_cleaned), '') IS NULL
GROUP BY fee
ORDER BY transferencias DESC
LIMIT 30;



-- Consulta 24. Granularidad de estadísticas de clubes

WITH clubes AS (
    SELECT
        source_club_id AS club_id,
        timestamp AS ventana,
        season,
        adjusted_season,
        'origen' AS lado,
        source_club_n_players AS jugadores,
        source_club_foreigners AS extranjeros,
        source_club_avg_age AS edad_promedio,
        source_club_avg_mv AS valor_promedio,
        source_club_tot_mv AS valor_total
    FROM staging.transferencias_limpias
    UNION ALL
    SELECT
        target_club_id,
        timestamp,
        season,
        adjusted_season,
        'destino',
        target_club_n_players,
        target_club_foreigners,
        target_club_avg_age,
        target_club_avg_mv,
        target_club_tot_mv
    FROM staging.transferencias_limpias
),
variantes AS (
    SELECT
        criterio,
        club_id,
        periodo,
        complemento,
        COUNT(DISTINCT (
            jugadores,
            extranjeros,
            edad_promedio,
            valor_promedio,
            valor_total
        )) AS observaciones
    FROM clubes
    CROSS JOIN LATERAL (
        VALUES
            ('Ventana', ventana, ''),
            ('Ventana + lado', ventana, lado),
            ('Temporada', season, ''),
            ('Temporada ajustada', adjusted_season, ''),
            ('Ventana + temporada ajustada',
                ventana, adjusted_season),
            ('Temporada ajustada + lado',
                adjusted_season, lado)
    ) AS v(criterio, periodo, complemento)
    GROUP BY criterio, club_id, periodo, complemento
)
SELECT
    criterio,
    COUNT(*) AS combinaciones,
    COUNT(*) FILTER (
        WHERE observaciones > 1
    ) AS conflictos,
    MAX(observaciones) AS maximo_variantes
FROM variantes
GROUP BY criterio
ORDER BY conflictos, combinaciones;


-- Consulta 25. Dependencias adicionales del jugador

WITH variantes AS (
    SELECT
        player_id,
        COUNT(DISTINCT player_url_name) AS urls,
        COUNT(DISTINCT position) AS posiciones,
        COUNT(DISTINCT role) AS roles,
        COUNT(DISTINCT current_club) AS clubes_actuales,
        COUNT(DISTINCT last_club) AS ultimos_clubes
    FROM staging.transferencias_limpias
    GROUP BY player_id
)
SELECT
    COUNT(*) FILTER (WHERE urls > 1)
        AS conflictos_url,
    COUNT(*) FILTER (WHERE posiciones > 1)
        AS conflictos_posicion,
    COUNT(*) FILTER (WHERE roles > 1)
        AS conflictos_rol,
    COUNT(*) FILTER (WHERE clubes_actuales > 1)
        AS conflictos_club_actual,
    COUNT(*) FILTER (WHERE ultimos_clubes > 1)
        AS conflictos_ultimo_club
FROM variantes;


-- Consulta 26. Dependencias de la ventana

SELECT
    timestamp AS ventana,
    COUNT(DISTINCT year) AS anios,
    COUNT(DISTINCT transfer_period) AS periodos,
    COUNT(DISTINCT season) AS temporadas,
    COUNT(DISTINCT adjusted_season)
        AS temporadas_ajustadas
FROM staging.transferencias_limpias
GROUP BY timestamp
HAVING COUNT(DISTINCT year) > 1
    OR COUNT(DISTINCT transfer_period) > 1
    OR COUNT(DISTINCT season) > 1
    OR COUNT(DISTINCT adjusted_season) > 1;


    