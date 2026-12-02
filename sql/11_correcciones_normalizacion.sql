-- Ejecutar UNA VEZ sobre el estado original, después de 10. Requiere aprobación.
-- Transacción atómica: cualquier error revierte toda la migración.
BEGIN ISOLATION LEVEL SERIALIZABLE;
LOCK TABLE futbol.transferencia, futbol.transferencia_club, futbol.ventana_transferencia, futbol.club_alias, futbol.club, futbol.jugador IN SHARE ROW EXCLUSIVE MODE;
CREATE OR REPLACE FUNCTION futbol.fn_importe(texto text)
RETURNS numeric LANGUAGE sql IMMUTABLE STRICT AS $$
SELECT CASE
    WHEN right(texto,1) IN ('m','k') OR right(texto,3) = 'Th.' THEN
        CASE WHEN substring(texto FROM '[0-9]+[.]*[0-9]*') ~ '^[0-9]+([.][0-9]*)?$'
        THEN substring(texto FROM '[0-9]+[.]*[0-9]*')::numeric /
             CASE WHEN right(texto,1)='m' THEN 1 ELSE 1000 END END
    WHEN texto ILIKE '%free transfer%' THEN 0::numeric
END
$$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM futbol.ventana_transferencia
        WHERE periodo NOT IN ('Summer','Winter') OR anio NOT BETWEEN 1000 AND 9998
           OR ventana_id IS DISTINCT FROM anio::text||'_'||CASE periodo WHEN 'Summer' THEN 's' ELSE 'w' END
           OR temporada IS DISTINCT FROM anio::text||'/'||(anio+1)::text
           OR temporada_ajustada IS DISTINCT FROM CASE periodo WHEN 'Summer' THEN (anio-1)::text||'/'||anio::text ELSE anio::text||'/'||(anio+1)::text END)
    THEN RAISE EXCEPTION 'Calendario no coincide con contrato'; END IF;
    IF EXISTS (SELECT 1 FROM futbol.transferencia WHERE importe IS DISTINCT FROM futbol.fn_importe(fee_texto))
    THEN RAISE EXCEPTION 'El parser no reproduce todos los importes'; END IF;
    IF EXISTS (SELECT 1 FROM futbol.v_transferencias_reconstruidas
        WHERE transfer_key IS DISTINCT FROM player_id||'_'||timestamp||'_'||source_club_id||'_'||target_club_id)
    THEN RAISE EXCEPTION 'Codificación de clave no coincide'; END IF;
    IF EXISTS (SELECT 1 FROM futbol.v_transferencias_reconstruidas WHERE transfer_key !~ '^[1-9][0-9]*_[0-9]{4}_[sw]_[1-9][0-9]*_[1-9][0-9]*$')
    THEN RAISE EXCEPTION 'Formato histórico de clave incompatible'; END IF;
END $$;
ALTER TABLE futbol.ventana_transferencia
    ADD CONSTRAINT ventana_anio_valido CHECK(anio BETWEEN 1000 AND 9998),
    ADD CONSTRAINT ventana_periodo_valido CHECK(periodo IN ('Summer','Winter')),
    ADD CONSTRAINT ventana_codificacion CHECK(ventana_id=anio::text||'_'||CASE periodo WHEN 'Summer' THEN 's' ELSE 'w' END),
    ADD CONSTRAINT ventana_natural UNIQUE(anio,periodo);
ALTER TABLE futbol.jugador ADD CONSTRAINT jugador_id_numerico CHECK(jugador_id ~ '^[1-9][0-9]*$');
ALTER TABLE futbol.club ADD CONSTRAINT club_id_numerico CHECK(club_id ~ '^[1-9][0-9]*$');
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
    (v.anio::text || '/' || (v.anio+1)::text) AS season,
    (CASE v.periodo WHEN 'Summer' THEN (v.anio-1)::text || '/' || v.anio::text ELSE v.anio::text || '/' || (v.anio+1)::text END) AS adjusted_season,
    -- Información económica
    t.valor_mercado AS market_value,
    t.fee_texto AS fee,
    futbol.fn_importe(t.fee_texto) AS fee_cleaned,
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



