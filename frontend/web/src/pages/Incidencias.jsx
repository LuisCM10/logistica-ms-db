import { useCallback, useEffect, useState } from 'react';
import { TriangleAlert, RefreshCw } from 'lucide-react';

const statusLabels = { ABIERTA: 'Abierta', EN_REVISION: 'En revisión', RESUELTA: 'Resuelta' };
const date = new Intl.DateTimeFormat('es-CO', { dateStyle: 'medium', timeStyle: 'short' });

export default function Incidencias({ role, request, notify }) {
  const [rows,setRows]=useState([]), [types,setTypes]=useState([]), [guides,setGuides]=useState([]), [orders,setOrders]=useState([]);
  const [loading,setLoading]=useState(true), [busy,setBusy]=useState(false), [filter,setFilter]=useState('TODAS'), [code,setCode]=useState('');
  const [reconcileCode,setReconcileCode]=useState('');
  const api=useCallback((path,options)=>request('/api/incidencias'+path,options),[request]);
  const refresh=useCallback(async(signal)=>{
    setLoading(true);
    try {
      const data=await Promise.all([api('/incidencias',{signal}),api('/tipos-incidencia',{signal}),request('/api/envios/guias',{signal}),request('/api/liquidacion/ordenes',{signal})]);
      if(signal?.aborted)return;
      setRows(data[0]);setTypes(data[1]);setGuides(data[2]);setOrders(data[3]);
    }catch(e){if(!signal?.aborted)notify({kind:'error',title:'No se pudo actualizar Incidencias',message:e.message});}
    finally{if(!signal?.aborted)setLoading(false);}
  },[api,request,notify]);
  useEffect(()=>{const c=new AbortController();void refresh(c.signal);return()=>c.abort();},[refresh]);
  const eligible=guides.filter(g=>['EN_RUTA','ENTREGADO'].includes(g.estado_actual)&&!orders.some(o=>o.codigo_rastreo===g.codigo_rastreo&&o.estado_pago==='LIQUIDADO'));
  const selected=eligible.find(g=>g.codigo_rastreo===code);
  const canWrite=role==='operador';
  const visibleRows = filter === 'TODAS' ? rows : rows.filter((item) => item.estado === filter);
  async function run(task,title){setBusy(true);try{const result=await task();notify({kind:result.sincronizada===false?'error':'success',title:result.sincronizada===false?'Guardado localmente; sincronización pendiente':title,message:result.error||'Información actualizada.'});await refresh();return true;}catch(e){notify({kind:'error',title:'Operación rechazada',message:e.message});await refresh();return false;}finally{setBusy(false);}}
  async function create(e){e.preventDefault();const form=e.currentTarget;const data=new FormData(form);if(!selected)return;const ok=await run(()=>api('/incidencias',{method:'POST',body:{codigo_rastreo:selected.codigo_rastreo,id_transportista:selected.id_transportista,id_tipo:Number(data.get('tipo')),descripcion:String(data.get('descripcion')).trim()}}),'Incidencia registrada');if(ok){form.reset();setCode('');}}
  return <>
    <div className="page-heading"><div><h1>Incidencias</h1><p>Registra novedades, controla penalizaciones y desbloquea pagos de forma trazable.</p></div><button className="button" disabled={loading||busy} onClick={()=>refresh()}><RefreshCw size={16}/> Actualizar</button></div>
    <section className="metrics">{[['Total',rows.length],['Abiertas / en revisión',rows.filter(i=>i.estado!=='RESUELTA').length],['Resueltas',rows.filter(i=>i.estado==='RESUELTA').length],['Bloqueantes abiertas',rows.filter(i=>i.estado!=='RESUELTA'&&i.requiere_bloqueo_pago).length]].map(([label,value])=><article className="panel metric" key={label}><span className="metric-label">{label}</span><strong className="metric-value">{value}</strong></article>)}</section>
    {canWrite?<>
    <section className="panel operation-panel"><div className="panel-heading"><div><h2><TriangleAlert size={18}/> Registrar incidencia</h2><p>Selecciona una guía en ruta o entregada, aún no liquidada.</p></div></div><form className="operation-form" onSubmit={create}>
      <label className="field"><span>Guía</span><select required value={code} onChange={e=>setCode(e.target.value)}><option value="">Seleccionar</option>{eligible.map(g=><option key={g.id_guia} value={g.codigo_rastreo}>{g.codigo_rastreo} · {g.estado_actual}</option>)}</select></label>
      <label className="field"><span>Transportista</span><input readOnly value={selected?'#'+selected.id_transportista:''}/></label>
      <label className="field"><span>Tipo</span><select name="tipo" required><option value="">Seleccionar</option>{types.map(t=><option key={t.id_tipo} value={t.id_tipo}>{t.nombre.replaceAll('_',' ')} · {t.porcentaje_penalizacion}%{t.requiere_bloqueo_pago?' · Retiene':''}</option>)}</select></label>
      <label className="field incident-description">
        <span>Descripción</span>
        <textarea name="descripcion" required maxLength={1000} rows={3} placeholder="Describe lo ocurrido" />
      </label>
      <button className="button button--primary" disabled={busy||!selected||!types.length}>Registrar</button>
    </form></section>
    <section className="panel operation-panel"><div className="panel-heading"><div><h2>Reconciliar pago</h2><p>Reintenta la sincronización de una guía tras un fallo remoto, incluso si la incidencia no llegó a guardarse.</p></div></div><form className="operation-form" onSubmit={e=>{e.preventDefault();void run(()=>api('/reconciliar/'+encodeURIComponent(reconcileCode),{method:'POST'}),'Pago reconciliado');}}><label className="field"><span>Guía</span><select required value={reconcileCode} onChange={e=>setReconcileCode(e.target.value)}><option value="">Seleccionar</option>{guides.filter(g=>!orders.some(o=>o.codigo_rastreo===g.codigo_rastreo&&o.estado_pago==='LIQUIDADO')).map(g=><option key={g.id_guia}>{g.codigo_rastreo}</option>)}</select></label><button className="button" disabled={busy||!reconcileCode}>Reconciliar</button></form></section>
    </>:<p>Perfil de solo lectura en Incidencias.</p>}
    <section className="panel" aria-labelledby="incidents-title">
      <div className="panel-heading">
        <div>
          <h2 id="incidents-title">Registro de incidencias</h2>
          <p>Las multas acumuladas se limitan al 100% del flete. Resolver libera el bloqueo cuando no quedan incidencias bloqueantes.</p>
        </div>
        <label className="field">
          <span>Estado</span>
          <select value={filter} onChange={(event) => setFilter(event.target.value)}>
            <option value="TODAS">Todas</option>
            {Object.entries(statusLabels).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
          </select>
        </label>
      </div>
      <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de incidencias">
        <table className="incident-table">
          <thead>
            <tr>
              {['Guía', 'Tipo', 'Descripción', 'Estado', 'Multa', 'Pago', 'Reporte', 'Resolución', 'Acción']
                .map((label) => <th scope="col" key={label}>{label}</th>)}
            </tr>
          </thead>
          <tbody>
            {visibleRows.map((item) => (
              <tr key={item.id_incidencia}>
                <td><strong>{item.codigo_rastreo}</strong><span className="cell-secondary">Transportista #{item.id_transportista}</span></td>
                <td>{item.tipo_incidencia.replaceAll('_', ' ')}</td>
                <td>{item.descripcion}</td>
                <td>
                  <span className={'state-badge state-badge--' + item.estado.toLowerCase()}>
                    {statusLabels[item.estado] ?? item.estado}
                  </span>
                </td>
                <td>{item.porcentaje_penalizacion}%</td>
                <td>{orders.find((order) => order.codigo_rastreo === item.codigo_rastreo)?.estado_pago || 'Sin orden'}</td>
                <td>{date.format(new Date(item.fecha_reporte))}</td>
                <td>{item.fecha_resolucion ? date.format(new Date(item.fecha_resolucion)) : '—'}</td>
                <td>{canWrite && item.estado !== 'RESUELTA' ? (
                  <div className="row-form">
                    {item.estado === 'ABIERTA' && (
                      <button className="button button--small" type="button" disabled={busy}
                        onClick={() => void run(() => api('/incidencias/' + item.id_incidencia + '/revision', { method: 'PATCH' }), 'Incidencia en revisión')}>
                        Revisar
                      </button>
                    )}
                    <button className="button button--small" type="button" disabled={busy}
                      onClick={() => void run(() => api('/incidencias/' + item.id_incidencia + '/resolver', { method: 'PATCH' }), 'Incidencia resuelta')}>
                      Resolver
                    </button>
                  </div>
                ) : '—'}</td>
              </tr>
            ))}
            {!visibleRows.length && <tr><td colSpan={9} className="empty">{loading ? 'Cargando…' : 'Sin incidencias para mostrar.'}</td></tr>}
          </tbody>
        </table>
      </div>
    </section>
  </>;
}
