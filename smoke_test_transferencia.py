"""Prueba HTTP de un evento artificial; usar preferentemente una réplica.
Ejecutar: python api/smoke_test_transferencia.py --base-url http://127.0.0.1:8001
Si se autoriza expresamente una prueba en football_transfers, añadir --permitir-base-original.
No modifica registros reales; si se interrumpe abruptamente, revisar el ID impreso.
"""
import argparse
import json
import uuid
from urllib.error import HTTPError
from urllib.parse import urlencode, quote
from urllib.request import Request, urlopen


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base-url', default='http://127.0.0.1:8001')
    parser.add_argument('--permitir-base-original', action='store_true')
    args = parser.parse_args()
    base = args.base_url.rstrip('/')
    if not base.startswith(('http://127.0.0.1:', 'http://localhost:')):
        parser.error('Usar exclusivamente una API local.')

    def call(method, path, data=None, expected=200):
        body = None if data is None else json.dumps(data).encode('utf-8')
        req = Request(base+path, data=body, method=method,
                      headers={'Content-Type': 'application/json'})
        try:
            with urlopen(req, timeout=90) as resp:
                status, result = resp.status, json.loads(resp.read())
        except HTTPError as exc:
            status, result = exc.code, json.loads(exc.read())
        if status != expected:
            raise RuntimeError(f'{method} {path}: HTTP {status}; esperado {expected}; {result}')
        return result

    def registro(tabla, *keys):
        return '/tablas/' + tabla + '/registro?' + urlencode([('key', k) for k in keys])

    def check(condition, message):
        if not condition:
            raise AssertionError(message)

    health = call('GET', '/health')
    print('Base y versión:', health, flush=True)
    if health.get('base') == 'football_transfers' and not args.permitir_base_original:
        parser.error('Base original detectada. Usar una réplica, o autorizar explícitamente con --permitir-base-original.')

    # Solo lecturas de los catálogos y de un evento real para elegir referencias válidas.
    event = call('GET', '/transferencias?limit=1')[0]
    ref_player = call('GET', '/tablas/jugador?limit=1')[0]
    nat = call('GET', '/tablas/nacionalidad?limit=1')[0]['nombre']
    sides = {s: call('GET', registro('transferencia_club', event['transfer_key'], s))
             for s in ('origen', 'destino')}
    links = {s: {k: sides[s][k] for k in ('alias_id','liga_id','observacion_id')}
             for s in sides}
    wrong_alias = next((r for r in call('GET','/tablas/club_alias?limit=200')
                        if r['club_id'] != event['source_club_id']), None)
    check(wrong_alias is not None, 'No se encontró un alias de otro club.')
    pid = str(900000000000000 + uuid.uuid4().int % 100000000000000)
    tag = '__PRUEBA_API_' + pid
    key = f"{pid}_{event['timestamp']}_{event['source_club_id']}_{event['target_club_id']}"
    path = '/transferencias/' + quote(key, safe='')
    ppath = registro('jugador', pid)
    npath = registro('jugador_nacionalidad', pid, nat)
    print('Identificador artificial:', pid, 'clave:', key, flush=True)
    call('GET', ppath, expected=404)
    call('GET', path, expected=404)
    # Crear únicamente datos artificiales; nunca escribir sobre jugadores o fichajes reales.
    created_player = False
    cleanup_errors = []
    try:
        call('POST','/tablas/jugador', {'jugador_id':pid,'nombre':tag,'nombre_url':tag,
                                      'fecha_nacimiento':'1990-01-01','posicion':ref_player['posicion']}, 201)
        created_player = True
        call('POST','/tablas/jugador_nacionalidad', {'jugador_id':pid,'nacionalidad':nat}, 201)
        body = {'jugador_id':pid,'ventana_id':event['timestamp'],'edad':25,
                'valor_mercado':2,'fee_texto':'€1.5m', **links}
        r = call('POST','/transferencias',body,201)
        check(r['transferencia']['transfer_key']==key, 'Clave canónica inesperada')
        check(len(r['participaciones'])==2, 'Participaciones distintas de dos')
        print('POST evento + dos lados: OK', flush=True)
        r = call('GET',path)
        check(r['player_id']==pid and float(r['fee_cleaned'])==1.5, 'Reconstrucción incorrecta')
        call('POST','/transferencias',body,409)
        print('GET evento y rechazo de duplicado: OK', flush=True)
        call('PATCH',path,{'fee_texto':'€2m','valor_mercado':3})
        r = call('GET',path)
        check(float(r['fee_cleaned'])==2 and float(r['market_value'])==3, 'PATCH no reflejado en vista')
        print('PATCH y reconstrucción de importe: OK', flush=True)
        call('PATCH',path,{'origen':{'alias_id':wrong_alias['alias_id']}},409)
        r = call('GET',path)
        check(r['source_club_id']==event['source_club_id'] and float(r['fee_cleaned'])==2,
              'El cambio rechazado no se revirtió correctamente')
        print('Trigger de integridad y rollback de cambio inválido: OK', flush=True)
        call('DELETE',path)
        call('GET',path,expected=404)
        for side in ('origen','destino'):
            call('GET',registro('transferencia_club',key,side),expected=404)
        print('DELETE evento y eliminación de ambos lados: OK', flush=True)
    finally:
        # Si el POST inicial fue confirmado, todas las claves corresponden a nuestra entidad artificial.
        if created_player:
            for label, target in [('evento',path),('membresía',npath),('jugador',ppath)]:
                try:
                    call('DELETE',target)
                except RuntimeError as exc:
                    if 'HTTP 404;' not in str(exc):
                        cleanup_errors.append((label,str(exc)))
                except Exception as exc:
                    cleanup_errors.append((label,str(exc)))
            if cleanup_errors:
                raise RuntimeError(f'Limpieza incompleta de {pid}: {cleanup_errors}')
    call('GET',ppath,expected=404)
    call('GET',path,expected=404)
    print('CRUD completo de transferencia artificial, integridad y limpieza: OK',flush=True)

if __name__ == '__main__':
    main()
