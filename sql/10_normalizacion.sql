-- Paso 14. Normalización: evidencia, catálogo y clausuras.
-- PostgreSQL. Ejecutar completo en football_transfers, localhost:5423.
-- No vuelve a crear tablas, vistas ni triggers; no modifica datos permanentes.
-- Cero conflictos solo acredita la instancia; las premisas semánticas están
-- declaradas en docs/normalizacion.md. Guardar todos los result sets.
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '180s';
SET LOCAL lock_timeout = '5s';

-- N00: procedencia y catálogo REAL; el puerto interno puede diferir del 5423 publicado.
SELECT 'N00_sesion' AS prueba,current_database() AS base,current_user AS usuario,
       inet_server_addr() AS servidor,inet_server_port() AS puerto_interno,
       version(),transaction_timestamp() AS instante,
       current_setting('transaction_read_only') AS solo_lectura;

SELECT 'N00_columnas' AS prueba,table_schema,table_name,ordinal_position,
       column_name,data_type,is_nullable,column_default,is_identity
FROM information_schema.columns
WHERE table_schema IN ('staging','futbol')
ORDER BY table_schema,table_name,ordinal_position;

SELECT 'N00_restricciones' AS prueba,n.nspname,c.relname,k.conname,k.contype,
       pg_get_constraintdef(k.oid,true) AS definicion
FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('staging','futbol') ORDER BY n.nspname,c.relname,k.conname;

SELECT 'N00_triggers' AS prueba,c.relname,t.tgname,t.tgenabled,
       pg_get_triggerdef(t.oid,true) AS definicion
FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='futbol' AND NOT t.tgisinternal ORDER BY c.relname,t.tgname;

SELECT 'N00_funciones_triggers' AS prueba,p.oid::regprocedure AS funcion,
       pg_get_functiondef(p.oid) AS definicion
FROM pg_proc p WHERE p.oid = to_regprocedure('futbol.fn_validar_transferencia(text)')
   OR p.oid IN (
 SELECT t.tgfoid FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
 JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname='futbol' AND NOT t.tgisinternal
);

-- Índices UNIQUE independientes también podrían imponer DF.
SELECT 'N00_indices_unicos' AS prueba, i.indexrelid::regclass AS indice,
       i.indisvalid AS valido, pg_get_indexdef(i.indexrelid) AS definicion
FROM pg_index i
JOIN pg_class t ON t.oid = i.indrelid
WHERE t.relnamespace = 'futbol'::regnamespace AND i.indisunique
ORDER BY i.indexrelid::regclass::text;
SELECT 'N00_vistas' AS prueba, schemaname, viewname, definition
FROM pg_views
WHERE schemaname IN ('staging', 'futbol')
ORDER BY schemaname, viewname;

-- N01: consulta 10 de 07_validacion.sql COPIADA LITERALMENTE.
-- No ejecutar 07 completo: contiene CREATE OR REPLACE VIEW.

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

-- N02: cardinalidades actuales.
SELECT 'N02_conteos' AS prueba,'pais' AS objeto,COUNT(*) AS filas FROM futbol.pais
UNION ALL
SELECT 'N02_conteos' AS prueba,'liga' AS objeto,COUNT(*) AS filas FROM futbol.liga
UNION ALL
SELECT 'N02_conteos' AS prueba,'club' AS objeto,COUNT(*) AS filas FROM futbol.club
UNION ALL
SELECT 'N02_conteos' AS prueba,'club_alias' AS objeto,COUNT(*) AS filas FROM futbol.club_alias
UNION ALL
SELECT 'N02_conteos' AS prueba,'ventana_transferencia' AS objeto,COUNT(*) AS filas FROM futbol.ventana_transferencia
UNION ALL
SELECT 'N02_conteos' AS prueba,'posicion' AS objeto,COUNT(*) AS filas FROM futbol.posicion
UNION ALL
SELECT 'N02_conteos' AS prueba,'jugador' AS objeto,COUNT(*) AS filas FROM futbol.jugador
UNION ALL
SELECT 'N02_conteos' AS prueba,'nacionalidad' AS objeto,COUNT(*) AS filas FROM futbol.nacionalidad
UNION ALL
SELECT 'N02_conteos' AS prueba,'jugador_nacionalidad' AS objeto,COUNT(*) AS filas FROM futbol.jugador_nacionalidad
UNION ALL
SELECT 'N02_conteos' AS prueba,'observacion_club' AS objeto,COUNT(*) AS filas FROM futbol.observacion_club
UNION ALL
SELECT 'N02_conteos' AS prueba,'transferencia' AS objeto,COUNT(*) AS filas FROM futbol.transferencia
UNION ALL
SELECT 'N02_conteos' AS prueba,'transferencia_club' AS objeto,COUNT(*) AS filas FROM futbol.transferencia_club
ORDER BY objeto;

