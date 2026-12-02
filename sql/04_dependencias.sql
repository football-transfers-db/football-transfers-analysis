WITH clubes AS (
    SELECT
        source_club_id AS club_id,
        source_league_id AS liga_id,
        source_club AS nombre,
        timestamp AS ventana,
        adjusted_season AS temporada,
        source_club_n_players AS jugadores,
        source_club_foreigners AS extranjeros,
        source_club_avg_age AS edad_promedio,
        source_club_avg_mv AS valor_promedio,
        source_club_tot_mv AS valor_total
    FROM staging.transferencias_limpias
    UNION ALL
    SELECT
        target_club_id,
        target_league_id,
        target_club,
        timestamp,
        adjusted_season,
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
        complemento1,
        complemento2,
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
            ('Ventana + liga',
                ventana, liga_id, ''),
            ('Ventana + nombre',
                ventana, nombre, ''),
            ('Ventana + liga + nombre',
                ventana, liga_id, nombre),
            ('Temporada ajustada + liga',
                temporada, liga_id, ''),
            ('Temporada ajustada + liga + nombre',
                temporada, liga_id, nombre)
    ) AS v(criterio, periodo, complemento1, complemento2)
    GROUP BY
        criterio, club_id, periodo,
        complemento1, complemento2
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



WITH nacionalidades_expandidas AS (
    SELECT DISTINCT
        player_id,
        transfer_key,
        TRIM(nacionalidad) AS nacionalidad
    FROM staging.transferencias_limpias
    CROSS JOIN LATERAL
        UNNEST(STRING_TO_ARRAY(nationality, ','))
        AS n(nacionalidad)
),
jugadores AS (
    SELECT
        player_id,
        COUNT(DISTINCT nacionalidad) AS nacionalidades,
        COUNT(DISTINCT transfer_key) AS transferencias,
        COUNT(*) AS combinaciones_reales
    FROM nacionalidades_expandidas
    GROUP BY player_id
)
SELECT
    COUNT(*) AS jugadores,
    COUNT(*) FILTER (
        WHERE nacionalidades > 1
    ) AS jugadores_multinacionales,
    SUM(nacionalidades) AS relaciones_jugador_nacionalidad,
    COUNT(*) FILTER (
        WHERE combinaciones_reales <>
              nacionalidades * transferencias
    ) AS conflictos_multivaluados
FROM jugadores;