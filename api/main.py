"""API local académica. Nunca se interpolan identificadores proporcionados por el cliente."""
import os
import time
from typing import Any
from fastapi import FastAPI, HTTPException, Query
from fastapi.encoders import jsonable_encoder
import psycopg
from psycopg import sql
from psycopg.rows import dict_row

app = FastAPI(title="Mercado internacional de fichajes", version="1.0.0")
# columnas editables, claves, columnas de identidad generadas
TABLES = {
    "pais": ("nombre", "nombre", ""),
    "liga": ("liga_id nombre pais", "liga_id", ""),
    "club": ("club_id", "club_id", ""),
    "club_alias": ("alias_id club_id nombre", "alias_id", "alias_id"),
    "ventana_transferencia": ("ventana_id anio periodo", "ventana_id", ""),
    "posicion": ("nombre rol", "nombre", ""),
    "jugador": ("jugador_id nombre nombre_url fecha_nacimiento posicion club_actual ultimo_club", "jugador_id", ""),
    "nacionalidad": ("nombre", "nombre", ""),
    "jugador_nacionalidad": ("jugador_id nacionalidad", "jugador_id nacionalidad", ""),
    "observacion_club": ("observacion_id club_id ventana_id jugadores extranjeros edad_promedio valor_promedio valor_total", "observacion_id", "observacion_id"),
    "transferencia": ("transfer_key jugador_id ventana_id edad valor_mercado fee_texto", "transfer_key", ""),
    "transferencia_club": ("transfer_key lado alias_id liga_id observacion_id", "transfer_key lado", ""),
}
TABLES = {k: tuple(x.split() for x in v) for k, v in TABLES.items()}
INTS = {"alias_id", "observacion_id", "anio", "edad", "jugadores", "extranjeros"}
def spec(table):
    if table not in TABLES:
        raise HTTPException(404, "Tabla desconocida")
    return TABLES[table]
def name(table):
    spec(table)
    return sql.Identifier("futbol", table)