-- N03: NULL no equivale a importe cero ni a una cadena vacía.
WITH r AS (
 SELECT 'raw' AS relacion,to_jsonb(t) AS d FROM staging.transferencias_raw t
 UNION ALL SELECT 'transferencia',to_jsonb(t) FROM futbol.transferencia t
 UNION ALL SELECT 'jugador',to_jsonb(t) FROM futbol.jugador t
)
SELECT 'N03_nulos' AS prueba,relacion,e.key AS atributo,
 COUNT(*) FILTER(WHERE e.value='null'::jsonb) AS nulos,
 COUNT(*) FILTER(WHERE e.value='""'::jsonb) AS textos_vacios
FROM r CROSS JOIN LATERAL jsonb_each(r.d) e
GROUP BY relacion,e.key ORDER BY relacion,e.key;

-- N04: unicidad y minimalidad empírica de K; JSON incluye componentes NULL.
WITH r AS MATERIALIZED (SELECT * FROM staging.transferencias_limpias), k AS (
 SELECT v.nombre,v.x FROM r CROSS JOIN LATERAL (VALUES
 ('K',jsonb_build_array(player_id,timestamp,source_club_id,target_club_id)),
 ('K_sin_player_id',jsonb_build_array(timestamp,source_club_id,target_club_id)),
 ('K_sin_timestamp',jsonb_build_array(player_id,source_club_id,target_club_id)),
 ('K_sin_source_club_id',jsonb_build_array(player_id,timestamp,target_club_id)),
 ('K_sin_target_club_id',jsonb_build_array(player_id,timestamp,source_club_id))
 ) v(nombre,x)
), g AS (SELECT nombre,x,COUNT(*) n FROM k GROUP BY nombre,x)
SELECT 'N04_minimalidad' AS prueba,nombre,COUNT(*) AS grupos,
 COUNT(*) FILTER(WHERE n>1) AS grupos_duplicados,
 COALESCE(SUM(n-1) FILTER(WHERE n>1),0) AS filas_excedentes
FROM g GROUP BY nombre ORDER BY nombre;

SELECT 'N05_codificacion' AS prueba,COUNT(*) AS filas,
 COUNT(*) FILTER(WHERE player_id IS NULL OR timestamp IS NULL OR source_club_id IS NULL
                  OR target_club_id IS NULL OR transfer_key IS NULL) AS claves_con_nulos,
 COUNT(*) FILTER(WHERE transfer_key IS DISTINCT FROM
  player_id||'_'||timestamp||'_'||source_club_id||'_'||target_club_id) AS discrepancias
FROM staging.transferencias_limpias;

-- N06_DF_original: hipótesis de DF; los RHS JSON conservan NULL.
WITH r AS MATERIALIZED (
SELECT * FROM staging.transferencias_limpias
), h AS (SELECT v.nombre,v.x,v.y FROM r CROSS JOIN LATERAL (VALUES
 ('player_descriptores',jsonb_build_array(player_id),jsonb_build_array(player_name,player_url_name,date_of_birth,position,role,nationality,current_club,last_club)),
 ('position_role',jsonb_build_array(position),jsonb_build_array(role)),
 ('timestamp_descriptores',jsonb_build_array(timestamp),jsonb_build_array(year,transfer_period,season,adjusted_season)),
 ('player_ventana_edad',jsonb_build_array(player_id,timestamp),jsonb_build_array(age)),
 ('player_ventana_valor',jsonb_build_array(player_id,timestamp),jsonb_build_array(market_value)),
 ('fee_importe',jsonb_build_array(fee),jsonb_build_array(fee_cleaned))
) v(nombre,x,y)), g AS (SELECT nombre,x,COUNT(DISTINCT y) AS variantes FROM h GROUP BY nombre,x)
SELECT 'N06_DF_original' AS prueba,nombre,COUNT(*) AS grupos,
 COUNT(*) FILTER(WHERE variantes>1) AS grupos_conflictivos,MAX(variantes) AS maximo_variantes
FROM g GROUP BY nombre ORDER BY nombre;

