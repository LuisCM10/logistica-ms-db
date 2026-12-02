import { useEffect, useRef, useState } from 'react';
import { ChartNoAxesCombined, PackagePlus, Truck, Warehouse, X } from 'lucide-react';
import EnvioForms from '../envios/EnvioForms.jsx';
import { Metrics, WarehouseCapacity } from '../envios/EnvioSummary.jsx';
import { HistoryTable, ShipmentTable } from '../envios/EnvioTables.jsx';

const actions = [
  ['guide', 'Registrar guía', PackagePlus],
  ['warehouse', 'Nueva bodega', Warehouse],
  ['dispatch', 'Despachar lote', Truck],
  ['sla', 'Consultar SLA', ChartNoAxesCombined],
];

const operations = {
  warehouse: {
    path: () => '/bodegas',
    body: (form) => ({
      nombre: form.get('nombre').trim(),
      ciudad: form.get('ciudad').trim(),
      capacidad_maxima: Number(form.get('capacidad')),
    }),
    title: 'Bodega creada',
    message: (data) => data.nombre + ' quedó registrada con ' + data.capacidad_maxima + ' cupos.',
  },
  guide: {
    path: () => '/guias',
    body: (form) => ({
      codigo_rastreo: form.get('codigo').trim(),
      id_bodega_origen: Number(form.get('bodega')),
      id_bodega_destino: Number(form.get('destino')),
      fecha_entrega_estimada: form.get('estimada'),
      express: form.get('express') === 'on',
      id_transportista: Number(form.get('transportista')),
      peso_kg: Number(form.get('peso')),
      volumen_m3: Number(form.get('volumen')),
      estado_actual: form.get('estado'),
    }),
    title: 'Guía registrada',
    message: (data) => data.codigo_rastreo + ' quedó registrada.',
  },
  dispatch: {
    path: (form) => '/bodegas/' + form.get('bodega') + '/despachar',
    body: (form) => ({ id_transportista: Number(form.get('transportista')) }),
    title: 'Lote despachado',
    message: (data) => data.mensaje,
  },
};

function guideFormError(error) {
  const detail = error.payload?.detail;
  if (error.status === 400 && typeof detail === 'string') {
    if (/^Bodega \d+ sin capacidad o inactiva$/i.test(detail)) {
      return { field: 'bodega', message: 'La bodega está llena o inactiva. Elige otra bodega de origen.' };
    }
    if (detail === 'Transportista inexistente o inactivo') {
      return { field: 'transportista', message: 'Elige un transportista activo.' };
    }
  }
  return { message: error.message };
}