def run(operation, write=False):
    """Reintenta la transacción íntegra, incluido el commit, ante 40001."""
    for attempt in range(3):
        try:
            dsn = os.environ.get("DATABASE_URL")
            if not dsn:
                raise HTTPException(503, "Configure DATABASE_URL en el servidor")
            with psycopg.connect(dsn, row_factory=dict_row, connect_timeout=5) as conn:
                with conn.cursor() as cur:
                    cur.execute("SET TRANSACTION ISOLATION LEVEL SERIALIZABLE" if write
                                else "SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
                    result = operation(cur)
            return jsonable_encoder(result)
        except psycopg.Error as exc:
            code = exc.sqlstate or ""
            if code == "40001":
                if attempt < 2:
                    time.sleep(0.05 * 2**attempt)
                    continue
                raise HTTPException(503, "Conflicto de serialización; vuelva a intentar") from None
            if code in {"23503", "23505", "23514", "23502"}:
                raise HTTPException(409, {"sqlstate": code, "mensaje": "Restricción de integridad incumplida"}) from None
            if code.startswith("22"):
                raise HTTPException(422, {"sqlstate": code, "mensaje": "Valor inválido"}) from None
            raise HTTPException(503, "Error de base de datos; consulte el registro del servidor") from None

def coerce_key(columns, key):
    if len(columns) != len(key):
        raise HTTPException(422, f"Indique {len(columns)} parámetros key en orden: {', '.join(columns)}")
    try:
        return [int(v) if k in INTS else v for k, v in zip(columns, key)]
    except ValueError:
        raise HTTPException(422, "Identificador entero inválido") from None

def where(keys):
    return sql.SQL(" AND ").join(sql.SQL("{} = %s").format(sql.Identifier(k)) for k in keys)
def one(cur, table, key):
    _, keys, _ = spec(table)
    cur.execute(sql.SQL("SELECT * FROM {} WHERE {}").format(name(table), where(keys)), coerce_key(keys,key))
    row = cur.fetchone()
    if row is None:
        raise HTTPException(404, "Registro inexistente")
    return row
def validate(table, data, update=False):
    columns, keys, generated = spec(table)
    mutable_keys = table in {"pais", "club", "nacionalidad", "jugador_nacionalidad"}
    permitted = set(columns) - set(generated) - (set(keys) if update and not mutable_keys else set())
    if not data or set(data) - permitted:
        raise HTTPException(422, "Campos inválidos o cuerpo vacío; las claves de eventos no se modifican por PATCH")
    return data
def insert(cur, table, data):
    validate(table,data)
    cur.execute(sql.SQL("INSERT INTO {} ({}) VALUES ({}) RETURNING *").format(
        name(table),sql.SQL(",").join(map(sql.Identifier,data)),
        sql.SQL(",").join(sql.Placeholder() for _ in data)),list(data.values()))
    return cur.fetchone()
def update(cur, table, key, data):
    validate(table,data,True)
    _, keys, _ = spec(table)
    cur.execute(sql.SQL("UPDATE {} SET {} WHERE {} RETURNING *").format(
        name(table),sql.SQL(",").join(sql.SQL("{}=%s").format(sql.Identifier(k)) for k in data),
        where(keys)),list(data.values())+coerce_key(keys,key))
    row=cur.fetchone()
    if row is None: raise HTTPException(404,"Registro inexistente")
    return row
def delete(cur, table, key):
    _, keys, _ = spec(table)
    cur.execute(sql.SQL("DELETE FROM {} WHERE {} RETURNING *").format(name(table),where(keys)),coerce_key(keys,key))
    row=cur.fetchone()
    if row is None: raise HTTPException(404,"Registro inexistente")
    return row

@app.get("/health")
def health():
    return run(lambda c: (c.execute("SELECT current_database() AS base, current_setting('server_version') AS version"),c.fetchone())[1])
@app.get("/tablas")
def tables():
    return {k:{"columnas":v[0],"clave":v[1],"generadas":v[2]} for k,v in TABLES.items()}
@app.get("/tablas/{table}")
def list_rows(table: str, limit: int=Query(50,ge=1,le=200), offset: int=Query(0,ge=0)):
    _, keys, _ = spec(table)
    def op(c):
        c.execute(sql.SQL("SELECT * FROM {} ORDER BY {} LIMIT %s OFFSET %s").format(name(table),sql.SQL(",").join(map(sql.Identifier,keys))),[limit,offset])
        return c.fetchall()
    return run(op)
@app.get("/tablas/{table}/registro")
def get_row(table: str,key:list[str]=Query(...)):
    return run(lambda c:one(c,table,key))
@app.post("/tablas/{table}",status_code=201)
def create_row(table:str,data:dict[str,Any]):
    spec(table)
    if table in {"transferencia","transferencia_club"}:
        raise HTTPException(409,"Use POST /transferencias: ambas participaciones se crean juntas")
    return run(lambda c:insert(c,table,data),True)
@app.patch("/tablas/{table}/registro")
def patch_row(table:str,data:dict[str,Any],key:list[str]=Query(...)):
    if table=="transferencia" and {"jugador_id","ventana_id"} & data.keys():
        raise HTTPException(422,"La identidad del fichaje es inmutable; cree otro fichaje")
    return run(lambda c:update(c,table,key,data),True)
@app.delete("/tablas/{table}/registro")
def delete_row(table:str,key:list[str]=Query(...)):
    spec(table)
    if table=="transferencia_club":
        raise HTTPException(409,"No se elimina un solo lado: elimine la transferencia completa")
    if table=="transferencia":
        if len(key)!=1: raise HTTPException(422,"Indique una clave")
        return delete_event(key[0])
    return run(lambda c:delete(c,table,key),True)

@app.get("/transferencias")
def events(anio:int|None=None, liga_id:str|None=None, limit:int=Query(50,ge=1,le=200),offset:int=Query(0,ge=0)):
    def op(c):
        c.execute("""SELECT * FROM futbol.v_transferencias_final
            WHERE (%s::integer IS NULL OR year=%s::integer)
              AND (%s::text IS NULL OR source_league_id=%s OR target_league_id=%s)
            ORDER BY transfer_key LIMIT %s OFFSET %s""",[anio,anio,liga_id,liga_id,liga_id,limit,offset])
        return c.fetchall()
    return run(op)
@app.get("/transferencias/{clave}")
def event(clave:str):
    def op(c):
        c.execute("SELECT * FROM futbol.v_transferencias_final WHERE transfer_key=%s",[clave])
        row=c.fetchone()
        if row is None: raise HTTPException(404,"Transferencia inexistente")
        return row
    return run(op)
@app.post("/transferencias",status_code=201)
def create_event(data:dict[str,Any]):
    required={"jugador_id","ventana_id","edad","valor_mercado","origen","destino"}
    if not required<=data.keys() or data.keys()-required-{"fee_texto"}:
        raise HTTPException(422,"Se requieren jugador_id, ventana_id, edad, valor_mercado, origen y destino; fee_texto es opcional")
    for side in ("origen","destino"):
        if not isinstance(data[side],dict) or set(data[side])!={"alias_id","liga_id","observacion_id"}:
            raise HTTPException(422,"Cada lado requiere alias_id, liga_id y observacion_id")
    def op(c):
        clubes=[]
        for side in ("origen","destino"):
            alias=one(c,"club_alias",[str(data[side]["alias_id"])])
            clubes.append(alias["club_id"])
        clave=f'{data["jugador_id"]}_{data["ventana_id"]}_{clubes[0]}_{clubes[1]}'
        base={k:v for k,v in data.items() if k not in {"origen","destino"}}
        row=insert(c,"transferencia",{"transfer_key":clave,**base})
        lados=[insert(c,"transferencia_club",{"transfer_key":clave,"lado":side,**data[side]}) for side in ("origen","destino")]
        c.execute("SET CONSTRAINTS ALL IMMEDIATE")
        return {"transferencia":row,"participaciones":lados}
    return run(op,True)
@app.patch("/transferencias/{clave}")
def patch_event(clave:str,data:dict[str,Any]):
    if set(data)-{"edad","valor_mercado","fee_texto","origen","destino"} or not data:
        raise HTTPException(422,"Solo se permiten edad, valor_mercado, fee_texto y enlaces de los lados")
    def op(c):
        row=one(c,"transferencia",[clave])
        fields={k:v for k,v in data.items() if k not in {"origen","destino"}}
        if fields: row=update(c,"transferencia",[clave],fields)
        for side in ("origen","destino"):
            if side in data:
                if not isinstance(data[side],dict): raise HTTPException(422,"Lado inválido")
                update(c,"transferencia_club",[clave,side],data[side])
        c.execute("SET CONSTRAINTS ALL IMMEDIATE")
        return row
    return run(op,True)
@app.delete("/transferencias/{clave}")
def delete_event(clave:str):
    def op(c):
        one(c,"transferencia",[clave])
        c.execute("DELETE FROM futbol.transferencia_club WHERE transfer_key=%s",[clave])
        row=delete(c,"transferencia",[clave])
        c.execute("SET CONSTRAINTS ALL IMMEDIATE")
        return row
    return run(op,True)
