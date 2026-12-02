# Paso 14. Justificación de normalización y límites del diseño actual

Proyecto: **Análisis del mercado internacional de fichajes de fútbol (2005-2024)**, Bases de Datos, ITAM.

## 1. Dictamen histórico del paso 14 (antes de 11)

**Estado final actualizado:** la migración 11 se ejecutó el 1 de diciembre de 2026 y la auditoría 12 confirmó todas sus comprobaciones. La clasificación del esquema inicial que sigue se conserva como diagnóstico histórico; para el dictamen final véase §16.

**La consulta 10 de `07_validacion.sql` devolvió 0 filas no reconstruidas y 0 filas espurias** en las 141,538 transferencias. El resultado compara 38 atributos tipados con multiplicidades. También se recuperaron las 181,482 membresías transferencia–nacionalidad y los nueve deltas dentro de 10⁻⁶. Al comparar literalmente las listas de nacionalidades, 18,747 textos difieren. La vista las ordena y vuelve a unir con coma y espacio.

**La reconstrucción y la 4NF tienen veredictos distintos.** Bajo las ecuaciones del calendario histórico, `ventana_transferencia` alcanza 3NF. Si el importe se define como una interpretación fija del texto, `transferencia` alcanza 2NF. En `jugador`, la hipótesis adicional nombre→nombre_url daría también 2NF si se confirma como regla de formación de la URL. En las otras nueve tablas las reglas de la sección 13 justifican 4NF bajo los contratos indicados. Las consultas ya se ejecutaron. Para acreditar 4NF en todo el esquema falta resolver estos tres contratos y, donde corresponda, aprobar la corrección física.

La revisión usó el catálogo instalado y los dos sentidos de la comparación en una instantánea `REPEATABLE READ READ ONLY` de PostgreSQL 18.6, base `football_transfers`, acceso por `localhost:5423`, puerto interno 5432. El servidor marcó `2026-11-20 17:52:37.571554+00` al inicio de la ejecución final. Es la marca del servidor. La transacción terminó en `ROLLBACK`. Los resultados por consulta y el procedimiento reproducible están en la sección 14.

## 2. Fuentes y reglas de interpretación

La referencia principal es `Normalizacion_.pdf`, material del profesor, 255 páginas, localizado en `~/Downloads/Bases de datos/Temas/`. Se revisaron particularmente:

| Concepto | Referencia en el material |
|---|---|
| DF como reglas de todas las instancias legales | p. 55, definición 4.1 |
| Axiomas de Armstrong | p. 63, definición 4.8 |
| Clausura y algoritmo | pp. 73-78, proposición 4.19, algoritmo 4.20, teorema 4.23 |
| Heath | p. 109, teorema 6.4; p. 117, corolario 6.6 |
| Preservación | parte 6, definición 6.9 |
| 1NF y grupos repetidos | parte 7, especialmente pp. 133-137 |
| 3NF y BCNF | pp. 152-153 y 163 |
| DMV, trivialidad y Fagin | pp. 204, 209 y 212-214, teorema 9.6 |
| Definición de 4NF y relación con BCNF | pp. 217-218 |
| Algoritmo de descomposición en 4NF | pp. 223-224 |

La copia local de referencia `Normalizacion.pdf` tiene 236 páginas y su paginación difiere de la edición de 255 indicada arriba. En la copia local corresponden las páginas 195–197 al teorema de Fagin y 200–201 a 4NF y su implicación de BCNF. La etapa 3 pide identificar las DF y DMV no triviales en el README, justificar el diseño hasta 4NF, presentar un diagrama entidad–relación y documentar los scripts. Rúbrica del proyecto, p. 3 (material local, no distribuido en GitHub).

En la revisión inicial se contrastaron los scripts 01–09 con las columnas, claves, restricciones, índices únicos, vistas y funciones de PostgreSQL. Las discrepancias de archivos descritas a continuación corresponden a aquella copia, no al commit 02f5588; los scripts 07–09 de dicho commit ya incluyen las definiciones y pruebas recuperadas. `08_integridad.sql` contiene el validador de una transferencia. `09_pruebas_integridad.sql` ocupa cero bytes en esta copia. La base sí tiene los ocho triggers del paso 13. El archivo 07 contiene dos definiciones de vistas de reconstrucción y el servidor contiene, además, `futbol.v_transferencias_final`. La diferencia afecta la replicación del proyecto desde el repositorio. La evidencia de la auditoría procede de consultas de lectura.

Se emplean tres etiquetas:

- **S: semántica/contrato.** Regla explícita que define las instancias admisibles. Cuando se propone adoptar una convención, se indica que aún es condicional.
- **E: empírica.** Propiedad observada en esta instancia mediante SQL. Un resultado sin conflictos no implica una regla universal. Un contraejemplo sí refuta una DF o DMV propuesta para una clase de instancias que incluya esos datos.
- **D: deducida.** Consecuencia lógica de las premisas S mediante Armstrong o los resultados de descomposición. Su validez hereda las condiciones de esas premisas.

## 3. Relación original de 48 atributos

Sea `R₀ = (U₄₈, Σ)` el esquema de la tabla de origen. El universo exacto, en el orden del CSV y del script de staging, es:

```text
U₄₈ = {
  01 player_name,              02 player_url_name,
  03 player_id,                04 date_of_birth,
  05 age,                      06 nationality,
  07 role,                     08 position,
  09 source_country,           10 source_league,
  11 source_league_id,         12 source_club,
  13 source_club_id,            14 source_club_n_players,
  15 source_club_foreigners,    16 source_club_avg_age,
  17 source_club_avg_mv,        18 source_club_tot_mv,
  19 target_country,           20 target_league,
  21 target_league_id,          22 target_club,
  23 target_club_id,            24 target_club_n_players,
  25 target_club_foreigners,    26 target_club_avg_age,
  27 target_club_avg_mv,        28 target_club_tot_mv,
  29 transfer_period,          30 year,
  31 timestamp,                32 season,
  33 adjusted_season,          34 market_value,
  35 fee,                      36 fee_cleaned,
  37 current_club,             38 last_club,
  39 delta_n_players,          40 delta_foreigners,
  41 delta_avg_age,            42 delta_avg_mv,
  43 delta_tot_mv,             44 delta_source_avg_age,
  45 delta_target_avg_age,     46 delta_source_avg_mv,
  47 delta_target_avg_mv,      48 transfer_key
}
```

Los números son etiquetas del diccionario, no parte del nombre del atributo. `timestamp` es aquí un identificador de ventana como `2016_s`, no una fecha exacta de transferencia.

En `staging.transferencias_raw` todos los dominios SQL son TEXT. Un CSV no trae por sí mismo un conjunto formal de DF; la unicidad observada no equivale a una restricción declarada. Para aplicar la teoría se diferencia:

- **R₀ textual:** los 48 campos tal como fueron importados; `nationality` puede tratarse como un texto escalar completo.
- **Q₃₉ canónica:** resultado tipado de la limpieza existente, sin las nueve diferencias ni `categoria_fee`. Tiene 39 atributos; mantiene `nationality` como lista textual.
- **R₁ expandida:** versión de Q₃₉ con una nacionalidad individual por tupla. Conserva 39 nombres de columnas, pero cambia el dominio de `nationality` y la cardinalidad. No es una proyección de Q₃₉.
- **R₄₈ canónica reconstruida:** Q₃₉ más las nueve diferencias recalculadas. No se promete igualdad textual con R₀ ni igualdad decimal exacta con los artefactos binarios serializados por el autor.

La vista `staging.transferencias_limpias` tiene 40 atributos: `48 - 9 + 1`; el adicional es `categoria_fee`. La vista reconstruida básica del script 07 tiene 39. La consulta 10 compara **38**, al excluir también la nacionalidad textual y la categoría. Nacionalidades y diferencias requieren comprobaciones independientes.

### NULL y teoría clásica

Las definiciones de Armstrong, Heath y Fagin usadas en el curso operan sobre relaciones como conjuntos, con igualdad ordinaria y sin el marcador SQL NULL. Aquí los valores conocidos se analizan en esa teoría. Para atributos opcionales, las pruebas de conservación se interpretan sobre una representación de estado reportado `Valor(v)` / `Ausente`, sin afirmar que `Ausente` sea el valor real desconocido.

Esta elevación es una convención matemática de representación. No convierte la lógica ternaria de SQL en igualdad clásica. Los determinantes de los cortes principales son identificadores no nulos, según el catálogo instalado. Una eventual descomposición por `fee_texto`, que sí admite NULL, necesita tratamiento explícito del caso ausente; un `JOIN` ordinario por NULL perdería filas.