-- N07_DF_ventana: hipótesis de DF; los RHS JSON conservan NULL.
WITH r AS MATERIALIZED (
SELECT * FROM futbol.ventana_transferencia
), h AS (SELECT v.nombre,v.x,v.y FROM r CROSS JOIN LATERAL (VALUES
 ('anio_temporada',jsonb_build_array(anio),jsonb_build_array(temporada)),
 ('temporada_anio',jsonb_build_array(temporada),jsonb_build_array(anio)),
 ('anio_periodo_id',jsonb_build_array(anio,periodo),jsonb_build_array(ventana_id)),
 ('temporada_periodo_id',jsonb_build_array(temporada,periodo),jsonb_build_array(ventana_id)),
 ('ajustada_periodo_id',jsonb_build_array(temporada_ajustada,periodo),jsonb_build_array(ventana_id)),
 ('anio_ajustada_id',jsonb_build_array(anio,temporada_ajustada),jsonb_build_array(ventana_id)),
 ('temporada_ajustada_id',jsonb_build_array(temporada,temporada_ajustada),jsonb_build_array(ventana_id))
) v(nombre,x,y)), g AS (SELECT nombre,x,COUNT(DISTINCT y) AS variantes FROM h GROUP BY nombre,x)
SELECT 'N07_DF_ventana' AS prueba,nombre,COUNT(*) AS grupos,
 COUNT(*) FILTER(WHERE variantes>1) AS grupos_conflictivos,MAX(variantes) AS maximo_variantes
FROM g GROUP BY nombre ORDER BY nombre;

-- N07b: convenciones observadas; admitidas como contrato producen DF semánticas.
SELECT 'N07b_formulas' AS prueba,COUNT(*) AS ventanas,
 COUNT(*) FILTER(WHERE periodo NOT IN ('Summer','Winter')) AS periodos_fuera_del_modelo,
 COUNT(*) FILTER(WHERE ventana_id IS DISTINCT FROM anio::text||'_'||
  CASE periodo WHEN 'Summer' THEN 's' WHEN 'Winter' THEN 'w' END) AS errores_id,
 COUNT(*) FILTER(WHERE temporada IS DISTINCT FROM anio::text||'/'||(anio+1)::text) AS errores_temporada,
 COUNT(*) FILTER(WHERE temporada_ajustada IS DISTINCT FROM
  CASE periodo WHEN 'Summer' THEN (anio-1)::text||'/'||anio::text
               WHEN 'Winter' THEN anio::text||'/'||(anio+1)::text END) AS errores_ajuste
FROM futbol.ventana_transferencia;

-- N08_DF_clubes: hipótesis de DF; los RHS JSON conservan NULL.
WITH r AS MATERIALIZED (
SELECT tc.transfer_key,tc.lado,tc.alias_id,tc.liga_id,oc.*,ca.nombre,
       l.nombre AS liga_nombre,l.pais AS liga_pais
FROM futbol.transferencia_club tc
JOIN futbol.observacion_club oc USING(observacion_id)
JOIN futbol.club_alias ca USING(alias_id)
JOIN futbol.liga l USING(liga_id)
), h AS (SELECT v.nombre,v.x,v.y FROM r CROSS JOIN LATERAL (VALUES
 ('liga_descriptores',jsonb_build_array(liga_id),jsonb_build_array(liga_nombre,liga_pais)),
 ('club_nombre',jsonb_build_array(club_id),jsonb_build_array(nombre)),
 ('club_ventana_estadisticas',jsonb_build_array(club_id,ventana_id),jsonb_build_array(jugadores,extranjeros,edad_promedio,valor_promedio,valor_total)),
 ('club_ventana_nombre_liga_estadisticas',jsonb_build_array(club_id,ventana_id,nombre,liga_id),jsonb_build_array(jugadores,extranjeros,edad_promedio,valor_promedio,valor_total)),
 ('observacion_liga',jsonb_build_array(observacion_id),jsonb_build_array(liga_id)),
 ('observacion_alias',jsonb_build_array(observacion_id),jsonb_build_array(alias_id)),
 ('observacion_alias_liga',jsonb_build_array(observacion_id,alias_id),jsonb_build_array(liga_id)),
 ('alias_liga',jsonb_build_array(alias_id),jsonb_build_array(liga_id))
) v(nombre,x,y)), g AS (SELECT nombre,x,COUNT(DISTINCT y) AS variantes FROM h GROUP BY nombre,x)
SELECT 'N08_DF_clubes' AS prueba,nombre,COUNT(*) AS grupos,
 COUNT(*) FILTER(WHERE variantes>1) AS grupos_conflictivos,MAX(variantes) AS maximo_variantes
