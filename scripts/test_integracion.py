"""Prueba real de extremo a extremo. Requiere Docker Compose activo y Python 3.10+.
Crea datos identificados E2E; usa transportista nuevo para no liquidar órdenes ajenas.
"""
import json, os, urllib.request, urllib.error, uuid, sys, subprocess
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
from urllib.parse import urlsplit

root = Path(__file__).resolve().parents[1]
env_file = root / '.env'
for line in env_file.read_text(encoding='utf-8-sig').splitlines() if env_file.exists() else []:
    if '=' in line and not line.lstrip().startswith('#'):
        key,value=line.split('=',1);os.environ.setdefault(key.strip(),value.strip().strip('"\''))
base = os.getenv('CARGOPULSE_URL', 'http://127.0.0.1:3000').rstrip('/')
passwords={r:os.getenv('ROLE_'+r.upper()+'_PASSWORD',r+'-demo-2026') for r in ('operador','liquidador','auditor')}
def req(path,role=None,method='GET',body=None,expected=200):
    headers={'Accept':'application/json'}
    if role:headers.update({'X-DB-Role':role,'X-Role-Password':passwords[role]})
    if body is not None:headers['Content-Type']='application/json'
    request=urllib.request.Request(base+path,data=json.dumps(body).encode() if body is not None else None,method=method,headers=headers)
    try:
        with urllib.request.urlopen(request,timeout=20) as response: status=response.status;data=json.load(response)
    except urllib.error.HTTPError as error:status=error.code;data=json.loads(error.read())
    if status!=expected:raise AssertionError(f'{method} {path}: esperaba {expected}, recibió {status}: {data}')
    return data


def compose(*args, capture=False):
    return subprocess.run(
        ['docker', 'compose', *args], cwd=root, check=True, capture_output=capture, text=True,
    ).stdout


def database_ids():
    services = ('db-envios', 'db-liquidacion', 'db-incidencias')
    ids = {service: compose('ps', '-q', service, capture=True).strip() for service in services}
    if not all(ids.values()):
        raise AssertionError('Las tres bases deben estar activas en el proyecto Compose seleccionado.')
    return ids