Las consultas nuevas usan tuplas JSON, `IS DISTINCT FROM`, `EXCEPT ALL` y comprobaciones de nulos. `COUNT(DISTINCT importe)` a secas ignoraría los NULL y podría ocultar un conflicto entre un importe reportado y uno ausente. Tampoco se reemplazan desconocidos por cero. El CSV inspeccionado contiene 13 campos `fee` vacíos y 75,472 `fee_cleaned` vacíos; el motor de importación puede representarlos como NULL o texto vacío. La vista existente aplica `NULLIF(TRIM(...),'')` a ambos.

## 4. Dependencias: premisas, observaciones y exclusiones

Abreviaturas: `T=transfer_key`, `P=player_id`, `W=timestamp`, `Cₒ=source_club_id`, `C𝒹=target_club_id`, `N=nacionalidad individual`, `L=nationality como lista textual`.

### 4.1 Conjunto base F_base

F_base es una base de premisas agrupadas por significado. La regla de identidad tiene un lado derecho compuesto y contiene atributos deducibles por otras reglas. Las clausuras no requieren una cubierta mínima con un solo atributo por lado derecho. Las siguientes premisas definen el modelo escalar utilizado para las clausuras. Son contratos de un archivo histórico y de su representación, no leyes universales del mercado de fichajes:

| Regla | Tipo y alcance |
|---|---|
| `T → U₄₈` | S: un identificador de transferencia identifica un registro completo; E: 141,538 identificadores únicos en el archivo. Para R₁ debe quitarse N del RHS. |
| `P → player_name, player_url_name, date_of_birth, position, L, current_club, last_club` | S condicional: una ficha canónica por jugador en este corte histórico; E: cero conflictos. Posición, nombre y nacionalidades no son hechos inmutables para todo tiempo. |
| `position → role` | S condicional: cada posición pertenece a un rol en la taxonomía usada; E: cero conflictos. |
| `source_league_id → source_league, source_country` | S: descriptor de liga en el corte; E: sin conflictos al unificar ambos lados. |
| `target_league_id → target_league, target_country` | Misma regla bajo otro renombrado de atributos. |
| `W → year, transfer_period, season, adjusted_season` | S condicional: descriptor único de cada ventana según las convenciones del archivo; E: sin conflictos. |
| `P W Cₒ C𝒹 → T` | D si se adopta `T=g(P,W,Cₒ,C𝒹)` como contrato de codificación; E: cero diferencias contra la concatenación observada. La base no impone esta codificación, como muestra N00. |

La codificación observada es `P || '_' || W || '_' || Cₒ || '_' || C𝒹`. Que sea una función da la DF hacia T; su inyectividad requiere delimitar dominios y formato, por ejemplo identificadores decimales y una ventana `YYYY_[sw]`. Un ejemplo coincidente no demuestra la inyectividad para cadenas arbitrarias. La unicidad de T y la regla de codificación juntas excluyen dos registros distintos con la misma K. En un sistema que permitiera varios eventos reales del mismo jugador entre los mismos clubes en la misma ventana, K necesitaría una fecha exacta o un identificador de evento adicional.

No se presume `player_url_name → P`, `player_name → P`, `club_name → club_id` ni `league_name → league_id`: no hay contrato que garantice esas inversas.

### 4.2 Nacionalidad y DMV

La premisa adicional **S_N** dice: el conjunto de nacionalidades reportado para un jugador corresponde a un mismo corte y no depende de cuál de sus transferencias se consulte. En R₁ se expresa:

$$
P\twoheadrightarrow N.
$$

Para `Z = U(R₁) - {P,N}`, si `r₁` contiene `(p,n₁,z₁)` y `(p,n₂,z₂)`, S_N exige también `(p,n₁,z₂)` y `(p,n₂,z₁)`. No es `P → N`: 10,814 jugadores tienen más de una nacionalidad en el archivo. La DF `P → L` de la representación con lista y la DMV `P ↠ N` de la representación expandida pertenecen a esquemas distintos.

En R₁ los atributos distintos de N están fijados por T. Por eso basta usar T para representar el resto del evento al contrastar la DMV dentro de cada P. La expansión **por cada fila original**, seguida del chequeo del producto de nacionalidades y transferencias por jugador, no encontró conflictos. Esto respalda S_N en esta instancia. Construir primero el producto de todas las nacionalidades de un jugador con todas sus transferencias y luego comprobarlo habría sido circular; no se usó ese método.

Por replicación, toda DF `X → Y` implica `X ↠ Y`; esta deducción corresponde a la proposición 9.4 del curso. La trivialidad depende del universo: `P ↠ N` es no trivial en R₁, pero es trivial en la relación binaria `{P,N}` porque ambos lados cubren su universo.

No se postula independencia entre los cinco indicadores de club, entre origen y destino, ni entre alias, liga y observación. Contener varios hechos o tener varias FKs no basta para establecer una DMV.

### 4.3 Reglas temporales adicionales, separadas de F_base

Sean `A=anio`, `B=periodo`, `E=temporada`, `H=temporada_ajustada`, `W=ventana_id`. Las 40 ventanas observadas cumplen:

```text
W = texto(A) || '_' || (Summer ? 's' : 'w')
E = texto(A) || '/' || texto(A+1)
H = Summer ? texto(A-1)||'/'||texto(A)
             : texto(A)||'/'||texto(A+1)
```

Estas fórmulas son **E**; la descripción pública del autor no especifica por completo sus algoritmos. Al adoptarlas explícitamente como contrato del modelo temporal del archivo pasan a ser premisas **S_temporal**. No se generalizan a todos los calendarios de las ligas del mundo.

De ellas se deducen `A → E`, `E → A`, `AB → W`, `HB → A` y `AH → B`, además de `W → ABEH`. Por ejemplo, dados A y H se distingue si H inicia en A-1 o en A, y por ello se recupera B. Las claves temporales mínimas son exactamente:

$$
\{W\},\quad\{A,B\},\quad\{E,B\},\quad\{H,B\},\quad\{A,H\},\quad\{E,H\}.
$$

Un atributo temporal por sí solo, salvo W, no determina toda la ventana; los pares `{A,E}` son redundantes por la biyección A↔E. Los otros cinco pares anteriores sí reconstruyen W. Toda clave sin W debe contener un par de esos cinco: esta observación prueba que la lista es exhaustiva bajo estas reglas. La lectura formal de esta tabla cambia cuando se incorporan estas premisas; no se mezclan sus claves con las de F_base sin advertirlo.

### 4.4 Importe y métricas: hipótesis que no deben promoverse sin contrato

`fee_texto → importe` tiene cero grupos conflictivos en el CSV al contar también el estado ausente. La etiqueta «importe limpiado» sugiere una posible función de interpretación, pero no publica un parser completo. Se conserva como **E / S_fee condicional**. Si un parser fijo, unidades y política de ausencia determinan siempre el resultado, la DF es semántica. Bajo ese contrato, varias transferencias con `free transfer` tienen el mismo importe cero: `fee_texto` no es superclave y la redundancia impide 3NF, BCNF y 4NF en `transferencia`. No se concluye esa DF solo porque el conteo sea cero.

Respecto de clubes, `club_id, ventana_id → estadísticas` está refutada en 11,018 grupos. No se elige una variante arbitraria. También están refutadas las posibles reglas `jugadores, valor_total → valor_promedio` (7 grupos) y `jugadores, valor_promedio → valor_total` (1,363 grupos), bajo los valores numéricos reportados en esta auditoría. El producto exacto `jugadores × valor_promedio = valor_total` falla en 37,688 de 40,835 observaciones distintas con tolerancia 10⁻⁶. Este último chequeo, por sí solo, refuta la ecuación exacta; los otros dos chequeos son los que refutan las DF correspondientes. No se confunden ambas cosas.

## 5. Armstrong: clausuras y claves candidatas

Se usan reflexividad (`Y⊆X ⇒ X→Y`), aumento (`X→Y ⇒ XZ→YZ`) y transitividad (`X→Y, Y→Z ⇒ X→Z`). Unión y descomposición se derivan de esos tres axiomas. El algoritmo inicia `X⁺=X` y agrega RHS de reglas cuyo LHS ya está incluido, hasta llegar a un punto fijo.

### 5.1 Relación escalar original bajo F_base