FROM g GROUP BY nombre ORDER BY nombre;

-- N08b_DF_metricas: hipótesis de DF; los RHS JSON conservan NULL.
WITH r AS MATERIALIZED (
SELECT * FROM futbol.observacion_club
), h AS (SELECT v.nombre,v.x,v.y FROM r CROSS JOIN LATERAL (VALUES
 ('jugadores_total_promedio',jsonb_build_array(jugadores,valor_total),jsonb_build_array(valor_promedio)),
 ('jugadores_promedio_total',jsonb_build_array(jugadores,valor_promedio),jsonb_build_array(valor_total)),
 ('metricas_ventana_club',jsonb_build_array(ventana_id,jugadores,extranjeros,edad_promedio,valor_promedio,valor_total),jsonb_build_array(club_id))
) v(nombre,x,y)), g AS (SELECT nombre,x,COUNT(DISTINCT y) AS variantes FROM h GROUP BY nombre,x)
SELECT 'N08b_DF_metricas' AS prueba,nombre,COUNT(*) AS grupos,
 COUNT(*) FILTER(WHERE variantes>1) AS grupos_conflictivos,MAX(variantes) AS maximo_variantes
FROM g GROUP BY nombre ORDER BY nombre;

SELECT 'N08c_producto' AS prueba,COUNT(*) AS observaciones,
 COUNT(*) FILTER(WHERE ABS(valor_total-jugadores*valor_promedio)>0.000001) AS productos_no_exactos
FROM futbol.observacion_club;

-- N09: contraejemplos concretos, no filas inventadas.
WITH c AS (
 SELECT player_id,timestamp FROM staging.transferencias_limpias
 GROUP BY player_id,timestamp
 HAVING COUNT(DISTINCT age)>1 OR COUNT(DISTINCT market_value)>1
 ORDER BY player_id,timestamp LIMIT 6
)
SELECT 'N09_transferencias' AS prueba,r.transfer_key,r.player_id,r.timestamp,
 r.age,r.market_value,r.fee,r.fee_cleaned
FROM staging.transferencias_limpias r JOIN c USING(player_id,timestamp)
ORDER BY player_id,timestamp,transfer_key;

WITH c AS (
 SELECT observacion_id FROM futbol.transferencia_club
 GROUP BY observacion_id HAVING COUNT(DISTINCT liga_id)>1
)
SELECT 'N09b_ligas' AS prueba,oc.*,tc.liga_id,COUNT(*) AS apariciones
FROM futbol.observacion_club oc JOIN c USING(observacion_id)
JOIN futbol.transferencia_club tc USING(observacion_id)
GROUP BY oc.observacion_id,tc.liga_id ORDER BY oc.observacion_id,tc.liga_id;

-- N10: DMV X ↠ Y. Z contiene todos los atributos restantes.
-- Para cada X, faltan |Y| * |Z| - |YZ| cruces. Las PK hacen |YZ| = COUNT(*).
-- Excepto en T ↠ lado, XZ contiene una clave: también |Z| = COUNT(*) por X.
-- Para T ↠ lado sí se proyectan explícitamente los tres atributos de Z.
WITH grupos(nombre, ny, nz, nyz) AS (
    SELECT 'fee_multidetermina_importe', COUNT(DISTINCT jsonb_build_array(importe)), COUNT(*), COUNT(*)
    FROM futbol.transferencia GROUP BY fee_texto
    UNION ALL
    SELECT 'jugador_ventana_multidetermina_edad', COUNT(DISTINCT edad), COUNT(*), COUNT(*)
    FROM futbol.transferencia GROUP BY jugador_id, ventana_id
    UNION ALL
    SELECT 'anio_multidetermina_temporada', COUNT(DISTINCT temporada), COUNT(*), COUNT(*)
    FROM futbol.ventana_transferencia GROUP BY anio
    UNION ALL
    SELECT 'club_ventana_multidetermina_jugadores', COUNT(DISTINCT jugadores), COUNT(*), COUNT(*)
    FROM futbol.observacion_club GROUP BY club_id, ventana_id
    UNION ALL
    SELECT 'transfer_multidetermina_lado', COUNT(DISTINCT lado),
           COUNT(DISTINCT (alias_id, liga_id, observacion_id)), COUNT(*)
    FROM futbol.transferencia_club GROUP BY transfer_key
    UNION ALL
    SELECT 'observacion_multidetermina_liga', COUNT(DISTINCT liga_id), COUNT(*), COUNT(*)
    FROM futbol.transferencia_club GROUP BY observacion_id
    UNION ALL
    SELECT 'observacion_multidetermina_alias', COUNT(DISTINCT alias_id), COUNT(*), COUNT(*)
    FROM futbol.transferencia_club GROUP BY observacion_id
    UNION ALL
    SELECT 'alias_multidetermina_liga', COUNT(DISTINCT liga_id), COUNT(*), COUNT(*)
    FROM futbol.transferencia_club GROUP BY alias_id
)
SELECT 'N10_DMV_empiricas' AS prueba, nombre, COUNT(*) AS grupos,
       COUNT(*) FILTER (WHERE nyz <> ny * nz) AS grupos_conflictivos,
       SUM(ny::numeric * nz - nyz) AS combinaciones_faltantes
