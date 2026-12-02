-- Proyecto: Football Transfers Analysis
-- Script: 05_esquema_normalizado.sql
-- Objetivo: Crear el esquema relacional

BEGIN;

CREATE SCHEMA IF NOT EXISTS futbol;

-- 1. País
CREATE TABLE futbol.pais (
    nombre TEXT PRIMARY KEY
);

-- 2. Liga
CREATE TABLE futbol.liga (
    liga_id TEXT PRIMARY KEY,
    nombre TEXT NOT NULL,
    pais TEXT NOT NULL
        REFERENCES futbol.pais(nombre)
);

-- 3. Club
CREATE TABLE futbol.club (
    club_id TEXT PRIMARY KEY
);

-- 4. Alias de clubes
CREATE TABLE futbol.club_alias (
    alias_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,
    club_id TEXT NOT NULL
        REFERENCES futbol.club(club_id),
    nombre TEXT NOT NULL,
    UNIQUE (club_id, nombre)
);

-- 5. Ventana de transferencias
CREATE TABLE futbol.ventana_transferencia (
    ventana_id TEXT PRIMARY KEY,
    anio INTEGER NOT NULL,
    periodo TEXT NOT NULL,
    temporada TEXT NOT NULL,
    temporada_ajustada TEXT NOT NULL
);

-- 6. Posición
CREATE TABLE futbol.posicion (
    nombre TEXT PRIMARY KEY,
    rol TEXT NOT NULL
);

-- 7. Jugador
CREATE TABLE futbol.jugador (
    jugador_id TEXT PRIMARY KEY,
    nombre TEXT NOT NULL,
    nombre_url TEXT NOT NULL,
    fecha_nacimiento DATE NOT NULL,
    posicion TEXT NOT NULL
        REFERENCES futbol.posicion(nombre),
    club_actual TEXT,
    ultimo_club TEXT
);

-- 8. Nacionalidad
CREATE TABLE futbol.nacionalidad (
    nombre TEXT PRIMARY KEY
);

-- 9. Relación jugador-nacionalidad
CREATE TABLE futbol.jugador_nacionalidad (
    jugador_id TEXT
        REFERENCES futbol.jugador(jugador_id),
    nacionalidad TEXT
        REFERENCES futbol.nacionalidad(nombre),
    PRIMARY KEY (jugador_id, nacionalidad)
);

-- 10. Observaciones estadísticas de clubes
CREATE TABLE futbol.observacion_club (
    observacion_id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,
    club_id TEXT NOT NULL
        REFERENCES futbol.club(club_id),
    ventana_id TEXT NOT NULL
        REFERENCES futbol.ventana_transferencia(ventana_id),
    jugadores INTEGER NOT NULL,
    extranjeros INTEGER NOT NULL,
    edad_promedio NUMERIC NOT NULL,
    valor_promedio NUMERIC NOT NULL,
    valor_total NUMERIC NOT NULL,

    CHECK (jugadores >= 0),
    CHECK (extranjeros >= 0),
    CHECK (edad_promedio > 0),
    CHECK (valor_promedio >= 0),
    CHECK (valor_total >= 0),

    UNIQUE (
        club_id,
        ventana_id,
        jugadores,
        extranjeros,
        edad_promedio,
        valor_promedio,
        valor_total
    )
);

-- 11. Transferencia
CREATE TABLE futbol.transferencia (
    transfer_key TEXT PRIMARY KEY,

    jugador_id TEXT NOT NULL
        REFERENCES futbol.jugador(jugador_id),

    ventana_id TEXT NOT NULL
        REFERENCES futbol.ventana_transferencia(ventana_id),

    edad INTEGER NOT NULL CHECK (edad > 0),

    valor_mercado NUMERIC NOT NULL
        CHECK (valor_mercado >= 0),

    fee_texto TEXT,

    importe NUMERIC CHECK (importe >= 0)
);

-- 12. Clubes participantes en la transferencia
CREATE TABLE futbol.transferencia_club (
    transfer_key TEXT
        REFERENCES futbol.transferencia(transfer_key),

    lado TEXT CHECK (lado IN ('origen', 'destino')),

    alias_id BIGINT NOT NULL
        REFERENCES futbol.club_alias(alias_id),

    liga_id TEXT NOT NULL
        REFERENCES futbol.liga(liga_id),

    observacion_id BIGINT NOT NULL
        REFERENCES futbol.observacion_club(observacion_id),

    PRIMARY KEY (transfer_key, lado)
);

COMMIT;


SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'futbol'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;