| Determinante | Clausura bajo F_base | Tamaño |
|---|---|---:|
| `∅` | `∅` | 0 |
| `P` | `{P, player_name, player_url_name, date_of_birth, position, role, L, current_club, last_club}` | 9 |
| `W` | `{W, year, transfer_period, season, adjusted_season}` | 5 |
| `T` | `U₄₈` | 48 |
| `K=P W Cₒ C𝒹` | `U₄₈` | 48 |
| `K−{P}` | `{Cₒ,C𝒹} ∪ W⁺` | 7 |
| `K−{W}` | `{Cₒ,C𝒹} ∪ P⁺` | 11 |
| `K−{Cₒ}` | `{C𝒹} ∪ P⁺ ∪ W⁺` | 15 |
| `K−{C𝒹}` | `{Cₒ} ∪ P⁺ ∪ W⁺` | 15 |

Las mismas dos claves se obtienen en Q₃₉ bajo la restricción de F_base a sus atributos, con clausuras completas de tamaño 39. Agregar las nueve reglas de cálculo de diferencias solo añade deltas al lado derecho. S_fee solo añade el importe. Una eventual regla nombre→nombre_url solo añade el descriptor de URL. Ninguna de estas reglas produce P, W, Cₒ, C𝒹 o T, de modo que se mantiene el argumento de exhaustividad para las claves de F_base. S_temporal sí puede producir W desde otros atributos (§5.3).

**Derivación de K:**

1. `K→K`, por reflexividad.
2. `K→T`, por la premisa de codificación.
3. `T→U₄₈`, por el contrato de identidad.
4. `K→U₄₈`, por transitividad.
5. Cada clausura de K sin un componente omite ese componente y no alcanza T: K es mínima.

**Exhaustividad:** una clave que contenga T no puede ser mínima salvo `{T}`. En una clave que no contenga T, los atributos P, W, Cₒ y C𝒹 deben estar inicialmente: la única regla que puede producirlos es `T→U`, y T solo se obtiene al tenerlos todos. Por tanto contiene K; K ya es mínima. Las únicas claves candidatas de este esquema **bajo F_base** son `{T}` y K. No se afirma que se hayan enumerado todas las combinaciones accidentalmente únicas del dataset.

### 5.2 Minimalidad empírica, evidencia independiente

| Conjunto probado | Grupos con duplicados | Filas excedentes |
|---|---:|---:|
| K completa | 0 | 0 |
| K sin P | 11,442 | 14,166 |
| K sin W | 7,102 | 7,381 |
| K sin Cₒ | 563 | 572 |
| K sin C𝒹 | 532 | 539 |

Cada subconjunto propio está contenido en alguno de los cuatro triples. Si un triple ya presenta dos transferencias indistinguibles por sus atributos, un subconjunto suyo tampoco puede distinguirlas. Esto demuestra la minimalidad de la clave de la **instancia**; N04 obtuvo estos conteos en la vista limpia de PostgreSQL y N15 encontró cero duplicados de K al reconstruir ambos clubes desde las tablas físicas. Su unicidad en instancias futuras depende del contrato de la sección 4.1.

### 5.3 Cambio de claves al atomizar nacionalidad

En R₁, `T→U−{N}`, pero T ya no determina una nacionalidad individual. Las claves, bajo F_base adaptado y S_N, son `{T,N}` y `K∪{N}`. N debe estar inicialmente porque no hay DF que lo produzca; la DMV no elige un único N. Sus clausuras funcionales son completas, y quitar N o un componente necesario de K impide completarlas. En particular, Armstrong no se usa como un sistema completo de inferencia mixta de DF y DMV.

Si se agregan las reglas S_temporal, las claves de la relación escalar pasan a ser `{T}` y `{P,Cₒ,C𝒹} ∪ V`, para cada una de las seis claves temporales V de la sección 4.3: siete claves en total. En la expansión se agrega N a cada una. K sigue siendo mínima: que aparezcan otras claves de representación temporal no vuelve prescindible un atributo de K.

## 6. Transformaciones desde 1NF hasta 4NF

Esta es una reconstrucción lógica de las transformaciones ya implementadas y de los cortes todavía necesarios. No es una instrucción para repetir la carga ni para alterar el diseño durante esta entrega.

### 6.1 Primera forma normal

Si el dominio de `nationality` es TEXT completo, una cadena con comas es un valor escalar de ese dominio: la presencia de comas no demuestra por sí sola que una relación SQL esté fuera de 1NF. Para el dominio de negocio «nacionalidad individual», sin embargo, esa celda codifica una colección y dificulta expresar la membresía. Se explicita ese cambio de modelo y se aplica `UNNEST(STRING_TO_ARRAY(...))` con `TRIM`, en SQL, para obtener una nacionalidad por tupla.

Esta expansión cambia dominios y número de tuplas, y descarta el orden y las repeticiones de la lista. No es una proyección ni conserva necesariamente el texto original. Las columnas source/target son roles fijos, no una lista de longitud variable; pasarlas a filas es otra transformación de representación, no una consecuencia obligada de 1NF.

### 6.2 Segunda forma normal

La forma normal exige ausencia de dependencias parciales de atributos no primos respecto de **todas** las claves candidatas. Tener una PK de una columna no autoriza ignorar otras claves.

En R₁ hay claves `{T,N}` y `K,N`. Las fichas del jugador dependen de P, un subconjunto de la segunda; los descriptores temporales dependen de W. Se extraen por cortes de Heath sus proyecciones con P o W. Los descriptores de ligas también se separan por sus identificadores; su anomalía puede ser transitiva respecto de la clave, no se presenta erróneamente como una dependencia parcial de K cuando `league_id` no es componente de K.

Para exponer una ruta formal coherente, después de extraer descriptores se puede cortar por `K→atributos_del_evento`, conservando en el residuo `B(P,W,Cₒ,C𝒹,N)`. La otra proyección E contiene K, T y los hechos del evento, sin N. Este corte de Heath quita la dependencia parcial de los hechos del evento respecto de `K,N`. La única clave de B es el conjunto de todos sus atributos y permite mostrar después el paso propio de 4NF.

### 6.3 Tercera forma normal

La condición usada es: para cada DF no trivial `X→A`, X es superclave o A es primo.

La ficha del jugador se divide en `jugador(...,posicion,...)` y `posicion(nombre,rol)` por `position→role`, evitando copiar el rol por jugador. Las ligas se separan de las participaciones del club. Los países y las nacionalidades individuales se materializan como catálogos de un atributo, con FKs de inclusión.

El mismo criterio obliga a revisar la conversión de importes. Si S_fee se admite, hay una dependencia transitiva `T→fee_texto→importe` y no se puede afirmar 3NF de `transferencia`. Si solo se admite el contrato base del evento, esa DF adicional no forma parte de la demostración y la clasificación queda condicionada a aclararla.

### 6.4 BCNF

BCNF elimina la excepción de los atributos primos. Bajo S_temporal, `anio→temporada` tiene determinante no superclave, aunque ambos atributos sean primos: por ello `ventana_transferencia` está en 3NF y no en BCNF. Es un contraejemplo formal a la afirmación de 4NF de las doce relaciones bajo esa convención.

Un corte conceptual de Heath produce `Anio(A,E)` y `VentanaCore(W,A,B,H)`. En la primera, A y E son claves; en la segunda, las DF no triviales del modelo temporal salen de W o de los pares AB, AH y HB, que son claves. Ambas son BCNF y, bajo este modelo de dependencias de clave sin independencias adicionales, 4NF. Otra posibilidad sería almacenar solo W y derivar los cuatro descriptores mediante una vista y un contrato de formato. **Son propuestas; no se ejecutó ningún cambio.**

En el residuo B de la sección 6.2, bajo F_base no quedan DF no triviales: sin T, descriptores ni importes, ninguna parte propia de `{P,W,Cₒ,C𝒹,N}` determina otros atributos. B está en BCNF, pero la DMV de nacionalidad todavía impide 4NF.

### 6.5 Cuarta forma normal

Para toda DMV no trivial `X↠Y` implicada por Σ debe cumplirse `X→U`. En B, `P↠N` es no trivial y P no es superclave: un jugador puede tener varias transferencias. Por Fagin se divide sin pérdida en `JN(P,N)` y `M(P,W,Cₒ,C𝒹)`. JN es una relación binaria de membresía. M es la proyección del esqueleto de transferencias; no necesita almacenarse por separado si ya se recupera de E.

La implementación guarda JN en `jugador_nacionalidad` y los eventos mediante `transferencia` y sus dos participaciones. Esto explica la parte de la descomposición que elimina una DMV independiente. No demuestra que los problemas temporales o de importes se hayan resuelto en las tablas actuales.

## 7. Aplicación formal de Heath

Sea r una instancia de universo U y supóngase `Σ⊨X→Y`. Sean:

$$
U_1=X\cup Y,\qquad U_2=(U-Y)\cup X.
$$

Heath establece `r = π_U₁(r) ⋈ π_U₂(r)`.