FROM grupos GROUP BY nombre ORDER BY nombre;

-- N11a: expansión por fila del origen; no se fabrica el producto por jugador.
WITH e AS MATERIALIZED (
 SELECT DISTINCT r.player_id,r.transfer_key,TRIM(n.nacionalidad) AS nacionalidad
 FROM staging.transferencias_limpias r
 CROSS JOIN LATERAL unnest(string_to_array(r.nationality,',')) n(nacionalidad)
), g AS (
 SELECT player_id,COUNT(DISTINCT nacionalidad)::numeric AS nn,
  COUNT(DISTINCT transfer_key)::numeric AS nt,COUNT(*)::numeric AS reales
 FROM e GROUP BY player_id
)
SELECT 'N11a_DMV_nacionalidad' AS prueba,COUNT(*) AS jugadores,
 COUNT(*) FILTER(WHERE nn>1) AS multinacionales,SUM(nn) AS pares,
 COUNT(*) FILTER(WHERE reales<>nn*nt) AS conflictos
FROM g;

WITH original AS (
 SELECT DISTINCT r.player_id AS jugador_id,TRIM(n.nacionalidad) AS nacionalidad
 FROM staging.transferencias_limpias r
 CROSS JOIN LATERAL unnest(string_to_array(r.nationality,',')) n(nacionalidad)
), perdidas AS (SELECT * FROM original EXCEPT SELECT * FROM futbol.jugador_nacionalidad),
adicionales AS (SELECT * FROM futbol.jugador_nacionalidad EXCEPT SELECT * FROM original)
SELECT 'N11b_nacionalidades' AS prueba,
 (SELECT COUNT(*) FROM perdidas) AS perdidas,(SELECT COUNT(*) FROM adicionales) AS adicionales,
 (SELECT COUNT(*) FROM original WHERE nacionalidad IS NULL OR nacionalidad='') AS tokens_invalidos,
 (SELECT COUNT(*) FROM staging.transferencias_limpias WHERE nationality IS NULL OR TRIM(nationality)='') AS listas_ausentes,
 (SELECT COUNT(*) FROM futbol.jugador j WHERE NOT EXISTS (
  SELECT 1 FROM futbol.jugador_nacionalidad n WHERE n.jugador_id=j.jugador_id)) AS jugadores_sin_nacionalidad;

-- N12: prueba original de los nueve delta; igualdad numérica con tolerancia.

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

