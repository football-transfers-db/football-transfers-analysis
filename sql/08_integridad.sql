-- ============================================================
-- 08_integridad.sql
-- Restricciones avanzadas de integridad relacional
-- ============================================================
-- Instalación sobre una réplica recién cargada por 06. Bloque atómico.
BEGIN;
-- 1. Función de validación de una transferencia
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
END;
$$;

-- 2. Prueba de la función de validación
SELECT futbol.fn_validar_transferencia(transfer_key)
FROM futbol.transferencia
ORDER BY transfer_key
LIMIT 10;

SELECT pg_get_viewdef(
    'staging.transferencias_limpias'::regclass,
    TRUE
) AS definicion;

-- 3. Función disparadora de integridad
CREATE OR REPLACE FUNCTION futbol.fn_trigger_integridad()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP <> 'INSERT' THEN
        PERFORM futbol.fn_validar_transferencia(OLD.transfer_key);
    END IF;
    IF TG_OP <> 'DELETE' THEN
        PERFORM futbol.fn_validar_transferencia(NEW.transfer_key);
    END IF;
    RETURN NULL;
END;
$$;

-- 4. Restricciones diferibles de integridad
CREATE CONSTRAINT TRIGGER trg_integridad_transferencia
AFTER INSERT OR UPDATE OR DELETE
ON futbol.transferencia
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION futbol.fn_trigger_integridad();
CREATE CONSTRAINT TRIGGER trg_integridad_transferencia_club
AFTER INSERT OR UPDATE OR DELETE
ON futbol.transferencia_club
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION futbol.fn_trigger_integridad();

-- 5. Validación de modificaciones en relaciones referenciadas
CREATE OR REPLACE FUNCTION futbol.fn_validar_referencias()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_transfer_key TEXT;
BEGIN
    IF TG_TABLE_NAME = 'club_alias' THEN
        FOR v_transfer_key IN
            SELECT DISTINCT transfer_key
            FROM futbol.transferencia_club
            WHERE alias_id IN (OLD.alias_id, NEW.alias_id)
        LOOP
            PERFORM futbol.fn_validar_transferencia(v_transfer_key);
        END LOOP;
    ELSIF TG_TABLE_NAME = 'observacion_club' THEN
        FOR v_transfer_key IN
            SELECT DISTINCT transfer_key
            FROM futbol.transferencia_club
            WHERE observacion_id IN (OLD.observacion_id, NEW.observacion_id)
        LOOP
            PERFORM futbol.fn_validar_transferencia(v_transfer_key);
        END LOOP;
    END IF;
    RETURN NULL;
END;
$$;
CREATE CONSTRAINT TRIGGER trg_integridad_alias
AFTER UPDATE ON futbol.club_alias
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION futbol.fn_validar_referencias();
CREATE CONSTRAINT TRIGGER trg_integridad_observacion
AFTER UPDATE ON futbol.observacion_club
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION futbol.fn_validar_referencias();

-- 6. Protección frente a concurrencia y vaciado masivo
CREATE OR REPLACE FUNCTION futbol.fn_proteger_escritura()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'TRUNCATE' THEN
        RAISE EXCEPTION 'TRUNCATE no permitido en %', TG_TABLE_NAME
        USING ERRCODE = '0A000';
    END IF;
    IF current_setting('transaction_isolation') <> 'serializable' THEN
        RAISE EXCEPTION 'Las escrituras en % requieren aislamiento SERIALIZABLE', TG_TABLE_NAME
        USING ERRCODE = '25000';
    END IF;
    RETURN NULL;
END;
$$;
CREATE TRIGGER trg_proteger_transferencia
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON futbol.transferencia
FOR EACH STATEMENT EXECUTE FUNCTION futbol.fn_proteger_escritura();
CREATE TRIGGER trg_proteger_transferencia_club
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON futbol.transferencia_club
FOR EACH STATEMENT EXECUTE FUNCTION futbol.fn_proteger_escritura();
CREATE TRIGGER trg_proteger_alias
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON futbol.club_alias
FOR EACH STATEMENT EXECUTE FUNCTION futbol.fn_proteger_escritura();
CREATE TRIGGER trg_proteger_observacion
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON futbol.observacion_club
FOR EACH STATEMENT EXECUTE FUNCTION futbol.fn_proteger_escritura();

COMMIT;

-- 7. Verificación de triggers
SELECT
    c.relname AS tabla,
    t.tgname AS trigger,
    t.tgdeferrable AS diferible,
    t.tginitdeferred AS inicialmente_diferido
FROM pg_trigger t
JOIN pg_class c ON t.tgrelid = c.oid
JOIN pg_namespace n ON c.relnamespace = n.oid
WHERE n.nspname = 'futbol'
AND NOT t.tgisinternal
ORDER BY c.relname, t.tgname;