**Prueba.** Toda tupla de r aparece en el join natural de sus proyecciones. Para la otra contención, sea t una tupla del join: toma `XY` de una tupla t₁ y lo restante de t₂, que coinciden en X. La DF obliga a que coincidan en Y; por ello t coincide con t₂ en todo U y pertenece a r. No aparecen tuplas espurias. Aplicar este argumento sucesivamente preserva la igualdad por inducción.

| Corte | X | Y separado | Justificación |
|---|---|---|---|
| Ficha del jugador | P | nombre, URL, nacimiento, posición, rol y estados del corte; L solo antes de expandir | Contrato de ficha canónica; los demás atributos permanecen con P en el residuo. |
| Taxonomía | position | role | Corte dentro de la ficha anterior. P→rol se obtuvo de P→posición y posición→rol. |
| Ventana | W | year, period, season, adjusted_season | Descriptor de ventana; no acredita la FN interna de la proyección resultante. |
| Liga por cada rol | league_id de ese rol | league, country | Se aplica separadamente con renombrado para origen y destino. |
| Evento frente a nacionalidad expandida | K | restantes hechos del evento, incluido T | Deja B(K,N); nacionalidad se separa por Fagin. |
| Corrección temporal propuesta | A | E | Válido únicamente bajo S_temporal; no implementado. |

Usar el mismo catálogo `liga` para origen y destino requiere dos renombrados/alias SQL. Un `NATURAL JOIN` sin esos renombrados mezclaría los roles y no corresponde a esta prueba.

## 8. Aplicación formal de Fagin

En R₁, o en el residuo B que conserva P y N, sean `X={P}`, `Y={N}` y `Z=U−XY`. El teorema 9.6 del curso, teorema 1 de Fagin, establece:

$$
r\models P\twoheadrightarrow N
\iff
r=\pi_{PN}(r)\bowtie\pi_{PZ}(r).
$$

**De la DMV a la igualdad:** una tupla del join combina `(p,n)` de alguna t₁ y `(p,z)` de alguna t₂. S_N garantiza la tupla `(p,n,z)`; por tanto pertenece a r. La inclusión opuesta siempre vale para proyecciones.

**De la igualdad a la DMV:** dadas `(p,n₁,z₁)` y `(p,n₂,z₂)`, sus proyecciones contienen `(p,n₁)` y `(p,z₂)`. El join, igual a r por hipótesis, contiene `(p,n₁,z₂)`. Invertir el par da la otra combinación. Se satisface la definición de DMV.

Se preservan conjuntos de nacionalidades, no el orden textual. La prueba necesita que cada transferencia del universo reconstruido tenga una lista no vacía; para una lista ausente, una expansión mediante `CROSS JOIN UNNEST` podría eliminar la transferencia. La consulta N11 verificó esa condición para esta instancia. Si aparecieran casos ausentes, habría que conservar el evento por separado y definir explícitamente su reconstrucción opcional, sin inventar una nacionalidad.

## 9. Identificadores, derivados y cambios de representación

### 9.1 Alias y observaciones: extensión conservativa

Sea `A_nat=(club_id,nombre)` y `O_nat=(club_id,ventana_id,jugadores,extranjeros,edad_promedio,valor_promedio,valor_total)`. La carga asigna un `alias_id` a cada tupla distinta A_nat y un `observacion_id` a cada tupla distinta O_nat.

La transformación es reversible si cada mapa es biyectivo sobre las tuplas representadas: `alias_id↔A_nat` y `observacion_id↔O_nat`. La PK y los UNIQUE sobre atributos naturales no nulos del catálogo hacen que la consulta de una tupla natural tenga como máximo un ID y que un ID tenga un único contenido; la carga y las FKs aportan existencia para las participaciones cargadas.

Primero se **extiende** la relación de hechos con esos identificadores; después se aplican proyecciones de Heath porque cada ID determina su descripción. Descartar el identificador tras volver a unir recupera la tupla natural. Los IDs nuevos no existían en U₄₈, por lo que no sería correcto llamar a todo el procedimiento una descomposición por proyección del CSV.

El natural O_nat completo funciona como clave alternativa bajo el contrato de identidad de observación. No se afirma que cada observación describa un instante real único: el archivo no ofrece suficiente procedencia para resolver las variantes. Que una firma numérica sea única en la muestra tampoco la convierte en identidad semántica del club.

### 9.2 Origen y destino como filas

Una vez extendida E con los IDs por rol y separados sus descriptores, se proyecta por T en la cabecera `(T,P,W,edad,valor,fee,importe)` y el hecho ancho `(T,aliasₒ,ligaₒ,obsₒ,alias𝒹,liga𝒹,obs𝒹)`. T determina la cabecera, así que la intersección {T} satisface Heath. Los clubes naturales se recuperan por los mapas de la sección 9.1.

La transformación usa dos selecciones y renombrados de columnas seguidos de `UNION ALL`, agregando `lado∈{origen,destino}`. Su inversa pivota por `(transfer_key,lado)`. Para que sea biyectiva se necesitan exactamente dos participaciones por transferencia, una por lado; unicidad de `(T,lado)`; y consistencia entre club de alias, club de observación y ventana del evento.

La PK garantiza «a lo sumo una» por lado; no garantiza «al menos una». Las FKs aisladas tampoco establecen las igualdades entre tablas. Las cuatro restricciones diferidas del catálogo llaman al validador y N14 contó cero incumplimientos. Esas reglas son restricciones de inclusión, cardinalidad y compatibilidad entre relaciones, no una prueba automática de 4NF de `transferencia_club`.

### 9.3 Nueve atributos derivados

Los primeros cinco delta se calculan como destino menos origen para jugadores, extranjeros, edad promedio, valor promedio y valor total. Los otros cuatro son edad del jugador menos edad promedio de cada club, y valor de mercado del jugador menos valor promedio de cada club. Bajo el contrato de estas expresiones, sus operandos determinan funcionalmente el resultado.

Eliminar las columnas es una proyección, pero devolverlas necesita **evaluar funciones**. Heath por sí solo no añade un atributo que ya no se almacena. La reconstrucción es exacta en el modelo canónico de esas expresiones; respecto del archivo original, N12 comprueba diferencia numérica ≤10⁻⁶ y concordancia de ausencia. Ese margen no demuestra igualdad literal ni constituye una relación de equivalencia transitiva para toda aritmética posible.

`categoria_fee` también es un atributo derivado mediante CASE de la vista existente. No es uno de los 48 atributos originales ni un hecho adicional perdido por la descomposición.

## 10. Descomposición sin pérdida: qué se demuestra

La afirmación formal es condicional: para toda instancia canónica que satisfaga F_base, S_N, los mapas biyectivos, la existencia de participantes/nacionalidades y las reglas de compatibilidad, la reconstrucción de sus hechos tipados y conjuntos de nacionalidades no pierde ni inventa información.

La prueba se compone de cuatro resultados:

1. Los cortes de Heath y Fagin conservan la relación expandida mediante las igualdades demostradas; la composición es sin pérdida por inducción.
2. Las extensiones con IDs de alias/observación son reversibles por sus mapas biyectivos.
3. La representación con `lado` tiene una inversa única bajo la cardinalidad y compatibilidad establecidas.
4. Las diferencias se obtienen de funciones declaradas sobre los hechos recuperados. Nacionalidad se vuelve a expresar como conjunto; los textos se comparan en su representación canónica.

La reconstrucción física requiere joins explícitos con los roles de origen/destino, además de un agregado de nacionalidades o su representación separada. No es un join natural ciego entre las doce tablas: algunas tienen roles compartidos y los catálogos unarios aportan inclusiones de dominio.

La consulta 10 devolvió (0,0) con `EXCEPT ALL` en ambos sentidos. N11 y N17 verificaron nacionalidades, N12 las diferencias numéricas, N14 la compatibilidad y N02 las cardinalidades. Para los nueve deltas cada comparación abarcó 141,538 filas. El mayor error absoluto fue 10⁻¹³. La equivalencia canónica se refiere a los conjuntos de nacionalidades y a los valores derivados según sus fórmulas. Quien necesite la grafía, el orden de origen o los decimales exactos publicados debe recurrir a `staging.transferencias_raw` o al CSV.

La limpieza anterior (`TRIM`, casteos y normalización de listas) identifica representaciones textuales distintas. Por eso el resultado es sin pérdida respecto del modelo canónico acordado, no respecto de cada byte del CSV. El original permanece disponible sin modificaciones como evidencia de procedencia.

## 11. Preservación de dependencias