-- N13: clausuras teóricas de F_base (premisas explícitas, NO minería de DF).
-- Universo de 48 atributos del encabezado, tratado como relación escalar canónica.
WITH RECURSIVE f(nombre,lhs,rhs) AS (VALUES
 ('identidad',ARRAY['transfer_key']::text[],ARRAY['player_name','player_url_name','player_id','date_of_birth','age','nationality','role','position','source_country','source_league','source_league_id','source_club','source_club_id','source_club_n_players','source_club_foreigners','source_club_avg_age','source_club_avg_mv','source_club_tot_mv','target_country','target_league','target_league_id','target_club','target_club_id','target_club_n_players','target_club_foreigners','target_club_avg_age','target_club_avg_mv','target_club_tot_mv','transfer_period','year','timestamp','season','adjusted_season','market_value','fee','fee_cleaned','current_club','last_club','delta_n_players','delta_foreigners','delta_avg_age','delta_avg_mv','delta_tot_mv','delta_source_avg_age','delta_target_avg_age','delta_source_avg_mv','delta_target_avg_mv','transfer_key']::text[]),
 ('codificacion',ARRAY['player_id','timestamp','source_club_id','target_club_id']::text[],ARRAY['transfer_key']::text[]),
 ('snapshot_jugador',ARRAY['player_id']::text[],ARRAY['player_name','player_url_name','date_of_birth','position','nationality','current_club','last_club']::text[]),
 ('taxonomia',ARRAY['position']::text[],ARRAY['role']::text[]),
 ('liga_origen',ARRAY['source_league_id']::text[],ARRAY['source_league','source_country']::text[]),
 ('liga_destino',ARRAY['target_league_id']::text[],ARRAY['target_league','target_country']::text[]),
 ('ventana',ARRAY['timestamp']::text[],ARRAY['year','transfer_period','season','adjusted_season']::text[])
), semillas(nombre,inicial) AS (VALUES
 ('T',ARRAY['transfer_key']::text[]),
 ('K',ARRAY['player_id','timestamp','source_club_id','target_club_id']::text[]),
 ('K_sin_player_id',ARRAY['timestamp','source_club_id','target_club_id']::text[]),
 ('K_sin_timestamp',ARRAY['player_id','source_club_id','target_club_id']::text[]),
 ('K_sin_source_club_id',ARRAY['player_id','timestamp','target_club_id']::text[]),
 ('K_sin_target_club_id',ARRAY['player_id','timestamp','source_club_id']::text[]),
 ('P',ARRAY['player_id']::text[]),
 ('W',ARRAY['timestamp']::text[]),
 ('vacio',ARRAY[]::text[])
), pasos(nombre,atributos,n,regla) AS (
 SELECT nombre,ARRAY(SELECT a FROM unnest(inicial) a ORDER BY a),0,'reflexividad'::text FROM semillas
 UNION ALL
 SELECT p.nombre,ARRAY(SELECT DISTINCT a FROM unnest(p.atributos||s.rhs) a ORDER BY a),p.n+1,s.nombre
 FROM pasos p JOIN LATERAL (
  SELECT f.nombre,f.rhs FROM f WHERE f.lhs<@p.atributos AND NOT(f.rhs<@p.atributos)
  ORDER BY f.nombre LIMIT 1
 ) s ON true
), finales AS (SELECT DISTINCT ON(nombre) * FROM pasos ORDER BY nombre,n DESC)
SELECT 'N13_clausuras_F_base' AS prueba,nombre,atributos,cardinality(atributos) AS cardinalidad,
 cardinality(atributos)=48 AS superclave FROM finales ORDER BY nombre;

-- N14: integridad tras las pruebas anteriores, SIN ejecutar funciones mutables.
WITH lados AS (
 SELECT t.transfer_key,COUNT(tc.transfer_key) AS n,
  COUNT(*) FILTER(WHERE lado='origen') AS o,COUNT(*) FILTER(WHERE lado='destino') AS d
 FROM futbol.transferencia t LEFT JOIN futbol.transferencia_club tc USING(transfer_key)
 GROUP BY t.transfer_key
), e AS (
 SELECT ca.club_id AS ca_club,oc.club_id AS oc_club,t.ventana_id AS t_ventana,oc.ventana_id AS oc_ventana
 FROM futbol.transferencia_club tc JOIN futbol.club_alias ca USING(alias_id)
 JOIN futbol.observacion_club oc USING(observacion_id) JOIN futbol.transferencia t USING(transfer_key)
)
SELECT 'N14_integridad' AS prueba,
 (SELECT COUNT(*) FROM lados WHERE n<>2 OR o<>1 OR d<>1) AS lados_invalidos,
 (SELECT COUNT(*) FROM e WHERE ca_club IS DISTINCT FROM oc_club) AS conflictos_club,
 (SELECT COUNT(*) FROM e WHERE t_ventana IS DISTINCT FROM oc_ventana) AS conflictos_ventana;

-- N15: K en la base real, no solo en staging.
WITH k AS (
 SELECT t.transfer_key,t.jugador_id,t.ventana_id,ao.club_id AS origen,ad.club_id AS destino
 FROM futbol.transferencia t
 JOIN futbol.transferencia_club o ON o.transfer_key=t.transfer_key AND o.lado='origen'
 JOIN futbol.transferencia_club d ON d.transfer_key=t.transfer_key AND d.lado='destino'
 JOIN futbol.club_alias ao ON ao.alias_id=o.alias_id JOIN futbol.club_alias ad ON ad.alias_id=d.alias_id
), g AS (
 SELECT jugador_id,ventana_id,origen,destino,COUNT(*) n FROM k
 GROUP BY jugador_id,ventana_id,origen,destino HAVING COUNT(*)>1
)
SELECT 'N15_K_modelo_real' AS prueba,COUNT(*) AS grupos_duplicados,
 COALESCE(SUM(n-1),0) AS filas_excedentes FROM g;

