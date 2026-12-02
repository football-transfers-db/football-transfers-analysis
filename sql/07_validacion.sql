-- ============================================================
-- PROYECTO FINAL DE BASES DE DATOS - ITAM
-- Mercado internacional de fichajes de fútbol (2005-2024)
-- 07_validacion.sql
--
-- Objetivo:
-- Verificar la integridad del modelo normalizado y comprobar
-- la reconstrucción de los datos sin pérdida de información.
-- ============================================================

-- 1. Validación de cardinalidad origen-destino

SELECT
    t.transfer_key,
    COUNT(tc.transfer_key) AS total_lados,
    COUNT(*) FILTER (
        WHERE tc.lado = 'origen'
    ) AS origenes,
    COUNT(*) FILTER (
        WHERE tc.lado = 'destino'
    ) AS destinos
FROM futbol.transferencia t
LEFT JOIN futbol.transferencia_club tc
    ON t.transfer_key = tc.transfer_key
GROUP BY t.transfer_key
HAVING COUNT(tc.transfer_key) <> 2
    OR COUNT(*) FILTER (
        WHERE tc.lado = 'origen'
    ) <> 1
    OR COUNT(*) FILTER (
        WHERE tc.lado = 'destino'
    ) <> 1;



-- 2. Consistencia entre alias y observación del club

SELECT
    tc.transfer_key,
    tc.lado,
    ca.alias_id,
    ca.club_id AS club_del_alias,
    oc.observacion_id,
    oc.club_id AS club_de_la_observacion
FROM futbol.transferencia_club tc
JOIN futbol.club_alias ca
    ON tc.alias_id = ca.alias_id
JOIN futbol.observacion_club oc
    ON tc.observacion_id = oc.observacion_id
WHERE ca.club_id IS DISTINCT FROM oc.club_id;



-- 3. Consistencia temporal de las observaciones

SELECT
    t.transfer_key,
    tc.lado,
    t.ventana_id AS ventana_transferencia,
    oc.ventana_id AS ventana_observacion
FROM futbol.transferencia t
JOIN futbol.transferencia_club tc
    ON t.transfer_key = tc.transfer_key
JOIN futbol.observacion_club oc
    ON tc.observacion_id = oc.observacion_id
WHERE t.ventana_id IS DISTINCT FROM oc.ventana_id;



-- 4. Conservación de las claves originales

WITH perdidas AS (
    SELECT transfer_key
    FROM staging.transferencias_limpias
    EXCEPT ALL
    SELECT transfer_key
    FROM futbol.transferencia
),
adicionales AS (
    SELECT transfer_key
    FROM futbol.transferencia
    EXCEPT ALL
    SELECT transfer_key
    FROM staging.transferencias_limpias
)
SELECT
    (SELECT COUNT(*) FROM perdidas) AS transferencias_perdidas,
    (SELECT COUNT(*) FROM adicionales) AS transferencias_adicionales;



-- 5. Jugadores sin nacionalidad asociada

SELECT
    j.jugador_id,
    j.nombre
FROM futbol.jugador j
WHERE NOT EXISTS (
    SELECT 1
    FROM futbol.jugador_nacionalidad jn
    WHERE jn.jugador_id = j.jugador_id
);




-- 6. Reconstrucción de los atributos originales

CREATE OR REPLACE VIEW futbol.v_transferencias_reconstruidas AS
WITH nacionalidades AS (
    SELECT
        jugador_id,
        STRING_AGG(
            nacionalidad, ', ' ORDER BY nacionalidad
        ) AS nationality
    FROM futbol.jugador_nacionalidad
    GROUP BY jugador_id
)
SELECT
    -- Información del jugador
    j.nombre AS player_name,
    j.nombre_url AS player_url_name,
    j.jugador_id AS player_id,
    j.fecha_nacimiento AS date_of_birth,
    t.edad AS age,
    n.nationality,
    p.rol AS role,
    j.posicion AS position,
    -- Club de origen
    lo.pais AS source_country,
    lo.nombre AS source_league,
    lo.liga_id AS source_league_id,
    ao.nombre AS source_club,
    ao.club_id AS source_club_id,
    oo.jugadores AS source_club_n_players,
    oo.extranjeros AS source_club_foreigners,
    oo.edad_promedio AS source_club_avg_age,
    oo.valor_promedio AS source_club_avg_mv,
    oo.valor_total AS source_club_tot_mv,
    -- Club de destino
    ld.pais AS target_country,
    ld.nombre AS target_league,
    ld.liga_id AS target_league_id,
    ad.nombre AS target_club,
    ad.club_id AS target_club_id,
    od.jugadores AS target_club_n_players,
    od.extranjeros AS target_club_foreigners,
    od.edad_promedio AS target_club_avg_age,
    od.valor_promedio AS target_club_avg_mv,
    od.valor_total AS target_club_tot_mv,
    -- Información temporal
    v.periodo AS transfer_period,
    v.anio AS year,
    v.ventana_id AS timestamp,
    v.temporada AS season,
    v.temporada_ajustada AS adjusted_season,
    -- Información económica
    t.valor_mercado AS market_value,
    t.fee_texto AS fee,
    t.importe AS fee_cleaned,
    -- Información adicional
    j.club_actual AS current_club,
    j.ultimo_club AS last_club,
    t.transfer_key