Para una descomposición por proyecciones `D={U₁,…,Uₙ}`, sea `Fᵢ=π_Uᵢ(F⁺)` y `G=⋃Fᵢ`. La preservación funcional exige `G⁺=F⁺` sobre el universo original. Basta comprobar que cada regla de una cobertura de F se derive de G, pero no basta con que un trigger externo la compruebe. Para transformaciones con nuevos atributos se debe explicitar el mapeo a la representación original antes de comparar dependencias.

| Dependencia o regla original | Tratamiento en el diseño |
|---|---|
| `position→role` | Se verifica localmente con la clave natural de `posicion`, bajo el contrato de taxonomía. |
| `league_id→nombre,pais` | Local a `liga`; el uso en ambos roles necesita FKs y renombrado. |
| Descriptor de jugador por P | Local a `jugador`; el rol se deriva por transitividad a través de `posicion`. La lista se sustituye por membresía, no por una DF a nacionalidad individual. |
| `W→descriptores_temporales` | Local a `ventana_transferencia`. Su preservación no implica que esa tabla esté en 4NF. |
| `P↠N` | La independencia se representa al mantener membresías y eventos separados. La DMV binaria es trivial y no basta por sí sola para asegurar cobertura de todos los eventos si faltan membresías. |
| `T→hechos del evento` | Local para la cabecera. Los descriptores del jugador y la ventana se obtienen por transitividad. Para los dos clubes intervienen la clave (T,lado), la cobertura de ambos roles y las claves de los catálogos. |
| `K→T` | **Las claves locales permiten duplicar K.** Los cuatro componentes están distribuidos; hace falta contrato de codificación o validación del join. N15 comprueba solo la instancia actual. |
| Igualdad club(alias)=club(observación), igualdad de ventanas y dos lados | Reglas entre tablas; no se deducen de las FKs individuales. Requieren las restricciones/triggers reales. |
| Definición de cada delta | Se preserva mediante expresiones de la vista, no como una DF validada en una tabla almacenada con sus operandos. |
| Conversión de importes | Si S_fee es obligatoria, debe preservarse mediante un único parser/representación o una relación adecuada; la tabla instalada permite variaciones por transferencia. |
| Posible derivación nombre→nombre_url | Los atributos están juntos en jugador y la PK permite URLs distintas para jugadores homónimos. Si se adopta la regla, el corte propuesto en §14 la preserva localmente. |
| Ecuaciones temporales | La PK sobre W no obliga a cumplirlas. Una fila puede tener un descriptor arbitrario y aun satisfacer las claves declaradas. |

**Contraejemplo formal a la preservación local de K→T:** en un modelo sintético, se crean dos identificadores T₁ y T₂ con el mismo jugador P y ventana W. Para cada uno se guardan dos participaciones con los mismos clubes de origen/destino, alias, ligas y observaciones compatibles. Las PK, UNIQUE y FKs guardadas permiten las filas; también satisfacen cardinalidad de lados e igualdad de clubes/ventanas. Sin una regla adicional de codificación, ambas transferencias tienen la misma K y distinto T. Este es un contraejemplo lógico sobre las restricciones documentadas; se contrastó con las cuatro funciones de N00. El validador instalado comprueba lados, club y ventana, y los índices únicos tampoco cubren K. El ejemplo es legal respecto de estas restricciones e infringe la regla de codificación del origen. No requirió insertar filas.

Por tanto, no se puede afirmar preservación total de todas las reglas del origen mediante las DF locales. La reconstrucción sin pérdida y la preservación son propiedades distintas.

## 12. Auditoría preliminar del CSV y testigos contrastados

Archivo inspeccionado: `data/raw/football_transfers_data.csv`.

SHA-256: `8ddbd31ce030a7718545a07dc2a58cb31590b51dda60ee339ccd459a0bef1b9d`.

La auditoría preliminar usó Python únicamente para leer registros CSV sin alterar sus campos y cargarlos en una tabla **en memoria** de SQLite; todas las conversiones, `TRIM`, separación de nacionalidades, agrupamientos y comprobaciones se expresaron en SQL. No se usaron pandas, Excel ni limpieza de campos en Python. Se conserva esta auditoría preliminar del archivo como antecedente. La sección 14 registra la ejecución posterior sobre PostgreSQL.

SQLite no tiene el mismo NUMERIC decimal exacto de PostgreSQL: los conteos basados en textos/identificadores son exactos para los valores importados; la evidencia numérica de esta sección usa su representación numérica. N06–N09 confirman los conteos pertinentes con los tipos del esquema instalado. No se equiparan automáticamente ambos motores.

| Hipótesis o control | Resultado del SQL sobre CSV |
|---|---:|
| Filas / columnas | 141,538 / 48 |
| T distintos | 141,538 |
| Discrepancias de T frente a g(K) | 0 |
| Conflictos de ficha canónica por jugador | 0 |
| Conflictos `position→role` | 0 |
| Conflictos `league_id→nombre,pais`, lados unificados | 0 |
| Conflictos `W→descriptores` | 0 |
| Conflictos `club_id→nombre` | 938 |
| Conflictos `P,W→age` | 2,630 |
| Conflictos `P,W→market_value` | 2,332 |
| Conflictos `fee→fee_cleaned`, contando ausencia | 0 |
| Conflictos `club,ventana→estadísticas` | 11,018 |
| Firmas naturales de observación vinculadas con más de una liga | 2 |
| Firmas de observación con más de un nombre de club | 6,023 |
| Conflictos aun usando firma de observación y nombre para determinar liga | 1 |
| Conflictos `jugadores,valor_total→valor_promedio` | 7 |
| Conflictos `jugadores,valor_promedio→valor_total` | 1,363 |
| Observaciones / productos no exactos | 40,835 / 37,688 |
| Ventanas / discrepancias con las tres fórmulas temporales | 40 / 0 |
| Jugadores / jugadores multinacionales | 41,734 / 10,814 |
| Pares jugador-nacionalidad / conflictos DMV | 52,549 / 0 |

Los «conflictos» son grupos de determinantes con varios valores dependientes, no número de filas erróneas. La tabla de minimalidad en la sección 5 distingue grupos y filas excedentes.

### Contraejemplos del archivo

| transfer_key | player_id | ventana | age | market_value |
|---|---|---|---:|---:|
| `10001_2006_s_1074_703` | 10001 | 2006_s | 25 | 0.05 |
| `10001_2006_s_703_1074` | 10001 | 2006_s | 24 | 0.05 |
| `10013_2011_s_1045_3008` | 10013 | 2011_s | 36 | 0.25 |
| `10013_2011_s_703_3008` | 10013 | 2011_s | 36 | 0.75 |

La primera pareja refuta P,W→edad; la segunda refuta P,W→valor. Una ventana abarca varios eventos y no proporciona su fecha exacta.

Dos firmas que aparecen tanto en RU2 como en RU1 son:

| club_id | ventana | jugadores | extranjeros | edad_promedio | valor_promedio | valor_total |
|---|---|---:|---:|---:|---:|---:|
| 1124 | 2011_w | 23 | 5 | 28 | 0.548 | 12.6 |
| 3719 | 2011_w | 24 | 11 | 27.2 | 0.84 | 20.15 |

Por tanto no se puede trasladar `liga_id` a `observacion_club` suponiendo `observacion_id→liga_id`, ni descomponer `transferencia_club` por esa supuesta DF. N09b recuperó los IDs 25284 (club 1124) y 23531 (club 3719). La primera observación aparece una vez en RU1 y una en RU2. La segunda aparece una vez en RU1 y seis en RU2.

## 13. Justificación individual de las doce relaciones

Las clasificaciones siguientes se refieren a las claves verificadas en el catálogo y al conjunto de reglas semánticas indicado en cada fila. «4NF bajo claves» significa que se asumen únicamente sus dependencias de clave y ninguna independencia adicional; no es una certificación obtenida contando filas.

**Lema de las relaciones con solo dependencias de clave.** Si Σ contiene únicamente dependencias de claves candidatas y X no es superclave, X no contiene ninguna clave. Para una DMV no trivial `X↠Y`, se pueden elegir dos tuplas iguales en X y distintas en todos los atributos exteriores, respetando cada clave porque cada clave contiene algún atributo exterior a X. Las tuplas cruzadas no están en la instancia de dos filas, que refuta la DMV. Así, ninguna DMV no trivial con X no superclave es implicada por esas claves solas. Se requieren dominios con al menos dos valores admisibles y que no se hayan omitido reglas adicionales. Este argumento, y no la existencia de un ID, fundamenta las clasificaciones condicionales que siguen.