def main():
    restart = '--reiniciar' in sys.argv
    if restart:
        target = urlsplit(base)
        host_port = compose('port', 'api-gateway', '80', capture=True).strip()
        if target.hostname not in {'127.0.0.1', 'localhost', '::1'} or not host_port.endswith(f':{target.port or 80}'):
            raise AssertionError('CARGOPULSE_URL debe apuntar al puerto local del Gateway de este proyecto Compose.')
        containers_before = database_ids()
    for domain in ('envios','liquidacion','incidencias','auditoria'):assert req('/api/'+domain+'/health')['status']=='ok'
    assert req('/health')['status']=='ok'
    req('/api/envios/bodegas',expected=401)
    stamp=uuid.uuid4().hex[:10].upper();codigo='E2E-'+stamp
    warehouse={'nombre':codigo,'ciudad':'Barranquilla','capacidad_maxima':1}
    req('/api/envios/bodegas','auditor','POST',warehouse,403)
    req('/api/liquidacion/transportistas','operador','POST',{'nombre':codigo,'documento':codigo},403)
    carrier=req('/api/liquidacion/transportistas','liquidador','POST',{'nombre':codigo,'documento':codigo},201)['id_transportista']
    bodega=req('/api/envios/bodegas','operador','POST',warehouse,201)['id_bodega']
    payload={'codigo_rastreo':codigo,'id_bodega_origen':bodega,'id_bodega_destino':bodega,'id_transportista':carrier,'peso_kg':2,'volumen_m3':0.004,'estado_actual':'EN_BODEGA','fecha_entrega_estimada':(datetime.now()+timedelta(days=2)).isoformat(timespec='seconds')}
    guia=req('/api/envios/guias','operador','POST',payload,201); gid=guia['id_guia']
    req('/api/envios/guias','operador','POST',{**payload,'codigo_rastreo':codigo+'-EXTRA'},400)
    def occupancy():return next(b['ocupacion_actual'] for b in req('/api/envios/bodegas','auditor') if b['id_bodega']==bodega)
    assert occupancy()==1
    req(f'/api/envios/guias/{gid}/estado','operador','PATCH',{'estado_actual':'ENTREGADO'},400)
    req(f'/api/envios/bodegas/{bodega}/despachar','operador','POST',{'id_transportista':carrier});assert occupancy()==0
    req(f'/api/envios/guias/{gid}/estado','operador','PATCH',{'estado_actual':'EN_BODEGA'});assert occupancy()==1
    req(f'/api/envios/guias/{gid}/estado','operador','PATCH',{'estado_actual':'EN_RUTA'});assert occupancy()==0
    types=req('/api/incidencias/tipos-incidencia','operador');tipo=next(x['id_tipo'] for x in types if x['nombre']=='DANO_PARCIAL')
    i1=req('/api/incidencias/incidencias','operador','POST',{'codigo_rastreo':codigo,'id_transportista':carrier,'id_tipo':tipo,'descripcion':'E2E daño 1'},201);assert i1['sincronizada']
    i2=req('/api/incidencias/incidencias','operador','POST',{'codigo_rastreo':codigo,'id_transportista':carrier,'id_tipo':tipo,'descripcion':'E2E daño 2'},201);assert i2['sincronizada']
    delivered=req(f'/api/envios/guias/{gid}/estado','operador','PATCH',{'estado_actual':'ENTREGADO'});assert delivered['liquidacion_sincronizada'], delivered
    def order():
        matches=[o for o in req('/api/liquidacion/ordenes','auditor') if o['codigo_rastreo']==codigo];assert len(matches)==1;return matches[0]
    o=order();assert o['estado_pago']=='RETENIDO';assert Decimal(str(o['monto_multa']))==Decimal(str(o['valor_flete']))*Decimal('0.4')
    req(f'/api/envios/guias/{gid}/sincronizar','operador','POST');assert order()['id_orden']==o['id_orden']
    req('/api/liquidacion/liquidaciones/generar','liquidador','POST',{'id_transportista':carrier},400)
    req(f'/api/liquidacion/ordenes/{codigo}/liberar','liquidador','PATCH',expected=409)
    req(f"/api/incidencias/incidencias/{i1['id_incidencia']}/revision",'operador','PATCH')
    req(f"/api/incidencias/incidencias/{i1['id_incidencia']}/resolver",'operador','PATCH');assert order()['estado_pago']=='RETENIDO'
    req(f"/api/incidencias/incidencias/{i2['id_incidencia']}/resolver",'operador','PATCH');assert order()['estado_pago']=='PENDIENTE';assert Decimal(str(order()['monto_multa']))==Decimal(str(o['monto_multa']))
    manual_hold = req(f'/api/liquidacion/ordenes/{codigo}/retener', 'liquidador', 'PATCH')
    assert manual_hold['estado_pago'] == 'RETENIDO' and manual_hold['retencion_manual']
    released = req(f'/api/liquidacion/ordenes/{codigo}/liberar', 'liquidador', 'PATCH')
    assert released['estado_pago'] == 'PENDIENTE' and not released['retencion_manual']
    settlement=req('/api/liquidacion/liquidaciones/generar','liquidador','POST',{'id_transportista':carrier},201)['liquidacion'];lid=settlement['id_liquidacion'];assert settlement['total_ordenes']==1
    assert order()['estado_pago']=='LIQUIDADO'
    req(f'/api/liquidacion/liquidaciones/{lid}/estado','liquidador','PATCH',{'estado':'PAGADA'},400)
    req(f'/api/liquidacion/liquidaciones/{lid}/estado','liquidador','PATCH',{'estado':'APROBADA'})
    req(f'/api/liquidacion/liquidaciones/{lid}/estado','liquidador','PATCH',{'estado':'PAGADA'})
    req(f'/api/liquidacion/liquidaciones/{lid}/estado','liquidador','PATCH',{'estado':'BORRADOR'},400)
    assert req(f'/api/envios/transportistas/{carrier}/cumplimiento','auditor')['porcentaje_cumplimiento']==100
    print(f'PASS: integración, aforo, RBAC, multas, dos incidencias, idempotencia, corte y SLA. Guía: {codigo}; liquidación: {lid}.')
    if restart:
        def snapshot():
            guia = next(g for g in req('/api/envios/guias', 'auditor') if g['id_guia'] == gid)
            corte = next(l for l in req('/api/liquidacion/liquidaciones', 'auditor') if l['id_liquidacion'] == lid)
            incidents = req('/api/incidencias/incidencias', 'auditor')
            resolved = [
                next(i for i in incidents if i['id_incidencia'] == saved['id_incidencia'])
                for saved in (i1, i2)
            ]
            assert guia['estado_actual'] == 'ENTREGADO'
            assert corte['estado'] == 'PAGADA'
            assert all(i['estado'] == 'RESUELTA' for i in resolved)
            return guia, order(), corte, resolved

        records_before = snapshot()
        try:
            compose('down')
        finally:
            compose('up', '-d', '--wait', '--wait-timeout', '180')
        containers_after = database_ids()
        for service, old_id in containers_before.items():
            new_id = containers_after[service]
            assert old_id != new_id, f'El contenedor de {service} debe recrearse.'
            print(f'{service}: {old_id[:12]} -> {new_id[:12]}', flush=True)
        assert records_before == snapshot(), f'Los registros de {codigo} cambiaron al recrear los contenedores.'
        print(f'PASS: persistencia en las tres bases. Guía #{gid}, orden #{o["id_orden"]}, liquidación #{lid}, incidencias #{i1["id_incidencia"]} y #{i2["id_incidencia"]}.')
    print('Los datos E2E se conservan para verificar persistencia y auditoría.')
if __name__=='__main__':main()