ALTER TABLE futbol.ventana_transferencia DROP COLUMN temporada, DROP COLUMN temporada_ajustada;
ALTER TABLE futbol.transferencia DROP COLUMN importe;
CREATE OR REPLACE FUNCTION futbol.fn_validar_transferencia(p_transfer_key TEXT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_origenes INTEGER;
    v_destinos INTEGER;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM futbol.transferencia
        WHERE transfer_key = p_transfer_key
    ) THEN
        RETURN;
    END IF;
    SELECT
        COUNT(*) FILTER (WHERE lado = 'origen'),
        COUNT(*) FILTER (WHERE lado = 'destino')
    INTO v_origenes, v_destinos
    FROM futbol.transferencia_club
    WHERE transfer_key = p_transfer_key;
    IF v_origenes <> 1 OR v_destinos <> 1 THEN
        RAISE EXCEPTION
            'La transferencia % debe tener un origen y un destino',
            p_transfer_key
            USING ERRCODE = '23514';
    END IF;
    IF EXISTS (
        SELECT 1
        FROM futbol.transferencia_club tc
        JOIN futbol.club_alias ca ON tc.alias_id = ca.alias_id
        JOIN futbol.observacion_club oc ON tc.observacion_id = oc.observacion_id
        JOIN futbol.transferencia t ON tc.transfer_key = t.transfer_key
        WHERE tc.transfer_key = p_transfer_key
        AND (
            ca.club_id IS DISTINCT FROM oc.club_id
            OR t.ventana_id IS DISTINCT FROM oc.ventana_id
        )
    ) THEN
        RAISE EXCEPTION
            'Inconsistencia de club o ventana en transferencia %',
            p_transfer_key
            USING ERRCODE = '23514';
    END IF;
    IF EXISTS (
        SELECT 1 FROM futbol.transferencia t
        JOIN futbol.transferencia_club o ON o.transfer_key=t.transfer_key AND o.lado='origen'
        JOIN futbol.transferencia_club d ON d.transfer_key=t.transfer_key AND d.lado='destino'
        JOIN futbol.club_alias ao ON ao.alias_id=o.alias_id
        JOIN futbol.club_alias ad ON ad.alias_id=d.alias_id
        WHERE t.transfer_key=p_transfer_key
          AND t.transfer_key IS DISTINCT FROM t.jugador_id||'_'||t.ventana_id||'_'||ao.club_id||'_'||ad.club_id
    ) THEN
        RAISE EXCEPTION 'Clave de transferencia incompatible con sus entidades: %',p_transfer_key USING ERRCODE='23514';
    END IF;
END;
$$;

-- Los triggers existentes invocan el validador actualizado.
-- Validación posterior en la misma transacción, sin guardar copias completas.
DO $$
BEGIN
    IF (SELECT count(*) FROM futbol.v_transferencias_final) <> (SELECT count(*) FROM staging.transferencias_limpias)
       OR EXISTS (
        SELECT 1 FROM staging.transferencias_limpias s
        FULL JOIN futbol.v_transferencias_final f USING(transfer_key)
        WHERE s.transfer_key IS NULL OR f.transfer_key IS NULL
           OR (to_jsonb(s)-'nationality') IS DISTINCT FROM
              (to_jsonb(f)-'nationality'-ARRAY['delta_n_players','delta_foreigners','delta_avg_age','delta_avg_mv','delta_tot_mv','delta_source_avg_age','delta_target_avg_age','delta_source_avg_mv','delta_target_avg_mv'])
    ) THEN RAISE EXCEPTION 'Reconstrucción escalar no coincide'; END IF;
END $$;
COMMIT;