| Relación | Claves del contrato examinado | DF/DMV y clasificación |
|---|---|---|
| `pais(nombre)` | `{nombre}` | Un atributo, dominio no constante y sin regla de constancia global: no hay una DMV no trivial que justifique otro corte. 4NF. La FK desde liga es inclusión, no una DF adicional interna. |
| `liga(liga_id,nombre,pais)` | `{liga_id}` | El ID determina los dos descriptores del corte. No se presume unicidad de nombre ni país ni independencia nombre/país. N18 refuta nombre→país en tres grupos. Con las dependencias de clave del contrato se obtiene 4NF. |
| `club(club_id)` | `{club_id}` | Relación unaria de identidades; 4NF con la misma salvedad sobre dominios no constantes. No afirma club_id→un único nombre en el archivo. |
| `club_alias(alias_id,club_id,nombre)` | `{alias_id}`, `{club_id,nombre}` | Las dos DF de clave expresan la biyección del mapa. Club→nombre está refutada y nombre→club se refutó en diez grupos (N18). Bajo claves y sin DMV adicional: 4NF. Varias denominaciones de un club no son aquí dos listas independientes. |
| `ventana_transferencia(ventana_id,anio,periodo,temporada,temporada_ajustada)` | Las seis claves de §4.3 bajo S_temporal; solo `{ventana_id}` si se desconoce toda otra regla | Bajo S_temporal todos los atributos son primos, por lo que cumple 3NF; `anio→temporada` viola BCNF y 4NF. Con un contrato más débil podría clasificarse distinto, pero omitir a propósito la regla temporal para obtener 4NF no resuelve la redundancia. |
| `posicion(nombre,rol)` | `{nombre}` | Nombre de posición determina rol. Tres de cuatro roles agrupan más de una posición (N18). En una relación binaria las DMV no triviales solo pueden partir desde ∅, lo que supondría un producto global no establecido. 4NF bajo el contrato taxonómico. |
| `jugador(jugador_id,nombre,nombre_url,fecha_nacimiento,posicion,club_actual,ultimo_club)` | `{jugador_id}` | Ficha de un corte; la DF sale de la clave. No se deduce edad desde nacimiento sin fecha exacta del evento; no se supone independencia entre estados de club. La posición ya no lleva rol duplicado. 4NF bajo el contrato de clave y la representación de opcionales. Con la regla adicional nombre→nombre_url, la forma máxima sería 2NF (§14, N18). El grano de la ficha también tendría que revisarse al introducir historia. |
| `nacionalidad(nombre)` | `{nombre}` | Catálogo unario de etiquetas; 4NF, sin constancia global. No se asume que coincide exactamente con pais, que usa otra semántica. |
| `jugador_nacionalidad(jugador_id,nacionalidad)` | `{jugador_id,nacionalidad}` | Membresía binaria; no hay DF de un componente al otro. P↠N es trivial aquí. La DMV ∅↠N supondría que todo jugador tiene todas las nacionalidades y no se adopta. 4NF como hecho de membresía. |
| `observacion_club(observacion_id,club_id,ventana_id,jugadores,extranjeros,edad_promedio,valor_promedio,valor_total)` | `{observacion_id}`, el conjunto completo de los otros siete atributos | Mapa de tuplas estadísticas reportadas. Solo claves admitidas y sin independencia entre métricas: 4NF condicional. Club-ventana no es clave. Si existiera una regla determinista adicional entre métricas, habría que volver a analizarla; el ID no la eliminaría. N08b refutó las dos DF aritméticas examinadas en la tabla instalada. |
| `transferencia(transfer_key,jugador_id,ventana_id,edad,valor_mercado,fee_texto,importe)` | `{transfer_key}` bajo el contrato base de esta proyección | P,W no determina edad ni valor; no hay independencia de esos datos postulada. 4NF solo respecto del contrato base. Si se admite S_fee, fee_texto→importe tiene determinante no superclave y RHS no primo: la tabla queda en 2NF, no 3NF/BCNF/4NF, bajo esa lectura de la clave. El caso NULL debe formalizarse como estado reportado. |
| `transferencia_club(transfer_key,lado,alias_id,liga_id,observacion_id)` | `{transfer_key,lado}` bajo sus reglas locales declaradas | La clave fija los tres enlaces de un rol. No se asumen otras DF a partir de FKs. Observación→liga y observación→alias están refutadas en las participaciones de la base. Sin otra DF/DMV semántica, 4NF bajo claves, con las cuatro propuestas de DMV sobre esta tabla refutadas por N10. Las restricciones entre tablas siguen siendo necesarias y no prueban por sí mismas la FN interna. |

En `observacion_club` la firma `(ventana,cinco métricas)` distingue clubes en esta muestra, pero no hay razón semántica para que dos clubes distintos nunca reporten las mismas estadísticas. No se declara esa firma como clave alternativa. Del mismo modo, no se promueven a claves del esquema todos los subconjuntos numéricos que resulten únicos en el archivo.

En `transferencia_club`, separar por observación y recombinar ligas, alias y transferencias como listas independientes generaría combinaciones que no corresponden a los hechos. N10 cuantifica las combinaciones espurias que generaría cada corte por una de esas DMV. Su número figura en la sección 14. La investigación es dirigida a las dependencias plausibles, no una minería exhaustiva de todos los subconjuntos de atributos.

## 14. Resultados de PostgreSQL y decisiones de diseño

### Catálogo y reproducibilidad

N00 inspeccionó las doce tablas de `futbol`. Las columnas, tipos, nulabilidad y restricciones de clave coinciden con el script 05. Hay 12 claves primarias, 2 restricciones UNIQUE adicionales y 14 índices únicos válidos que las respaldan. Las dos identidades BIGINT corresponden a `alias_id` y `observacion_id`. Los identificadores externos del jugador, clubes, ligas y ventanas se almacenan como TEXT. Se leyeron las definiciones instaladas de las cuatro vistas: staging limpia (40 columnas), reconstruida (39), completa (48) y final con `categoria_fee` (49).

En `transferencia`, `transferencia_club`, `club_alias` y `observacion_club` hay un trigger de protección por sentencia y uno de restricción diferida por fila en cada tabla. Los ocho están habilitados en modo ordinario (`tgenabled='O'`). Las funciones de las dos primeras tablas revalidan las claves de evento afectadas y las de los dos catálogos revalidan las transferencias que usan los IDs actualizados. El validador exige un origen, un destino y las igualdades de club y ventana. La protección exige `SERIALIZABLE` para INSERT/UPDATE/DELETE (SQLSTATE `25000` si se usa otro aislamiento) y rechaza TRUNCATE (`0A000`). Para la futura API, un fallo de serialización `40001` exige deshacer y reintentar la **transacción completa**, también cuando el error llega durante el commit. Una violación de integridad `23514` requiere corregir la operación.

El script 10 se puede ejecutar por completo en DBeaver o mediante el siguiente comando con un usuario de lectura. N01 contiene literalmente la consulta 10 del script 07. Ejecutar solo esa sentencia del 07 evita reinstalar sus vistas.

```sh
psql -X -v ON_ERROR_STOP=1 -h localhost -p 5423 -U TU_USUARIO -d football_transfers -f sql/10_normalizacion.sql
```

### Mediciones de la instantánea