export default function Envios({ envios, notify, role, request }) {
  const [carriers, setCarriers] = useState([]);
  useEffect(() => {
    const controller = new AbortController();
    request('/api/liquidacion/transportistas', { signal: controller.signal }).then(setCarriers).catch(e => {
      if (!controller.signal.aborted) notify({kind:'error',title:'Transportistas no disponibles',message:e.message});
    });
    return () => controller.abort();
  }, [request, notify]);
  const [action, setAction] = useState(null);
  const [working, setWorking] = useState(null);
  const [formError, setFormError] = useState(null);
  const [sla, setSla] = useState(null);
  const [history, setHistory] = useState(null);
  const historyPanel = useRef(null);
  const historyRequest = useRef(null);
  const historySelection = useRef(null);
  const historyOrigin = useRef(null);

  useEffect(() => () => historyRequest.current?.abort(), []);

  async function openHistory(guia, trigger) {
    historyRequest.current?.abort();
    const controller = new AbortController();
    historyRequest.current = controller;
    historySelection.current = guia.id_guia;
    setHistory({ guia, rows: [], message: 'Cargando historial…' });
    if (trigger) {
      historyOrigin.current = { button: trigger, scrollY: window.scrollY };
      historyPanel.current?.scrollIntoView({ block: 'start' });
      historyPanel.current?.focus({ preventScroll: true });
    }

    try {
      const rows = await envios.api('/guias/' + guia.id_guia + '/historial', { signal: controller.signal });
      if (!controller.signal.aborted) setHistory({ guia, rows });
    } catch (error) {
      if (controller.signal.aborted) return;
      setHistory({ guia, rows: [], message: 'No se pudo cargar el historial.' });
      notify({ kind: 'error', title: 'Error al consultar el historial', message: error.message });
    }
  }

  function closeHistory() {
    historyRequest.current?.abort();
    historySelection.current = null;
    const origin = historyOrigin.current;
    historyOrigin.current = null;
    setHistory(null);
    requestAnimationFrame(() => {
      if (origin?.button.isConnected) {
        window.scrollTo({ top: origin.scrollY });
        origin.button.focus({ preventScroll: true });
      } else {
        const table = document.getElementById('guias');
        table?.scrollIntoView({ block: 'start' });
        table?.focus({ preventScroll: true });
      }
    });
  }

  async function runOperation(key, task, onError) {
    setWorking(key);
    try {
      await task();
    } catch (error) {
      if (onError) onError(error);
      else notify({ kind: 'error', title: 'No se completó la operación', message: error.message });
    } finally {
      setWorking(null);
    }
  }

  async function submitAction(key, form) {
    setFormError(null);
    await runOperation(key, async () => {
      if (key === 'sla') {
        setSla(null);
        setSla(await envios.api('/transportistas/' + form.get('transportista') + '/cumplimiento'));
        return;
      }

      const operation = operations[key];
      const data = await envios.api(operation.path(form), { method: 'POST', body: operation.body(form) });
      notify({ kind: 'success', title: operation.title, message: operation.message(data) });
      await envios.refresh();
    }, (error) => setFormError({ ...(key === 'guide' ? guideFormError(error) : { message: error.message }), action: key }));
  }

  async function changeStatus(guia, estado, destino) {
    await runOperation('estado-' + guia.id_guia, async () => {
      const data = await envios.api('/guias/' + guia.id_guia + '/estado', {
        method: 'PATCH',
        body: { estado_actual: estado, ...(destino ? {id_bodega_destino:Number(destino)} : {}) },
      });
      notify({ kind: data.liquidacion_sincronizada === false ? 'error' : 'success', title: data.liquidacion_sincronizada === false ? 'Entrega registrada; pago pendiente de sincronizar' : 'Estado actualizado', message: data.liquidacion_error || data.codigo_rastreo + ' pasó a ' + data.estado_actual + '.' });
      await envios.refresh();
      if (historySelection.current === guia.id_guia) await openHistory(guia);
    });
  }

  async function retry(guia) {
    await runOperation('estado-' + guia.id_guia, async () => {
      await envios.api('/guias/' + guia.id_guia + '/sincronizar', {method:'POST'});
      notify({kind:'success', title:'Orden sincronizada', message:guia.codigo_rastreo});
      await envios.refresh();
    });
  }
  return (
    <>
      <div className="page-heading">
        <div>
          <h1>Envíos y Bodegas</h1>
          <p>Opera las bodegas, despacha guías y consulta su trazabilidad.</p>
        </div>
        <span className={'service-status service-status--' + envios.status.envios}>
          {envios.status.envios === 'online' ? 'Envíos en línea' : envios.status.envios === 'offline' ? 'Envíos sin conexión' : 'Verificando Envíos'}
        </span>
      </div>
      <Metrics {...envios} />
      <div className="operations" aria-label="Acciones de Envíos">
        {actions.filter(([key]) => role === 'operador' || key === 'sla').map(([key, label, Icon], index) => (
          <button
            key={key}
            type="button"
            className={'button' + (index === 0 ? ' button--primary' : '')}
            aria-expanded={action === key}
            disabled={Boolean(working)}
            onClick={() => {
              setFormError(null);
              setAction((current) => current === key ? null : key);
            }}
          >
            <Icon size={17} aria-hidden="true" /> {label}
          </button>
        ))}
        {action && <button className="icon-button" type="button" aria-label="Cerrar formulario" disabled={Boolean(working)} onClick={() => setAction(null)}><X size={19} aria-hidden="true" /></button>}
      </div>
      {action && (
        <EnvioForms action={action} bodegas={envios.bodegas} carriers={carriers} working={working} onSubmit={submitAction} sla={sla}
          error={formError?.action === action ? formError : null} onClearError={() => setFormError(null)} />
      )}
      <ShipmentTable {...envios} working={working} onHistory={openHistory} onStatus={changeStatus} onRetry={retry} canWrite={role === 'operador'} />
      <HistoryTable history={history} panelRef={historyPanel} onClose={closeHistory} />
      <WarehouseCapacity {...envios} />
    </>
  );
}
