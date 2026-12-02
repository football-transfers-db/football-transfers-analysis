-- Proyecto: Football Transfers Analysis
-- Script: 03_limpieza.sql
-- Objetivo: Limpieza y conversión de tipos

CREATE OR REPLACE VIEW staging.transferencias_limpias AS
SELECT
    -- Datos del jugador
    TRIM(player_name) AS player_name,
    TRIM(player_url_name) AS player_url_name,
    TRIM(player_id) AS player_id,
    date_of_birth::DATE AS date_of_birth,
    age::NUMERIC::INTEGER AS age,
    TRIM(nationality) AS nationality,
    TRIM(role) AS role,
    TRIM(position) AS position,
    -- Club de origen
    TRIM(source_country) AS source_country,
    TRIM(source_league) AS source_league,
    TRIM(source_league_id) AS source_league_id,
    TRIM(source_club) AS source_club,
    TRIM(source_club_id) AS source_club_id,
    source_club_n_players::NUMERIC::INTEGER AS source_club_n_players,
    source_club_foreigners::NUMERIC::INTEGER AS source_club_foreigners,
    source_club_avg_age::NUMERIC AS source_club_avg_age,
    source_club_avg_mv::NUMERIC AS source_club_avg_mv,
    source_club_tot_mv::NUMERIC AS source_club_tot_mv,
    -- Club de destino
    TRIM(target_country) AS target_country,
    TRIM(target_league) AS target_league,
    TRIM(target_league_id) AS target_league_id,
    TRIM(target_club) AS target_club,
    TRIM(target_club_id) AS target_club_id,
    target_club_n_players::NUMERIC::INTEGER AS target_club_n_players,
    target_club_foreigners::NUMERIC::INTEGER AS target_club_foreigners,
    target_club_avg_age::NUMERIC AS target_club_avg_age,
    target_club_avg_mv::NUMERIC AS target_club_avg_mv,
    target_club_tot_mv::NUMERIC AS target_club_tot_mv,
    -- Datos temporales
    TRIM(transfer_period) AS transfer_period,
    year::NUMERIC::INTEGER AS year,
    TRIM(timestamp) AS timestamp,
    TRIM(season) AS season,
    TRIM(adjusted_season) AS adjusted_season,
    -- Datos económicos
    market_value::NUMERIC AS market_value,
    NULLIF(TRIM(fee), '') AS fee,
    NULLIF(TRIM(fee_cleaned), '')::NUMERIC AS fee_cleaned,
    -- Clasificación preliminar de movimientos
    CASE
        WHEN TRIM(fee) ILIKE 'End of loan%'
            THEN 'Fin de préstamo'
        WHEN TRIM(fee) ILIKE 'loan transfer%'
          OR TRIM(fee) ILIKE 'loan fee%'
            THEN 'Préstamo'
        WHEN TRIM(fee) ILIKE 'free transfer'
            THEN 'Fichaje libre reportado'
        WHEN NULLIF(TRIM(fee_cleaned), '') IS NULL
            THEN 'Sin importe conocido'
        WHEN fee_cleaned::NUMERIC = 0
            THEN 'Importe cero'
        ELSE 'Importe registrado'
    END AS categoria_fee,
    -- Información complementaria
    TRIM(current_club) AS current_club,
    TRIM(last_club) AS last_club,
    transfer_key
FROM staging.transferencias_raw;



SELECT
    COUNT(*) AS registros,
    COUNT(DISTINCT transfer_key) AS claves_unicas,
    COUNT(*) FILTER (
        WHERE fee_cleaned IS NULL
    ) AS importes_desconocidos
FROM staging.transferencias_limpias;


SELECT
    categoria_fee,
    COUNT(*) AS transferencias
FROM staging.transferencias_limpias
GROUP BY categoria_fee
ORDER BY transferencias DESC;


SELECT COUNT(*) AS atributos
FROM information_schema.columns
WHERE table_schema = 'staging'
  AND table_name = 'transferencias_limpias';


  