| Bloque | Resultado |
|---|---|
| N01 | 0 filas no reconstruidas, 0 espurias. Se compararon las bolsas de los 38 atributos comunes. |
| N02 | Países 37, ligas 50, clubes 1,531, alias 2,604, ventanas 40, posiciones 17, jugadores 41,734, nacionalidades 201, pares jugador–nacionalidad 52,549, observaciones 40,835, transferencias 141,538 y participaciones 283,076. |
| N03 | En raw había 13 cadenas vacías de fee y 75,472 de fee_cleaned. En transferencia hay respectivamente 13 y 75,472 NULL. El resto de las columnas examinadas de raw, jugador y transferencia registró cero ausencias y cero textos vacíos. |
| N04–N05 | K distingue las 141,538 filas, con cero componentes nulos y cero discrepancias de codificación. Al quitar P, W, Cₒ o C𝒹 se obtuvieron 11,442, 7,102, 563 y 532 grupos duplicados. Véanse los excedentes en §5.2. |
| N06 | Cero conflictos entre 41,734 fichas de jugador, 17 posiciones, 40 ventanas y 3,845 estados de texto de fee al probar sus respectivos RHS. De 121,372 grupos jugador–ventana, 2,630 presentan edades distintas y 2,332 valores de mercado distintos (máximos de 2 edades y 3 valores). |
| N07–N07b | En 20 años y 20 temporadas, A→E y E→A tuvieron cero conflictos. Cada uno de los cinco pares candidatos de §4.3 distingue las 40 ventanas. Cero períodos fuera de Summer/Winter y cero discrepancias en cada una de las tres fórmulas. |
| N08 | Cero conflictos liga→descriptores. Club→nombre falla en 938 grupos. Club–ventana→estadísticas falla en 11,018 de 29,817 grupos y, aun con nombre y liga, en 4,399 de 42,460 grupos. Observación→liga falla en 2, observación→alias en 6,023, (observación,alias)→liga en 1 y alias→liga en 546. |
| N08b–N09b | Dos DF aritméticas refutadas en 7 y 1,363 grupos (§4.4). De 40,835 observaciones, 37,688 exceden la tolerancia para el producto de promedio por plantilla. (Ventana,cinco métricas)→club tiene cero conflictos empíricos. N09 y N09b recuperaron las parejas de transferencias y las observaciones de §12. |
| N11 | 41,734 jugadores, 10,814 multinacionales y 52,549 membresías distintas. Cero grupos con cruces faltantes en la expansión por evento. Cero pares perdidos o adicionales frente a la tabla puente, tokens inválidos, listas ausentes o jugadores sin nacionalidad. |
| N12 | Para cada uno de los nueve deltas hubo 141,538 comparaciones y cero discrepancias de ausencia o superiores a 10⁻⁶. Errores máximos absolutos: jugadores y extranjeros 0, edad promedio 3×10⁻¹⁵, valor promedio 6×10⁻¹⁵, valor total 10⁻¹³, edades relativas de origen y destino 1.6×10⁻¹⁵ cada una y valores relativos de origen y destino 10⁻¹⁴ cada uno. |
| N13 | El algoritmo llegó a las nueve clausuras de §5.1. T y K alcanzan 48 atributos. Sin P, W, Cₒ o C𝒹 quedan 7, 11, 15 y 15. P alcanza 9, W alcanza 5 y ∅ alcanza 0. |
| N14–N15 | Cero transferencias con lados inválidos, cero desacuerdos de club y cero desacuerdos de ventana. La K reconstruida desde las tablas físicas tiene cero duplicados y cero filas excedentes. |
| N16 | La proyección del calendario produjo 20 pares (año,temporada) y 40 filas de ventana. El join regresó 40. Para fee se obtuvieron 3,845 interpretaciones distintas, 141,538 filas al recomponer y cero importes discrepantes, incluido el estado ausente. |
| N17 | Al expandir las nacionalidades por transferencia, se obtuvieron 181,482 pares en el origen y otros tantos en la vista, con cero faltantes y cero adicionales. Al comparar los textos sin expandir, 18,747 de 141,538 difieren. |
| N18 | Nombre de jugador→nombre_url tiene cero conflictos entre 40,525 nombres, con 800 nombres repetidos. URL→nombre falla en 67 grupos y URL→jugador en 839. Club actual→último club falla en 2 grupos, nombre de liga→país en 3, nombre de alias→club en 10 y rol→posición en 3. |

**N10. Pruebas de independencia.** Para cada determinante x se compara la cantidad de pares observados (y,z) con el producto de las dos cardinalidades proyectadas, donde Z contiene todo el resto de la relación. La diferencia cuenta las filas espurias de un corte por esa DMV en la instancia. En las dos primeras filas la DMV se deduce de la DF por replicación bajo el contrato correspondiente.

| Relación y DMV propuesta | Grupos examinados | Grupos con cruces faltantes | Cruces faltantes |
|---|---:|---:|---:|
| ventana: año ↠ temporada | 20 | 0 | 0 |
| transferencia: fee_texto ↠ importe | 3,845 | 0 | 0 |
| transferencia: jugador,ventana ↠ edad | 121,372 | 2,630 | 5,554 |
| observación: club,ventana ↠ jugadores | 29,817 | 10,210 | 20,420 |
| participación: transferencia ↠ lado | 141,538 | 141,538 | 283,076 |
| participación: observación ↠ liga | 40,835 | 2 | 9 |
| participación: observación ↠ alias | 40,835 | 6,023 | 51,331 |
| participación: alias ↠ liga | 2,604 | 546 | 141,293 |

### Contraejemplos, impacto y opciones de corrección

**Ventana.** Las filas `2005_s` y `2005_w` comparten año 2005 y temporada 2005/2006. Tienen períodos Summer y Winter y temporadas ajustadas 2004/2005 y 2005/2006, respectivamente. En particular, el año no identifica la ventana. Bajo S_temporal, A⁺=E⁺={A,E}, B⁺={B}, H⁺={H}, y cada clave de §4.3 alcanza {W,A,B,E,H}. La DF A→E, deducida de la ecuación, implica la DMV A↠E por replicación. Es no trivial y su determinante no es superclave. La temporada se repite por período y podría corregirse en una fila dejando la otra en desacuerdo. Bajo este contrato el máximo es 3NF. El corte de Heath de §6.4 preserva A↔E localmente y recupera los otros descriptores por A. N16b verificó la recomposición. Si se adopta la fórmula, también se puede derivar E en una vista.