-- N16: testigos de determinantes repetidos y cortes propuestos por Heath.
SELECT 'N16a_calendario' AS prueba, v.*
FROM futbol.ventana_transferencia v
WHERE anio = (SELECT MIN(anio) FROM futbol.ventana_transferencia)
ORDER BY ventana_id;
WITH anios AS (
    SELECT DISTINCT anio, temporada FROM futbol.ventana_transferencia
), ventanas AS (
    SELECT DISTINCT ventana_id, anio, periodo, temporada_ajustada FROM futbol.ventana_transferencia
)
SELECT 'N16b_corte_calendario' AS prueba,
       (SELECT COUNT(*) FROM anios) AS anios,
       (SELECT COUNT(*) FROM ventanas) AS ventanas,
       COUNT(*) AS filas_del_join
FROM anios JOIN ventanas USING (anio);
SELECT 'N16c_importes' AS prueba, fee_texto, importe, COUNT(*) AS transferencias,
       MIN(transfer_key) AS primera_clave, MAX(transfer_key) AS ultima_clave
FROM futbol.transferencia
WHERE fee_texto IS NULL OR fee_texto IN ('free transfer', 'loan transfer')
GROUP BY fee_texto, importe ORDER BY fee_texto NULLS FIRST, importe NULLS FIRST;
-- Un arreglo con un campo distingue el estado ausente de cualquier texto literal.
WITH interpretaciones AS (
    SELECT DISTINCT jsonb_build_array(fee_texto) AS etiqueta, importe FROM futbol.transferencia
), hechos AS (
    SELECT transfer_key, jsonb_build_array(fee_texto) AS etiqueta FROM futbol.transferencia
)
SELECT 'N16d_corte_importes' AS prueba,
       (SELECT COUNT(*) FROM interpretaciones) AS interpretaciones,
       COUNT(*) AS filas_del_join,
       COUNT(*) FILTER (WHERE i.importe IS DISTINCT FROM t.importe) AS importes_discrepantes
FROM hechos h JOIN interpretaciones i USING (etiqueta)
JOIN futbol.transferencia t USING (transfer_key);

-- N17: conservación de las membresías por transferencia en la vista instalada.
WITH origen AS (
    SELECT DISTINCT t.transfer_key, trim(n.valor) AS nacionalidad
    FROM staging.transferencias_limpias t
    CROSS JOIN LATERAL unnest(string_to_array(t.nationality, ',')) AS n(valor)
), vista AS (
    SELECT t.transfer_key, trim(n.valor) AS nacionalidad
    FROM futbol.v_transferencias_reconstruidas t
    CROSS JOIN LATERAL unnest(string_to_array(t.nationality, ',')) AS n(valor)
), faltantes AS (
    SELECT * FROM origen EXCEPT ALL SELECT * FROM vista
), adicionales AS (
    SELECT * FROM vista EXCEPT ALL SELECT * FROM origen
)
SELECT 'N17_membresias_por_transferencia' AS prueba,
       (SELECT COUNT(*) FROM origen) AS pares_originales,
       (SELECT COUNT(*) FROM vista) AS pares_reconstruidos,
       (SELECT COUNT(*) FROM faltantes) AS faltantes,
       (SELECT COUNT(*) FROM adicionales) AS adicionales;
-- Cuantificar también la diferencia entre recuperar un conjunto y la lista textual.
SELECT 'N17b_texto_nacionalidad' AS prueba, COUNT(*) AS comparadas,
       COUNT(*) FILTER (WHERE v.nationality IS DISTINCT FROM t.nationality) AS textos_distintos
