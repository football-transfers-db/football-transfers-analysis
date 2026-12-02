-- Proyecto: Football Transfers Analysis
-- Script: 06_carga_normalizada.sql
-- Objetivo: Poblar las tablas del modelo relacional

BEGIN;

-- Comprobar que las conversiones a enteros
-- no hayan redondeado valores fraccionarios.

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM staging.transferencias_raw
        CROSS JOIN LATERAL (
            VALUES
                (age),
                (year),
                (source_club_n_players),
                (source_club_foreigners),
                (target_club_n_players),
                (target_club_foreigners)
        ) AS v(valor)
        WHERE valor::NUMERIC <> TRUNC(valor::NUMERIC)
    ) THEN
        RAISE EXCEPTION 'Existen valores fraccionarios';
    END IF;
END;
$$;

-- Preparación: unificar clubes de origen y destino

CREATE TEMP TABLE carga_clubes ON COMMIT DROP AS
SELECT
    transfer_key,
    'origen' AS lado,
    source_club_id AS club_id,
    source_club AS nombre,
    source_league_id AS liga_id,
    source_league AS liga,
    source_country AS pais,
    timestamp AS ventana_id,
    source_club_n_players AS jugadores,
    source_club_foreigners AS extranjeros,
    source_club_avg_age AS edad_promedio,
    source_club_avg_mv AS valor_promedio,
    source_club_tot_mv AS valor_total
FROM staging.transferencias_limpias

UNION ALL

SELECT
    transfer_key,
    'destino',
    target_club_id,
    target_club,
    target_league_id,
    target_league,
    target_country,
    timestamp,
    target_club_n_players,
    target_club_foreigners,
    target_club_avg_age,
    target_club_avg_mv,
    target_club_tot_mv
FROM staging.transferencias_limpias;


-- Preparación: separar nacionalidades múltiples

CREATE TEMP TABLE carga_nacionalidades ON COMMIT DROP AS
SELECT DISTINCT
    player_id AS jugador_id,
    TRIM(nacionalidad) AS nacionalidad
FROM staging.transferencias_limpias
CROSS JOIN LATERAL
    UNNEST(STRING_TO_ARRAY(nationality, ','))
    AS n(nacionalidad);


-- 1. Países

INSERT INTO futbol.pais (nombre)
SELECT DISTINCT pais
FROM carga_clubes;


-- 2. Ligas

INSERT INTO futbol.liga (liga_id, nombre, pais)
SELECT DISTINCT liga_id, liga, pais
FROM carga_clubes;


-- 3. Clubes

INSERT INTO futbol.club (club_id)
SELECT DISTINCT club_id
FROM carga_clubes;


-- 4. Alias de clubes

INSERT INTO futbol.club_alias (club_id, nombre)
SELECT DISTINCT club_id, nombre
FROM carga_clubes;


-- 5. Ventanas de transferencia

INSERT INTO futbol.ventana_transferencia (
    ventana_id,
    anio,
    periodo,
    temporada,
    temporada_ajustada
)
SELECT DISTINCT
    timestamp,
    year,
    transfer_period,
    season,
    adjusted_season
FROM staging.transferencias_limpias;


-- 6. Posiciones

INSERT INTO futbol.posicion (nombre, rol)
SELECT DISTINCT position, role
FROM staging.transferencias_limpias;


-- 7. Jugadores

INSERT INTO futbol.jugador (
    jugador_id,
    nombre,
    nombre_url,
    fecha_nacimiento,
    posicion,
    club_actual,
    ultimo_club
)
SELECT DISTINCT
    player_id,
    player_name,
    player_url_name,
    date_of_birth,
    position,
    current_club,
    last_club
FROM staging.transferencias_limpias;


-- 8. Nacionalidades

INSERT INTO futbol.nacionalidad (nombre)
SELECT DISTINCT nacionalidad
FROM carga_nacionalidades;


-- 9. Relaciones jugador-nacionalidad

