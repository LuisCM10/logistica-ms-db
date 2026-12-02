import { useEffect, useRef } from 'react';
import { ArrowLeft, History, Search, X } from 'lucide-react';
import { useLocation, useSearchParams } from 'react-router';
import { StateBadge, TrackingCode, WarehouseName, stateLabels, states } from './EnvioSummary.jsx';

const transitions = {CREADA:['EN_BODEGA','DEVUELTO'], EN_BODEGA:['EN_RUTA','DEVUELTO'], EN_RUTA:['ENTREGADO','DEVUELTO','EN_BODEGA'], ENTREGADO:[], DEVUELTO:[]};

export function ShipmentTable({ guias, bodegas, loading, working, onHistory, onStatus, onRetry, canWrite }) {
  const [params, setParams] = useSearchParams();
  const { hash } = useLocation();
  const panel = useRef(null);
  const codeField = useRef(null);
  const code = params.get('guia') ?? '';
  const requestedState = params.get('estado');
  const state = states.includes(requestedState) ? requestedState : '';
  const search = code.trim().toLowerCase();
  const filtering = Boolean(search || state);
  const visible = guias.filter((guia) =>
    guia.codigo_rastreo.toLowerCase().includes(search) && (!state || guia.estado_actual === state),
  );
  const resultText = visible.length === 1 ? '1 guía' : visible.length + ' guías';

  useEffect(() => {
    if (hash === '#guias') {
      panel.current?.scrollIntoView({ block: 'start' });
      panel.current?.focus({ preventScroll: true });
    }
  }, [hash]);

  function updateFilters(nextCode, nextState) {
    const next = new URLSearchParams(params);
    if (nextCode) next.set('guia', nextCode);
    else next.delete('guia');
    if (nextState) next.set('estado', nextState);
    else next.delete('estado');
    setParams(next, { replace: true });
  }

  function clearFilters() {
    updateFilters('', '');
    codeField.current?.focus();
  }

  return (
    <section id="guias" ref={panel} tabIndex={-1} className="panel shipment-panel" aria-labelledby="shipments-title">
      <div className="panel-heading">
        <h2 id="shipments-title">Guías de envío</h2>
        <p className="shipment-count" role="status">{loading ? 'Actualizando guías…' : resultText}</p>
      </div>
      <div className="shipment-filters" role="search" aria-label="Filtrar guías">
        <div className="field">
          <label htmlFor="shipment-code">Código de rastreo</label>
          <div className="search-input">
            <Search size={17} aria-hidden="true" />
            <input id="shipment-code" ref={codeField} type="search" value={code}
              onChange={(event) => updateFilters(event.target.value, state)}
              placeholder="Buscar por código" autoComplete="off" spellCheck={false} />
          </div>
        </div>
        <div className="field">
          <label htmlFor="shipment-state">Estado</label>
          <select id="shipment-state" value={state} onChange={(event) => updateFilters(code, event.target.value)}>
            <option value="">Todos los estados</option>
            {states.map((value) => <option key={value} value={value}>{stateLabels[value]}</option>)}
          </select>
        </div>
        {filtering && (visible.length > 0 || loading) && (
          <button type="button" className="button" onClick={clearFilters}>
            <X size={15} aria-hidden="true" /> Limpiar filtros
          </button>
        )}
      </div>
      <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de guías de envío" hidden={!visible.length}>
        <table className={'shipment-table' + (canWrite ? '' : ' shipment-table--read-only')}>
          <thead>
            <tr>
              <th scope="col">Código</th>
              <th scope="col">Estado</th>
              <th scope="col">Historial</th>
              <th scope="col">Bodega de origen</th>
              <th scope="col">Transportista</th>
              <th scope="col">Peso / volumen</th>
              {canWrite && <th scope="col">Cambiar estado</th>}
            </tr>
          </thead>
          <tbody>
            {visible.map((guia) => (
              <tr key={guia.id_guia}>
                <td><TrackingCode guia={guia} /></td>
                <td>
                  <StateBadge state={guia.estado_actual} />
                  {guia.estado_actual === 'ENTREGADO' && guia.liquidacion_sincronizada !== null && (
                    <span className="cell-secondary">{guia.liquidacion_sincronizada ? 'Pago sincronizado' : 'Pago por sincronizar'}</span>
                  )}
                  {guia.fecha_entrega_estimada && <span className="cell-secondary">SLA: {date.format(new Date(guia.fecha_entrega_estimada))}</span>}
                </td>
                <td>
                  <button type="button" className="button button--small history-button"
                    aria-label={'Historial de ' + guia.codigo_rastreo}
                    onClick={(event) => void onHistory(guia, event.currentTarget)}
                  ><History size={16} aria-hidden="true" /> Ver</button>
                </td>
                <td><WarehouseName bodegas={bodegas} id={guia.id_bodega_origen} /><span className="cell-secondary">Destino: <WarehouseName bodegas={bodegas} id={guia.id_bodega_destino} /></span></td>
                <td>#{guia.id_transportista}</td>
                <td>{guia.peso_kg} kg<span className="cell-secondary">{guia.volumen_m3} m³</span></td>
                {canWrite && <td>
                  {guia.liquidacion_sincronizada === false && <button type="button" className="button button--small" disabled={Boolean(working)} onClick={() => onRetry(guia)} title={guia.liquidacion_error || ''}>Reintentar pago</button>}
                  {((transitions[guia.estado_actual]?.length > 0) || (guia.estado_actual === 'ENTREGADO' && !guia.id_bodega_destino)) ? <form
                    className="row-form"
                    onSubmit={(event) => {
                      event.preventDefault();
                      const form = new FormData(event.currentTarget);
                      void onStatus(guia, form.get('estado'), form.get('destino'));
                    }}
                  >
                    <select
                      aria-label={'Estado para ' + guia.codigo_rastreo}
                      key={guia.estado_actual}
                      name="estado"
                      defaultValue={guia.estado_actual}
                    >
                      {[guia.estado_actual, ...(transitions[guia.estado_actual] ?? [])].map((state) => <option key={state} value={state}>{state.replaceAll('_', ' ')}</option>)}
                    </select>
                    {!guia.id_bodega_destino && <select name="destino" aria-label="Asignar destino histórico" required><option value="">Asignar destino</option>{bodegas.map(b => <option key={b.id_bodega} value={b.id_bodega}>{b.nombre}</option>)}</select>}
                    <button type="submit" className="button button--small" disabled={Boolean(working)}>
                      {working === 'estado-' + guia.id_guia ? 'Guardando…' : 'Aplicar'}
                    </button>
                  </form> : <span className="cell-secondary">Estado final</span>}
                </td>}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {!visible.length && (
        <div className="empty actionable-empty">
          <p>{loading ? 'Cargando guías…' : filtering ? 'Ninguna guía coincide con los filtros.' : 'Sin guías para mostrar.'}</p>
          {filtering && !loading && <button type="button" className="button" onClick={clearFilters}>
            <X size={15} aria-hidden="true" /> Limpiar filtros
          </button>}
        </div>
      )}
    </section>
  );
}

const date = new Intl.DateTimeFormat('es-CO', { dateStyle: 'medium', timeStyle: 'short' });

export function HistoryTable({ history, panelRef, onClose }) {
  return (
    <section ref={panelRef} tabIndex={-1} className="panel history-panel" aria-labelledby="history-title">
      <div className="panel-heading">
        <div>
          <h2 id="history-title">{history ? 'Historial de ' + history.guia.codigo_rastreo : 'Historial de estados'}</h2>
          <p>{history ? 'Cambios de estado registrados para esta guía' : 'Selecciona el historial de una guía en la tabla.'}</p>
        </div>
        {history ? (
          <button type="button" className="button history-back" onClick={onClose}>
            <ArrowLeft size={17} aria-hidden="true" /> Volver a la guía
          </button>
        ) : <History size={20} className="panel-icon" aria-hidden="true" />}
      </div>
      {history && (
        <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de historial">
          <table className="history-table">
            <thead>
              <tr>
                <th scope="col">Registro</th>
                <th scope="col">Estado anterior</th>
                <th scope="col">Estado nuevo</th>
                <th scope="col">Observación</th>
                <th scope="col">Usuario BD</th>
                <th scope="col">Fecha</th>
              </tr>
            </thead>
            <tbody>
              {history.rows.map((row) => (
                <tr key={row.id_historial}>
                  <td>#{row.id_historial}</td>
                  <td>{row.estado_anterior ? <StateBadge state={row.estado_anterior} /> : 'Inicio'}</td>
                  <td><StateBadge state={row.estado_nuevo} /></td>
                  <td>{row.observacion ?? '—'}</td>
                  <td>{row.usuario_bd ?? '—'}</td>
                  <td>{row.fecha_cambio ? date.format(new Date(row.fecha_cambio)) : '—'}</td>
                </tr>
              ))}
              {!history.rows.length && (
                <tr><td colSpan={6} className="empty">
                  {history.message ?? 'Esta guía aún no tiene cambios registrados.'}
                </td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}