FROM staging.transferencias_limpias t JOIN futbol.v_transferencias_reconstruidas v USING (transfer_key);
-- N18: determinantes plausibles ajenos a las claves de los catálogos.
WITH grupos(regla, variantes, filas) AS (
    SELECT 'nombre_jugador_a_url', COUNT(DISTINCT nombre_url), COUNT(*)
    FROM futbol.jugador GROUP BY nombre
    UNION ALL
    SELECT 'url_a_nombre_jugador', COUNT(DISTINCT nombre), COUNT(*)
    FROM futbol.jugador GROUP BY nombre_url
    UNION ALL
    SELECT 'url_a_jugador', COUNT(DISTINCT jugador_id), COUNT(*)
    FROM futbol.jugador GROUP BY nombre_url
    UNION ALL
    SELECT 'club_actual_a_ultimo', COUNT(DISTINCT jsonb_build_array(ultimo_club)), COUNT(*)
    FROM futbol.jugador GROUP BY club_actual
    UNION ALL
    SELECT 'nombre_liga_a_pais', COUNT(DISTINCT pais), COUNT(*)
    FROM futbol.liga GROUP BY nombre
    UNION ALL
    SELECT 'nombre_alias_a_club', COUNT(DISTINCT club_id), COUNT(*)
    FROM futbol.club_alias GROUP BY nombre
    UNION ALL
    SELECT 'rol_a_posicion', COUNT(DISTINCT nombre), COUNT(*)
    FROM futbol.posicion GROUP BY rol
)
SELECT 'N18_descriptores' AS prueba, regla, COUNT(*) AS grupos,
       COUNT(*) FILTER (WHERE filas > 1) AS determinantes_repetidos,
       COUNT(*) FILTER (WHERE variantes > 1) AS grupos_conflictivos
FROM grupos GROUP BY regla ORDER BY regla;
-- N19. Regla del antecedente publicado, contrastada con los importes de esta edición.
WITH tarifas AS (
    SELECT fee_texto AS texto, importe, count(*) AS filas
    FROM futbol.transferencia GROUP BY fee_texto, importe
), unidades AS (
    SELECT *, substring(texto FROM '[0-9]+[.]*[0-9]*') AS numero FROM tarifas
), calculo AS (
    SELECT *, CASE
        WHEN right(texto, 1) IN ('m','k') OR right(texto, 3) = 'Th.' THEN
            CASE WHEN numero ~ '^[0-9]+([.][0-9]*)?$' THEN
                numero::numeric / CASE WHEN right(texto, 1) = 'm' THEN 1 ELSE 1000 END
            END
        WHEN texto ILIKE '%free transfer%' THEN 0::numeric
    END AS calculado FROM unidades
)
SELECT 'N19_parser' AS prueba, count(*) AS estados,
       count(*) FILTER (WHERE importe IS DISTINCT FROM calculado) AS estados_distintos,
       coalesce(sum(filas) FILTER (WHERE importe IS DISTINCT FROM calculado), 0) AS filas_distintas
FROM calculo;
-- N20. Orden de nacionalidades, restauración propuesta y alfabeto de la clave.
WITH listas AS (
    SELECT DISTINCT player_id, nationality FROM staging.transferencias_limpias
), tokens AS (
    SELECT player_id, trim(n) AS nacionalidad, orden FROM listas
    CROSS JOIN LATERAL unnest(string_to_array(nationality, ',')) WITH ORDINALITY AS u(n, orden)
), marcas AS (
    SELECT player_id, nacionalidad FROM tokens GROUP BY player_id, nacionalidad
    HAVING count(DISTINCT orden) > 1
), ordenadas AS (
    SELECT player_id, string_agg(nacionalidad, ', ' ORDER BY orden) AS lista
    FROM tokens GROUP BY player_id
), hechos AS (
    SELECT s.*, trim(split_part(s.nationality, ',', 1)) IS DISTINCT FROM
                trim(split_part(v.nationality, ',', 1)) AS cambia_primera
    FROM staging.transferencias_limpias s JOIN futbol.v_transferencias_reconstruidas v USING (transfer_key)
)
SELECT 'N20_orden_y_clave' AS prueba, (SELECT count(*) FROM marcas) AS posiciones_ambiguas,
       count(*) FILTER (WHERE cambia_primera) AS eventos_con_primera_distinta,
       count(DISTINCT h.player_id) FILTER (WHERE cambia_primera) AS jugadores_afectados,
       count(*) FILTER (WHERE h.nationality IS DISTINCT FROM o.lista) AS textos_distintos_con_orden,
       count(*) FILTER (WHERE transfer_key !~ '^[1-9][0-9]*_[0-9]{4}_[sw]_[1-9][0-9]*_[1-9][0-9]*$') AS formato_invalido
FROM hechos h LEFT JOIN ordenadas o USING (player_id);
ROLLBACK;