FROM futbol.transferencia t
JOIN futbol.jugador j
    ON t.jugador_id = j.jugador_id
JOIN futbol.posicion p
    ON j.posicion = p.nombre
LEFT JOIN nacionalidades n
    ON j.jugador_id = n.jugador_id
JOIN futbol.ventana_transferencia v
    ON t.ventana_id = v.ventana_id
-- Relaciones de origen
JOIN futbol.transferencia_club tco
    ON t.transfer_key = tco.transfer_key
    AND tco.lado = 'origen'
JOIN futbol.club_alias ao
    ON tco.alias_id = ao.alias_id
JOIN futbol.liga lo
    ON tco.liga_id = lo.liga_id
JOIN futbol.observacion_club oo
    ON tco.observacion_id = oo.observacion_id
-- Relaciones de destino
JOIN futbol.transferencia_club tcd
    ON t.transfer_key = tcd.transfer_key
    AND tcd.lado = 'destino'
JOIN futbol.club_alias ad
    ON tcd.alias_id = ad.alias_id
JOIN futbol.liga ld
    ON tcd.liga_id = ld.liga_id
JOIN futbol.observacion_club od
    ON tcd.observacion_id = od.observacion_id;



-- 10. Comparación bidireccional de atributos
WITH original AS (
    SELECT TO_JSONB(t) - 'nationality' - 'categoria_fee' AS datos
    FROM staging.transferencias_limpias t
),
reconstruida AS (
    SELECT TO_JSONB(t) - 'nationality' AS datos
    FROM futbol.v_transferencias_reconstruidas t
),
perdidas AS (
    SELECT datos FROM original
    EXCEPT ALL
    SELECT datos FROM reconstruida
),
adicionales AS (
    SELECT datos FROM reconstruida
    EXCEPT ALL
    SELECT datos FROM original
)
SELECT
    (SELECT COUNT(*) FROM perdidas) AS filas_no_reconstruidas,
    (SELECT COUNT(*) FROM adicionales) AS filas_espurias;



-- 11. Conservación de nacionalidades
WITH original AS (
    SELECT DISTINCT
        t.player_id AS jugador_id,
        TRIM(n.nacionalidad) AS nacionalidad
    FROM staging.transferencias_limpias t
    CROSS JOIN LATERAL UNNEST(
        STRING_TO_ARRAY(t.nationality, ',')
    ) AS n(nacionalidad)
),
reconstruida AS (
    SELECT jugador_id, nacionalidad
    FROM futbol.jugador_nacionalidad
),
perdidas AS (
    SELECT * FROM original
    EXCEPT ALL
    SELECT * FROM reconstruida
),
adicionales AS (
    SELECT * FROM reconstruida
    EXCEPT ALL
    SELECT * FROM original
)
SELECT
    (SELECT COUNT(*) FROM original) AS pares_originales,
    (SELECT COUNT(*) FROM reconstruida) AS pares_reconstruidos,
    (SELECT COUNT(*) FROM perdidas) AS nacionalidades_perdidas,
    (SELECT COUNT(*) FROM adicionales) AS nacionalidades_adicionales;


