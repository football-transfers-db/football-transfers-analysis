-- psql -X -d football_transfers -f sql/09_pruebas_integridad.sql
-- Usar una réplica con datos, después de 08. Para concurrencia, abrir dos terminales:
-- A: psql -X -d football_transfers -v modo=A -f sql/09_pruebas_integridad.sql
-- B: psql -X -d football_transfers -v modo=B -f sql/09_pruebas_integridad.sql
-- Indicar el host, puerto y usuario de la réplica. Arrancar B cuando A lo pida.
\set ON_ERROR_STOP on
\if :{?modo}
\else
    \set modo unitarias
\endif
SELECT :'modo' = 'A' AS es_a, :'modo' = 'B' AS es_b, :'modo' = 'unitarias' AS es_unitaria \gset
\if :es_a
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT transfer_key AS clave FROM futbol.transferencia ORDER BY transfer_key LIMIT 1 \gset
UPDATE futbol.transferencia SET valor_mercado = valor_mercado WHERE transfer_key = :'clave';
SET CONSTRAINTS ALL IMMEDIATE;
\echo A tiene bloqueada la transferencia :clave
\prompt 'Inicie B. Al ver en B «instantánea fijada», pulse Intro aquí para confirmar A. ' continuar
-- El commit de A crea una versión MVCC con el mismo valor lógico.
COMMIT;
\elif :es_b
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT transfer_key AS clave FROM futbol.transferencia ORDER BY transfer_key LIMIT 1 \gset
\echo B tiene su instantánea fijada sobre :clave . Ya puede confirmar A.
\set ON_ERROR_STOP off
UPDATE futbol.transferencia SET valor_mercado = valor_mercado WHERE transfer_key = :'clave';
\set estado_b :SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
\echo SQLSTATE observado en B: :estado_b
SELECT :'estado_b' = '40001' AS hubo_conflicto \gset
\if :hubo_conflicto
-- Reintento completo con instantánea nueva. Se descarta el cambio de prueba.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT transfer_key AS clave FROM futbol.transferencia ORDER BY transfer_key LIMIT 1 \gset
UPDATE futbol.transferencia SET valor_mercado = valor_mercado WHERE transfer_key = :'clave';
SET CONSTRAINTS ALL IMMEDIATE;
ROLLBACK;
\else
DO $$ BEGIN RAISE EXCEPTION 'Se esperaba 40001 en B. Revisar orden, clave y conexión.'; END $$;
\endif
\elif :es_unitaria
BEGIN ISOLATION LEVEL SERIALIZABLE;
DO $pruebas$
DECLARE
    clave text;
    alias_distinto bigint;
    observacion bigint;
    otra_ventana text;
BEGIN
    SELECT transfer_key INTO STRICT clave FROM futbol.transferencia ORDER BY transfer_key LIMIT 1;
    -- 1. Cambio válido. Un error inesperado detiene la ejecución.
    UPDATE futbol.transferencia SET valor_mercado = valor_mercado + 1000 WHERE transfer_key = clave;
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    -- 2. Falta el destino. El bloque interno revierte únicamente este caso.
    BEGIN
        DELETE FROM futbol.transferencia_club WHERE transfer_key = clave AND lado = 'destino';
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'Se aceptó una transferencia incompleta';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE '%un origen y un destino%' THEN RAISE; END IF;
    END;
    -- 3. El alias de otro club debe fallar en el validador diferido.
    SELECT ca.alias_id INTO STRICT alias_distinto
    FROM futbol.transferencia_club tc JOIN futbol.observacion_club oc USING (observacion_id)
    JOIN futbol.club_alias ca ON ca.club_id <> oc.club_id
    WHERE tc.transfer_key = clave AND tc.lado = 'origen' ORDER BY ca.alias_id LIMIT 1;
    BEGIN
        UPDATE futbol.transferencia_club SET alias_id = alias_distinto
        WHERE transfer_key = clave AND lado = 'origen';
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'Se aceptó una discrepancia entre el alias y el club';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE '%Inconsistencia de club o ventana%' THEN RAISE; END IF;
    END;
    -- 4. Modificar una observación referenciada, evitando colisiones de su UNIQUE.
    SELECT o.observacion_id, v.ventana_id INTO STRICT observacion, otra_ventana
    FROM futbol.observacion_club o JOIN futbol.ventana_transferencia v ON v.ventana_id <> o.ventana_id
    WHERE EXISTS (SELECT 1 FROM futbol.transferencia_club tc WHERE tc.observacion_id = o.observacion_id)
      AND NOT EXISTS (
        SELECT 1 FROM futbol.observacion_club x
        WHERE (x.club_id,x.ventana_id,x.jugadores,x.extranjeros,x.edad_promedio,x.valor_promedio,x.valor_total) =
              (o.club_id,v.ventana_id,o.jugadores,o.extranjeros,o.edad_promedio,o.valor_promedio,o.valor_total)
      )
    ORDER BY o.observacion_id, v.ventana_id LIMIT 1;
    BEGIN
        UPDATE futbol.observacion_club SET ventana_id = otra_ventana WHERE observacion_id = observacion;
        SET CONSTRAINTS ALL IMMEDIATE;
        RAISE EXCEPTION 'Se aceptó una observación de otra ventana';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE '%Inconsistencia de club o ventana%' THEN RAISE; END IF;
    END;
END
$pruebas$;
ROLLBACK;
-- 5. Los cuatro triggers por sentencia deben actuar aun con cero filas afectadas.
BEGIN ISOLATION LEVEL READ COMMITTED;
DO $aislamiento$
DECLARE
    caso record;
BEGIN
    FOR caso IN SELECT * FROM (VALUES ('transferencia','edad'),('transferencia_club','lado'),
        ('observacion_club','jugadores'),('club_alias','nombre')) AS t(tabla,columna)
    LOOP
        BEGIN
            EXECUTE format('UPDATE futbol.%I SET %I = %I WHERE false', caso.tabla, caso.columna, caso.columna);
            RAISE EXCEPTION 'Se aceptó READ COMMITTED en %', caso.tabla;
        EXCEPTION WHEN SQLSTATE '25000' THEN
            IF SQLERRM NOT LIKE '%requieren aislamiento SERIALIZABLE%' THEN RAISE; END IF;
        END;
    END LOOP;
END
$aislamiento$;
ROLLBACK;
-- 6. Comparación posterior en una sola instantánea de lectura.
DO $conteos$
DECLARE
    transferencias bigint;
    lados bigint;
    reconstruidas bigint;
BEGIN
    SELECT (SELECT count(*) FROM futbol.transferencia), (SELECT count(*) FROM futbol.transferencia_club),
           (SELECT count(*) FROM futbol.v_transferencias_final) INTO transferencias, lados, reconstruidas;
    IF lados <> transferencias * 2 OR reconstruidas <> transferencias THEN
        RAISE EXCEPTION 'Conteos incompatibles: %, %, %', transferencias, lados, reconstruidas;
    END IF;
    RAISE NOTICE 'Transferencias %, lados %, reconstruidas %', transferencias, lados, reconstruidas;
END
$conteos$;
\else
DO $$ BEGIN RAISE EXCEPTION 'Modo desconocido. Usar unitarias, A o B.'; END $$;
\endif
