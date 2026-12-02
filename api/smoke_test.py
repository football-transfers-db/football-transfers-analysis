"""Prueba de API local. Usar una réplica; crea y elimina una nacionalidad artificial."""
import json
import uuid
from urllib.request import Request,urlopen
from urllib.error import HTTPError

BASE="http://127.0.0.1:8000"
def request(method,path,data=None,expected=200):
    body=None if data is None else json.dumps(data).encode()
    req=Request(BASE+path,data=body,method=method,headers={"Content-Type":"application/json"})
    try:
        with urlopen(req,timeout=30) as response:
            status=response.status
            result=json.loads(response.read())
    except HTTPError as e:
        status=e.code
        result=json.loads(e.read())
    assert status==expected,(method,path,status,result)
    return result
def main():
    print(request("GET","/health"))
    assert len(request("GET","/tablas"))==12
    assert len(request("GET","/transferencias?limit=1"))==1
    assert request("GET","/tablas/ventana_transferencia?limit=1")
    prefix="__PRUEBA_API_"+uuid.uuid4().hex
    a,b=prefix+"_a",prefix+"_b"
    try:
        request("POST","/tablas/nacionalidad",{"nombre":a},201)
        assert request("GET","/tablas/nacionalidad/registro?key="+a)["nombre"]==a
        request("PATCH","/tablas/nacionalidad/registro?key="+a,{"nombre":b})
        request("GET","/tablas/nacionalidad/registro?key="+a,expected=404)
        request("GET","/tablas/nacionalidad/registro?key="+b)
        request("POST","/tablas/nacionalidad",{"nombre":b},409)
        request("DELETE","/tablas/nacionalidad/registro?key="+b)
        request("GET","/tablas/nacionalidad/registro?key="+b,expected=404)
    finally:
        for key in (a,b):
            try: request("DELETE","/tablas/nacionalidad/registro?key="+key)
            except AssertionError: pass
    print("CRUD básico, conflicto de unicidad, lectura y listado: OK")
if __name__=="__main__":main()
