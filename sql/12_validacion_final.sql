-- Auditoría de solo lectura. Ejecutar sin escrituras concurrentes; opcionalmente
-- envolver en una transacción REPEATABLE READ READ ONLY desde una sesión nueva.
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
SELECT count(*) AS ventanas FROM futbol.ventana_transferencia;
SELECT count(*) AS claves_invalidas FROM futbol.v_transferencias_final
WHERE transfer_key IS DISTINCT FROM player_id||'_'||timestamp||'_'||source_club_id||'_'||target_club_id;
SELECT count(*) AS grupos_duplicados FROM (
    SELECT player_id,timestamp,source_club_id,target_club_id
    FROM futbol.v_transferencias_final GROUP BY 1,2,3,4 HAVING count(*)>1
) q;