-- 12. Reconstrucción de atributos derivados
CREATE OR REPLACE VIEW futbol.v_transferencias_completas AS
SELECT
    t.*,
    target_club_n_players - source_club_n_players AS delta_n_players,
    target_club_foreigners - source_club_foreigners AS delta_foreigners,
    target_club_avg_age - source_club_avg_age AS delta_avg_age,
    target_club_avg_mv - source_club_avg_mv AS delta_avg_mv,
    target_club_tot_mv - source_club_tot_mv AS delta_tot_mv,
    age - source_club_avg_age AS delta_source_avg_age,
    age - target_club_avg_age AS delta_target_avg_age,
    market_value - source_club_avg_mv AS delta_source_avg_mv,
    market_value - target_club_avg_mv AS delta_target_avg_mv
FROM futbol.v_transferencias_reconstruidas t;



-- 13. Validación de atributos derivados
SELECT
    d.atributo,
    COUNT(*) AS registros_comparados,
    COUNT(*) FILTER (
        WHERE (d.original IS NULL) <> (d.reconstruido IS NULL)
           OR ABS(d.original - d.reconstruido) > 0.000001
    ) AS discrepancias,
    MAX(ABS(d.original - d.reconstruido)) AS error_maximo
FROM staging.transferencias_raw r
JOIN futbol.v_transferencias_completas t
    ON TRIM(r.transfer_key) = t.transfer_key
CROSS JOIN LATERAL (
    VALUES
    ('delta_n_players', NULLIF(TRIM(r.delta_n_players), '')::NUMERIC, t.delta_n_players),
    ('delta_foreigners', NULLIF(TRIM(r.delta_foreigners), '')::NUMERIC, t.delta_foreigners),
    ('delta_avg_age', NULLIF(TRIM(r.delta_avg_age), '')::NUMERIC, t.delta_avg_age),
    ('delta_avg_mv', NULLIF(TRIM(r.delta_avg_mv), '')::NUMERIC, t.delta_avg_mv),
    ('delta_tot_mv', NULLIF(TRIM(r.delta_tot_mv), '')::NUMERIC, t.delta_tot_mv),
    ('delta_source_avg_age', NULLIF(TRIM(r.delta_source_avg_age), '')::NUMERIC, t.delta_source_avg_age),
    ('delta_target_avg_age', NULLIF(TRIM(r.delta_target_avg_age), '')::NUMERIC, t.delta_target_avg_age),
    ('delta_source_avg_mv', NULLIF(TRIM(r.delta_source_avg_mv), '')::NUMERIC, t.delta_source_avg_mv),
    ('delta_target_avg_mv', NULLIF(TRIM(r.delta_target_avg_mv), '')::NUMERIC, t.delta_target_avg_mv)
) AS d(atributo, original, reconstruido)
GROUP BY d.atributo
ORDER BY d.atributo;



-- 14. Dimensiones de la reconstrucción completa
SELECT
    COUNT(*) AS total_transferencias,
    COUNT(DISTINCT transfer_key) AS claves_unicas,
    (SELECT COUNT(*)
     FROM information_schema.columns
     WHERE table_schema = 'futbol'
     AND table_name = 'v_transferencias_completas') AS atributos
FROM futbol.v_transferencias_completas;



-- 15. Reconstrucción de la categoría de transferencia
CREATE OR REPLACE VIEW futbol.v_transferencias_final AS
SELECT t.*,
    CASE
        WHEN TRIM(fee) ILIKE 'End of loan%' THEN 'Fin de préstamo'
        WHEN TRIM(fee) ILIKE 'loan transfer%' OR TRIM(fee) ILIKE 'loan fee%' THEN 'Préstamo'
        WHEN TRIM(fee) ILIKE 'free transfer' THEN 'Fichaje libre reportado'
        WHEN fee_cleaned IS NULL THEN 'Sin importe conocido'
        WHEN fee_cleaned = 0 THEN 'Importe cero'
        ELSE 'Importe registrado'
    END AS categoria_fee
FROM futbol.v_transferencias_completas t;



-- 16. Validación de la clasificación reconstruida
SELECT COUNT(*) AS discrepancias
FROM staging.transferencias_limpias s
JOIN futbol.v_transferencias_final f ON s.transfer_key = f.transfer_key
WHERE s.categoria_fee IS DISTINCT FROM f.categoria_fee;



-- 17. Distribución de categorías
SELECT categoria_fee, COUNT(*) AS total
FROM futbol.v_transferencias_final
GROUP BY categoria_fee
ORDER BY total DESC;