**Transferencia.** Hay 40,987 eventos con `free transfer` e importe 0, 30,201 con `loan transfer` e importe NULL, y 13 con texto e importe NULL. El primer grupo incluye las claves distintas `100009_2016_s_2439_2700` y `99993_2023_s_60949_18075`. El texto no identifica eventos. Si se acepta S_fee, la clausura de {fee_texto} en esta tabla es {fee_texto,importe}. La DF hacia un atributo no primo implica una DMV no trivial y permite una anomalía de actualización del mismo concepto en miles de eventos. Con su única clave T la tabla cumple 2NF. La fuente define fee_cleaned como importe depurado en millones de euros. El SQL instalado toma ese campo directamente del origen y solo lo convierte a NUMERIC. La definición pública y los 3,845 grupos compatibles dejan sin resolver si se admiten correcciones particulares por operación. [Diccionario del autor](https://github.com/TiagoCumetti/football_transfers_dataset#transfer-features)

Si la política es determinista, Heath da `Interpretacion(F,I)` y `Evento(T,P,W,edad,valor,F)`, con F como estado etiquetado de texto. La intersección F determina toda la primera proyección. Ambas quedan en 4NF bajo sus dependencias de clave y la regla de conversión queda local. N16d simuló el join preservando el estado ausente con una clave de comparación etiquetada. En un rediseño se podría usar una función SQL documentada o una tabla de interpretaciones con manejo explícito de ausencia. Si el importe es un dato independiente por evento, conviene documentar su procedencia y sus posibles excepciones. Sustituir NULL por cero cambiaría los hechos observados.

**Jugador.** En 800 grupos hay jugadores distintos con el mismo nombre y cada uno de esos nombres tiene un único nombre_url. El inverso falla en 67 grupos. La fuente define el nombre utilizado en la URL, pero no especifica que sea una función obligatoria del nombre visible. Si se aprueba ese contrato, nombre⁺={nombre,nombre_url} dentro de la ficha. El determinante no es clave, el atributo dependiente no es primo y la DF implica una DMV no trivial. Se alcanzaría 2NF. Bajo esa regla, cambiar la convención de escritura exigiría actualizar varias fichas para el mismo nombre. Un corte de Heath separaría `NombreURL(nombre,nombre_url)` de la ficha con clave jugador_id, o una vista podría derivar el nombre de URL con una función especificada. Si la fuente puede asignar una URL individual, se conserva el valor por jugador. [Campos del jugador según el autor](https://github.com/TiagoCumetti/football_transfers_dataset#player-features)

**Observación y participación.** Una misma plantilla en una ventana admite variantes y una misma observación puede corresponder a dos ligas (§12). Fusionar las variantes perdería información y separar liga, alias o lado como listas independientes produciría los cruces de N10. El diseño conserva la firma estadística completa y los tres enlaces de cada participación. Para distinguir observaciones por fecha o procedencia haría falta incorporar esos datos desde una fuente identificada.

### Estado frente a la rúbrica

La etapa 3 cuenta con la relación original, las DF y DMV, las clausuras, la prueba de minimalidad, la justificación de los cortes, el análisis de preservación y el dictamen individual. El README incluye el diagrama del modelo instalado y el índice de scripts. Queda decidir si las fórmulas del calendario son obligatorias, si el importe siempre es función del texto y si el nombre de URL se deriva obligatoriamente del nombre del jugador. Para las reglas que se acepten, se requiere aprobar, implementar y verificar los cambios de diseño antes de acreditar la 4NF global. También queda decidir si K identificará eventos futuros. En ese caso se puede proponer que el evento guarde una clave natural con unicidad y que sus dos clubes concuerden con las participaciones, o validar la codificación completa en el momento de escribir. Una búsqueda de duplicados seguida de un INSERT concurrente requiere una garantía transaccional.

Para satisfacer el criterio de replicación faltan en los scripts las definiciones completas de los triggers del servidor, el contenido de las pruebas del paso 13 y la vista final adicional. En esta revisión los scripts y documentos aparecen sin seguimiento en Git. La inclusión en el historial corresponde a una entrega posterior autorizada. El README previo tenía el diccionario incompleto y la rúbrica pide también los pasos de carga, resultados exploratorios y consideraciones éticas. Fuera del paso 14 quedan el análisis de mercado con consultas avanzadas y sus resultados, la API CRUD FastAPI con instrucciones y la presentación final. El estado de la organización, integrantes y permisos de GitHub no se verificó.

## 15. Referencias complementarias

- Material del profesor: `Normalizacion_.pdf`, referencias de la sección 2.
- Rúbrica del proyecto, etapa 3: `Proyecto_Final_Rubrica.pdf`.
- [Documentación del dataset de Tiago Cumetti](https://github.com/TiagoCumetti/football_transfers_dataset), descripciones de variables y preprocesamiento. El autor describe nacionalidades como lista y clubes actuales como datos de un corte; no publica allí un contrato completo de conversión de importes ni todas las ecuaciones temporales.
- Ronald Fagin (1977), [Multivalued Dependencies and a New Normal Form for Relational Databases](https://s3.us.cloud-object-storage.appdomain.cloud/res-files/500-tods77.pdf), ACM TODS 2(3), 262-278, teorema 1 y definición de 4NF. Copia enlazada desde el sitio del autor.
- I. J. Heath (1971), [Unacceptable file operations in a relational data base](https://research.ibm.com/publications/unacceptable-file-operations-in-a-relational-data-base). El enunciado y la demostración empleados aquí siguen la formulación del material del curso.


## 16. Corrección final implementada

Este addendum distingue el esquema auditado en N00–N20 del esquema implementado mediante `sql/11_correcciones_normalizacion.sql`. Los resultados anteriores son históricos. El 1 de diciembre de 2026 se confirmó la migración local y se ejecutaron satisfactoriamente las 14 consultas de `sql/12_validacion_final.sql`.

### 16.1. Contratos adoptados

1. **Calendario:** W = A concatenado con `_s` o `_w`; E = A/(A+1); H = (A-1)/A en Summer y A/(A+1) en Winter. El período pertenece al conjunto {Summer, Winter}. La tabla base conserva únicamente (W,A,B); E y H son salidas deterministas de la vista. La migración comprueba estas igualdades antes de eliminar columnas.
2. **Importes:** se adopta como regla del proyecto una función determinista sobre el estado de texto F: el sufijo m expresa millones; k y Th. se dividen por 1000; el texto libre reconocido como free transfer vale cero; los demás estados devuelven NULL. Se usa exactamente el parser de N19, con prioridad del sufijo numérico. Es un contrato local para reproducir la fuente, no una afirmación sobre todas las posibles transferencias reales. Una excepción de fuente futura exige revisar el contrato. Se comprueba igualdad NULL-segura sobre toda la columna antes de retirar importe.
3. **Jugador:** se conserva la URL como descriptor de cada jugador. No se postula nombre→nombre_url porque no se acreditó una regla semántica del proveedor; una coincidencia finita no basta.
4. **Clave natural:** los identificadores de jugador y club se restringen a enteros positivos representados en texto sin ceros iniciales, y W tiene formato de año de cuatro dígitos más período. La concatenación de P,W,Co,Cd con separadores es inyectiva por su estructura inequívoca. El validador diferido exige que T coincida con esa concatenación. La PK de T entonces impide dos eventos con la misma K, y las FKs/triggers garantizan la correspondencia de los lados. La garantía depende de mantener los triggers habilitados y de SERIALIZABLE para las escrituras protegidas.

### 16.2. Clausuras y 4NF del calendario corregido

Sea Rv(W,A,B). Fv={W→A, W→B, AB→W}. Por Armstrong, W⁺=AB⁺={W,A,B}; A⁺={A}, B⁺={B}, ∅⁺=∅. Las únicas claves candidatas son W y AB. Cualquier DF no trivial implicada por Fv tiene un determinante que contiene W o AB, por lo que es superclave. Bajo el contrato que no introduce otras DMV independientes, la relación cumple 4NF: A↠B no es compatible con la codificación, pues al intercambiar períodos entre dos filas del mismo año se tendría que cruzar con el W ajeno; análogamente B↠A. No existe una DMV no trivial desde ∅ porque las combinaciones de los tres atributos están ligadas por la codificación. La temporada y su inversa ya no están en el universo de atributos de la tabla física, así que A→E no puede violar su BCNF.

La eliminación de E y H no es un join binario ordinario: es una proyección cuya inversa sobre instancias legales es una extensión por funciones deterministas. Puede interpretarse mediante Heath separando primero el catálogo A,E (A→E) y después la información determinada por la clave de ventana; las fórmulas hacen innecesaria su materialización. El SQL recupera E y H en la vista con los valores comprobados.

### 16.3. Transferencia corregida

Rt(T,P,W,edad,valor,F), con clave T y F dependiente del evento. Bajo Ft={T→P,W,edad,valor,F} y sin nuevas reglas independientes, para X que no contiene T, X⁺=X; para X que contiene T, X⁺=Rt. Ninguna DF no trivial viola BCNF. Bajo el contrato de hechos de evento (sin DMV no triviales independientes adicionales) cumple 4NF. La dependencia F→I del esquema anterior implica F↠I por replicación y deja de ser una dependencia interna en Rt al retirar I. Heath permite separar Interpretación(F,I) y Rt; dado F como estado etiquetado (ausencia incluida), F determina toda Interpretación, garantizando join sin pérdida. En lugar de materializar la tabla binaria, la función proporciona la extensión determinista, incluso para ausencia mediante NULL. Se comprueba que coincide con el importe original antes de modificar el esquema. No se equipara NULL a cero.

### 16.4. Conservación y preservación

Los cortes de Heath y Fagin ya justificados para las otras relaciones no cambian; tampoco cambian sus atributos ni las dependencias proyectadas. La corrección preserva las dependencias temporales y económicas por construcción mediante las fórmulas, no mediante almacenamientos duplicados. La unicidad natural está distribuida entre relaciones, y se hace cumplir por el validador y la PK, no se afirma que sea preservación local por proyección. La vista final mantiene sus 49 columnas. La comparación escalar de la migración se realiza contra staging antes del commit; el script 12 compara nacionalidades como conjuntos, deltas con tolerancia, categorías e integridad. No se requiere recuperar el orden textual de la lista de nacionalidades bajo el contrato de conjuntos; si el dominio considera su orden significativo, esta afirmación de equivalencia deja de ser suficiente.

### 16.5. Dictamen final condicionado

Las 12 relaciones finales cumplen 4NF respecto de los contratos de DF/DMV adoptados y descritos en esta demostración, no respecto de dependencias accidentales o desconocidas. La conclusión matemática depende de dichos contratos. La ejecución local de la migración y las comprobaciones de reconstrucción de la auditoría posterior fueron satisfactorias; véase §17. El código original de auditoría 10 conserva su propósito histórico. Los scripts 08, 09 y 07 de la copia recibida ya incluyen los ocho triggers, las pruebas y la vista final; falta ejecutar la réplica completa para demostrar reproducibilidad.

## 17. Evidencia empírica del estado final (1 de diciembre de 2026)

El [informe de ejecución](auditoria_final_bd.txt) conserva las consultas y sus resultados. La auditoría 12 registró cero filas con cardinalidad de lados incorrecta, alias incompatibles o ventanas incongruentes; cero claves perdidas o adicionales; cero jugadores sin nacionalidad; cero filas escalares perdidas o espurias en la comparación bidireccional; 52,549 pares de nacionalidad en ambos lados sin diferencias; 141,538 comparaciones por cada uno de los nueve deltas, cero discrepancias a 10⁻⁶ y error máximo 10⁻¹³; 141,538 transferencias reconstruidas con igual número de claves únicas y 48 atributos; cero discrepancias de categoría; 40 ventanas; cero claves canónicas inválidas y cero grupos duplicados de la clave natural. Las consultas se ejecutaron por separado en transacciones de lectura; no se garantiza una instantánea común.

La igualdad escalar se comprueba respecto de staging tipada y la igualdad de nacionalidades respecto de membresías, no de la representación textual original. La justificación matemática sigue condicionada a las reglas semánticas descritas en §16. La evidencia no certifica una replicación completa desde una base vacía.