INSERT INTO futbol.jugador_nacionalidad (
    jugador_id,
    nacionalidad
)
SELECT jugador_id, nacionalidad
FROM carga_nacionalidades;


-- 10. Observaciones estadísticas de clubes

INSERT INTO futbol.observacion_club (
    club_id,
    ventana_id,
    jugadores,
    extranjeros,
    edad_promedio,
    valor_promedio,
    valor_total
)
SELECT DISTINCT
    club_id,
    ventana_id,
    jugadores,
    extranjeros,
    edad_promedio,
    valor_promedio,
    valor_total
FROM carga_clubes;


-- 11. Transferencias

INSERT INTO futbol.transferencia (
    transfer_key,
    jugador_id,
    ventana_id,
    edad,
    valor_mercado,
    fee_texto,
    importe
)
SELECT
    transfer_key,
    player_id,
    timestamp,
    age,
    market_value,
    fee,
    fee_cleaned
FROM staging.transferencias_limpias;


-- 12. Clubes participantes en las transferencias

INSERT INTO futbol.transferencia_club (
    transfer_key,
    lado,
    alias_id,
    liga_id,
    observacion_id
)
SELECT
    c.transfer_key,
    c.lado,
    a.alias_id,
    c.liga_id,
    o.observacion_id
FROM carga_clubes AS c
JOIN futbol.club_alias AS a
    ON c.club_id = a.club_id
    AND c.nombre = a.nombre
JOIN futbol.observacion_club AS o
    ON c.club_id = o.club_id
    AND c.ventana_id = o.ventana_id
    AND c.jugadores = o.jugadores
    AND c.extranjeros = o.extranjeros
    AND c.edad_promedio = o.edad_promedio
    AND c.valor_promedio = o.valor_promedio
    AND c.valor_total = o.valor_total;


-- Validar antes de confirmar la transacción

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM futbol.transferencia) <>
       (SELECT COUNT(*) FROM staging.transferencias_limpias)
    THEN
        RAISE EXCEPTION 'Transferencias faltantes';
    END IF;

    IF (SELECT COUNT(*) FROM futbol.transferencia_club) <>
       (SELECT COUNT(*) FROM carga_clubes)
    THEN
        RAISE EXCEPTION 'Relaciones de clubes faltantes';
    END IF;

    IF EXISTS (
        SELECT 1 FROM carga_nacionalidades
        WHERE nacionalidad IS NULL OR nacionalidad = ''
    ) THEN
        RAISE EXCEPTION 'Nacionalidades vacías';
    END IF;

    IF (SELECT COUNT(*) FROM futbol.jugador_nacionalidad) <>
       (SELECT COUNT(*) FROM carga_nacionalidades)
    THEN
        RAISE EXCEPTION 'Nacionalidades faltantes';
    END IF;
END;
$$;

COMMIT;



SELECT 'pais' AS tabla, COUNT(*) AS registros
FROM futbol.pais
UNION ALL
SELECT 'liga', COUNT(*) FROM futbol.liga
UNION ALL
SELECT 'club', COUNT(*) FROM futbol.club
UNION ALL
SELECT 'club_alias', COUNT(*) FROM futbol.club_alias
UNION ALL
SELECT 'ventana_transferencia', COUNT(*)
FROM futbol.ventana_transferencia
UNION ALL
SELECT 'posicion', COUNT(*) FROM futbol.posicion
UNION ALL
SELECT 'jugador', COUNT(*) FROM futbol.jugador
UNION ALL
SELECT 'nacionalidad', COUNT(*) FROM futbol.nacionalidad
UNION ALL
SELECT 'jugador_nacionalidad', COUNT(*)
FROM futbol.jugador_nacionalidad
UNION ALL
SELECT 'observacion_club', COUNT(*)
FROM futbol.observacion_club
UNION ALL
SELECT 'transferencia', COUNT(*) FROM futbol.transferencia
UNION ALL
SELECT 'transferencia_club', COUNT(*)
FROM futbol.transferencia_club
ORDER BY tabla;