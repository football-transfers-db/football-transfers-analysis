-- A1. Evolución anual: distinguir importes ausentes y ceros.
SELECT year AS anio, count(*) AS fichajes,
       count(fee_cleaned) AS importes_conocidos,
       round(100.0*count(fee_cleaned)/count(*),2) AS cobertura_pct,
       round(sum(fee_cleaned),2) AS gasto_conocido_millones,
       round(avg(fee_cleaned),2) AS media_conocida_millones,
       round(sum(fee_cleaned)-lag(sum(fee_cleaned)) OVER (ORDER BY year),2) AS cambio_anual_millones
FROM futbol.v_transferencias_final GROUP BY year ORDER BY year;
-- A2. Principales flujos internacionales: excluir traslados domésticos.
WITH flujos AS (
    SELECT source_country AS origen,target_country AS destino,count(*) AS fichajes,
           count(fee_cleaned) AS importes_conocidos,round(sum(fee_cleaned),2) AS gasto_conocido_millones
    FROM futbol.v_transferencias_final WHERE source_country<>target_country GROUP BY 1,2
)
SELECT *,dense_rank() OVER (ORDER BY fichajes DESC) AS rango
FROM flujos ORDER BY fichajes DESC,origen,destino LIMIT 15;
-- A3. Balance financiero por liga: suma de salidas (ingresos) y llegadas (gasto).
WITH movimientos AS (
    SELECT source_league_id AS liga_id, fee_cleaned AS ingreso, NULL::numeric AS gasto, 'salida' AS lado
    FROM futbol.v_transferencias_final
    UNION ALL
    SELECT target_league_id, NULL::numeric,fee_cleaned,'entrada' FROM futbol.v_transferencias_final
), saldos AS (
    SELECT liga_id,count(*) FILTER(WHERE lado='entrada') AS entradas,count(*) FILTER(WHERE lado='salida') AS salidas,
           count(gasto) AS entradas_con_importe,count(ingreso) AS salidas_con_importe,
           sum(ingreso) AS ingresos,sum(gasto) AS gastos
    FROM movimientos GROUP BY liga_id
)
SELECT l.nombre AS liga,l.pais,entradas,salidas,entradas_con_importe,salidas_con_importe,
       round(ingresos,2) AS ingresos_conocidos,round(gastos,2) AS gastos_conocidos,
       round(ingresos-gastos,2) AS saldo_conocido,
       dense_rank() OVER (ORDER BY ingresos-gastos DESC NULLS LAST) AS rango
FROM saldos JOIN futbol.liga l USING(liga_id) ORDER BY rango,l.liga_id LIMIT 15;
-- A4. Prima sobre valor de mercado por edad y rol, solo fichajes positivos conocidos.
WITH grupos AS (
    SELECT CASE WHEN age<21 THEN '16-20' WHEN age<25 THEN '21-24' WHEN age<30 THEN '25-29' ELSE '30+' END AS edad,
           role AS rol,count(*) AS fichajes,
           round(avg(fee_cleaned-market_value),3) AS prima_media_millones,
           round((percentile_cont(0.5) WITHIN GROUP(ORDER BY fee_cleaned/market_value))::numeric,3) AS ratio_mediano
    FROM futbol.v_transferencias_final
    WHERE fee_cleaned>0 AND market_value>0 GROUP BY 1,2 HAVING count(*)>=30
)
SELECT *,dense_rank() OVER(PARTITION BY edad ORDER BY ratio_mediano DESC) AS rango_edad
FROM grupos ORDER BY edad,rango_edad,rol;
-- A5. Concentración de gasto conocido por liga receptora (participación acumulada).
WITH gastos AS (
    SELECT target_league_id AS liga_id,sum(fee_cleaned) AS gasto,count(fee_cleaned) AS conocidos
    FROM futbol.v_transferencias_final GROUP BY 1 HAVING sum(fee_cleaned)>0
)
SELECT l.nombre AS liga,l.pais,round(gasto,2) AS gasto_millones,conocidos,
       round(100*gasto/sum(gasto) OVER(),2) AS porcentaje,
       round(100*sum(gasto) OVER(ORDER BY gasto DESC,g.liga_id ROWS UNBOUNDED PRECEDING)/sum(gasto) OVER(),2) AS acumulado_pct
FROM gastos g JOIN futbol.liga l USING(liga_id) ORDER BY gasto DESC,g.liga_id LIMIT 15;
-- A6. Tipos de movimientos y cobertura económica por ventana.
SELECT year AS anio,transfer_period AS periodo,categoria_fee,count(*) AS movimientos,
       count(fee_cleaned) AS importes_conocidos,
       round(100.0*count(*)/sum(count(*)) OVER(PARTITION BY year,transfer_period),2) AS porcentaje_ventana
FROM futbol.v_transferencias_final GROUP BY 1,2,3 ORDER BY anio,periodo,movimientos DESC;
