-- =====================================================
-- Proyecto: Football Transfers Analysis
-- Script: 01_staging.sql
-- Objetivo: Crear el esquema y la tabla de datos crudos
-- =====================================================

CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.transferencias_raw (
    player_name TEXT,
    player_url_name TEXT,
    player_id TEXT,
    date_of_birth TEXT,
    age TEXT,
    nationality TEXT,
    role TEXT,
    position TEXT,

    -- Club de origen
    source_country TEXT,
    source_league TEXT,
    source_league_id TEXT,
    source_club TEXT,
    source_club_id TEXT,
    source_club_n_players TEXT,
    source_club_foreigners TEXT,
    source_club_avg_age TEXT,
    source_club_avg_mv TEXT,
    source_club_tot_mv TEXT,

    -- Club de destino
    target_country TEXT,
    target_league TEXT,
    target_league_id TEXT,
    target_club TEXT,
    target_club_id TEXT,
    target_club_n_players TEXT,
    target_club_foreigners TEXT,
    target_club_avg_age TEXT,
    target_club_avg_mv TEXT,
    target_club_tot_mv TEXT,

    -- Información de la transferencia
    transfer_period TEXT,
    year TEXT,
    timestamp TEXT,
    season TEXT,
    adjusted_season TEXT,
    market_value TEXT,
    fee TEXT,
    fee_cleaned TEXT,
    current_club TEXT,
    last_club TEXT,

    -- Variables derivadas
    delta_n_players TEXT,
    delta_foreigners TEXT,
    delta_avg_age TEXT,
    delta_avg_mv TEXT,
    delta_tot_mv TEXT,
    delta_source_avg_age TEXT,
    delta_target_avg_age TEXT,
    delta_source_avg_mv TEXT,
    delta_target_avg_mv TEXT,

    -- Identificador
    transfer_key TEXT
);

