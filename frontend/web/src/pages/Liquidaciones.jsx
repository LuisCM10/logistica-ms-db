import { useRef, useState } from 'react';
import {
  Calculator, CheckCircle2, FileSpreadsheet, Lock, PlusCircle,
  Receipt, RefreshCw, ShieldAlert, Wallet, X,
} from 'lucide-react';
import { useLiquidaciones } from '../liquidaciones/useLiquidaciones.js';

const number = new Intl.NumberFormat('es-CO');
const money = new Intl.NumberFormat('es-CO', {
  style: 'currency',
  currency: 'COP',
  maximumFractionDigits: 0,
});

const orderLabels = {
  PENDIENTE: 'Pendiente',
  RETENIDO: 'Retenido',
  LIQUIDADO: 'Liquidado',
};

const settlementStates = ['BORRADOR', 'APROBADA', 'PAGADA'];
const settlementLabels = {
  BORRADOR: 'Borrador',
  APROBADA: 'Aprobada',
  PAGADA: 'Pagada',
};

const actions = [
  ['quote', 'Cotizar flete', Calculator],
  ['settle', 'Ejecutar corte de liquidación', FileSpreadsheet],
  ['order', 'Registrar orden de pago', Receipt],
  ['rate', 'Nueva tarifa de zona', PlusCircle],
  ['carrier', 'Nuevo transportista', PlusCircle],
];

const settlementActions = {
  BORRADOR: { next: 'APROBADA', label: 'Aprobar corte', busy: 'Aprobando corte…' },
  APROBADA: { next: 'PAGADA', label: 'Marcar como pagada', busy: 'Registrando pago…' },
};

function SettlementProgress({ settlement }) {
  const currentIndex = settlementStates.indexOf(settlement.estado);
  return (
    <ol className="settlement-progress" aria-label={'Progreso del corte #' + settlement.id_liquidacion}>
      {settlementStates.map((state, index) => (
        <li key={state} aria-current={index === currentIndex ? 'step' : undefined}
          className={index < currentIndex ? 'settlement-step--done' : undefined}>
          {settlementLabels[state]}
        </li>
      ))}
    </ol>
  );
}

function retentionReason(order) {
  if (order.sincronizacion_pendiente) return 'Pide a Operador conciliar el pago en Incidencias.';
  if (order.incidencia_bloqueante) return 'Pide a Operador resolver la incidencia bloqueante.';
  return null;
}

function StatusBadge({ value, labels }) {
  return (
    <span className={'state-badge state-badge--' + String(value).toLowerCase()}>
      {labels[value] ?? value}
    </span>
  );
}

function Field({ label, hint, children }) {
  return (
    <label className="field">
      <span>{label}</span>
      {children}
      {hint && <small className="field-hint">{hint}</small>}
    </label>
  );
}

function normalizeText(value) {
  return String(value ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .trim()
    .toLowerCase();
}

function CityAutocomplete({ name, label, value, onChange, cities, placeholder }) {
  const [open, setOpen] = useState(false);
  const query = normalizeText(value);
  const matches = cities
    .filter((city) => !query || normalizeText(city).includes(query))
    .sort((a, b) => {
      const aStarts = query && normalizeText(a).startsWith(query) ? 0 : 1;
      const bStarts = query && normalizeText(b).startsWith(query) ? 0 : 1;
      return aStarts - bStarts || a.localeCompare(b, 'es');
    });

  return (
    <label className="field">
      <span>{label}</span>
      <div className="autocomplete">
        <input
          name={name}
          value={value}
          placeholder={placeholder}
          autoComplete="off"
          required
          onFocus={() => setOpen(true)}
          onBlur={() => setOpen(false)}
          onChange={(event) => {
            onChange(event.target.value);
            setOpen(true);
          }}
          onKeyDown={(event) => {
            if (event.key === 'Escape') setOpen(false);
          }}
        />
        {open && matches.length > 0 && (
          <ul className="autocomplete-list" role="listbox" aria-label={`Sugerencias de ${label}`}>
            {matches.map((city) => (
              <li key={city} role="option" aria-selected={normalizeText(city) === query}>
                <button
                  type="button"
                  className="autocomplete-option"
                  onMouseDown={(event) => {
                    event.preventDefault();
                    onChange(city);
                    setOpen(false);
                  }}
                >
                  {city}
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>
    </label>
  );
}

function todayIso() {
  return new Date().toISOString().slice(0, 10);
}

function EstadoCuenta({ estadoCuenta, loading }) {
  return (
    <section className="panel" aria-labelledby="estado-cuenta-title">
      <div className="panel-heading">
        <div>
          <h2 id="estado-cuenta-title">Estado de cuenta por transportista</h2>
          <p>Órdenes pendientes, retenidas y liquidadas</p>
        </div>
        <Wallet size={19} className="panel-icon" aria-hidden="true" />
      </div>
      <div className="warehouse-list">
        {estadoCuenta.map((item) => (
          <div className="warehouse-row" key={item.id_transportista}>
            <div>
              <span className="warehouse-name">#{item.id_transportista} · {item.nombre}</span>
              <small>
                Pendientes: {number.format(item.ordenes_pendientes)} ({money.format(item.saldo_pendiente)}) · Retenidas:{' '}
                {number.format(item.ordenes_retenidas)} ({money.format(item.saldo_retenido)})
              </small>
            </div>
            <span className="warehouse-count">Liquidado: {money.format(item.saldo_total_liquidado)}</span>
          </div>
        ))}
        {!estadoCuenta.length && (
          <p className="empty">{loading ? 'Cargando estado de cuenta…' : 'Sin estados de cuenta para mostrar.'}</p>
        )}
      </div>
    </section>
  );
}

export default function Liquidaciones({ role, request, notify }) {
  const { estadoCuenta, tarifas, ordenes, liquidaciones, status, loading, api, refresh } =
    useLiquidaciones(request, role, notify);

  const [action, setAction] = useState('quote');
  const [working, setWorking] = useState(null);
  const [quote, setQuote] = useState(null);
  const [quoteOrigin, setQuoteOrigin] = useState('');
  const [quoteDestination, setQuoteDestination] = useState('');
  const [quoteVolume, setQuoteVolume] = useState('0.004');
  const [orderFilter, setOrderFilter] = useState('TODAS');
  const [cutEmpty, setCutEmpty] = useState(false);
  const [paymentConfirmation, setPaymentConfirmation] = useState(null);
  const retainedTab = useRef(null);
  const canManage = role === 'liquidador';

  const originCities = [...new Set(tarifas.map((t) => t.origen_ciudad))];
  const normalizedOrigin = normalizeText(quoteOrigin);
  const matchingOriginRoutes = normalizedOrigin
    ? tarifas.filter((t) => normalizeText(t.origen_ciudad) === normalizedOrigin)
    : [];
  const destinationCities = [
    ...new Set((matchingOriginRoutes.length ? matchingOriginRoutes : tarifas).map((t) => t.destino_ciudad)),
  ];

  const pendingOrders = ordenes.filter((item) => item.estado_pago === 'PENDIENTE');
  const retainedOrders = ordenes.filter((item) => item.estado_pago === 'RETENIDO');
  const settledOrders = ordenes.filter((item) => item.estado_pago === 'LIQUIDADO');

  const totalPending = estadoCuenta.reduce((acc, row) => acc + Number(row.saldo_pendiente ?? 0), 0);
  const totalRetained = estadoCuenta.reduce((acc, row) => acc + Number(row.saldo_retenido ?? 0), 0);
  const totalSettled = estadoCuenta.reduce((acc, row) => acc + Number(row.saldo_total_liquidado ?? 0), 0);

  const filteredOrders = orderFilter === 'TODAS'
    ? ordenes
    : ordenes.filter((item) => item.estado_pago === orderFilter);

  const cards = [
    {
      label: 'Saldo pendiente',
      value: money.format(totalPending),
      detail: `${number.format(pendingOrders.length)} orden(es) lista(s) para corte`,
      Icon: Wallet,
      color: 'amber',
    },
    {
      label: 'Saldo retenido',
      value: money.format(totalRetained),
      detail: `${number.format(retainedOrders.length)} órdenes retenidas`,
      Icon: ShieldAlert,
      color: 'purple',
    },
    {
      label: 'Saldo liquidado',
      value: money.format(totalSettled),
      detail: `${number.format(settledOrders.length)} orden(es) cerrada(s)`,
      Icon: CheckCircle2,
      color: 'green',
    },
    {
      label: 'Cortes emitidos',
      value: number.format(liquidaciones.length),
      detail: `${number.format(tarifas.length)} ruta(s) tarifaria(s) activa(s)`,
      Icon: FileSpreadsheet,
      color: 'blue',
    },
  ];

  function viewRetainedOrders() {
    setOrderFilter('RETENIDO');
    retainedTab.current?.focus();
  }

  async function runOperation(key, task, handleError) {
    setWorking(key);
    try {
      await task();
    } catch (error) {
      if (!handleError?.(error)) {
        notify({
          kind: 'error',
          title: error.status ? `Operación rechazada (HTTP ${error.status})` : 'No se completó la operación',
          message: error.message,
        });
      }
    } finally {
      setWorking(null);
    }
  }

  async function handleFormSubmit(key, form) {
    setCutEmpty(false);
    await runOperation(key, async () => {
      if (key === 'quote') {
        const params = new URLSearchParams({
          origen: String(form.get('origen') ?? '').trim(),
          destino: String(form.get('destino') ?? '').trim(),
          peso_kg: String(form.get('peso_kg') ?? ''),
          volumen_m3: String(form.get('volumen_m3') ?? '0'),
          express: String(form.get('express') === 'on'),
        });
        const result = await api('/tarifas/cotizar?' + params.toString());
        setQuote(result);
        notify({
          kind: 'success',
          title: 'Flete cotizado desde PostgreSQL',
          message: `${result.origen} → ${result.destino}: ${money.format(result.valor_flete)} (peso cobrable ${result.peso_cobrable} kg).`,
        });
        return;
      }

      if (key === 'settle') {
        const result = await api('/liquidaciones/generar', {
          method: 'POST',
          body: {
            id_transportista: Number(form.get('id_transportista')),
            fecha_corte: form.get('fecha_corte') || todayIso(),
          },
        });
        notify({
          kind: 'success',
          title: 'Corte de liquidación ejecutado',
          message: result.mensaje,
        });
        await refresh();
        return;
      }

      if (key === 'order') {
        const created = await api('/ordenes', {
          method: 'POST',
          body: {
            codigo_rastreo: String(form.get('codigo_rastreo') ?? '').trim(),
            id_transportista: Number(form.get('id_transportista')),
          },
        });
        notify({
          kind: 'success',
          title: 'Orden de pago registrada',
          message: `${created.codigo_rastreo} registrada en estado ${created.estado_pago}.`,
        });
        await refresh();
        return;
      }

      if (key === 'carrier') {
        const created = await api('/transportistas',{method:'POST',body:{nombre:String(form.get('nombre')).trim(),documento:String(form.get('documento')).trim()}});
        notify({kind:'success',title:'Transportista registrado',message:created.nombre});await refresh();return;
      }
      if (key === 'rate') {
        const created = await api('/tarifas', {
          method: 'POST',
          body: {
            origen_ciudad: String(form.get('origen_ciudad') ?? '').trim(),
            destino_ciudad: String(form.get('destino_ciudad') ?? '').trim(),
            tarifa_base: Number(form.get('tarifa_base')),
            costo_por_kg: Number(form.get('costo_por_kg')),
            recargo_express: Number(form.get('recargo_express') || 0),
          },
        });
        notify({
          kind: 'success',
          title: 'Tarifa creada',
          message: `Ruta ${created.origen_ciudad} → ${created.destino_ciudad} configurada.`,
        });
        await refresh();
      }
    }, (error) => {
      if (key !== 'settle' || error.status !== 400 || !error.message.startsWith('No existen ordenes PENDIENTE')) return false;
      setCutEmpty(true);
      return true;
    });
  }

  async function toggleRetention(orden) {
    const accion = orden.estado_pago === 'RETENIDO' ? 'liberar' : 'retener';
    await runOperation('orden-' + orden.id_orden, async () => {
      const updated = await api(`/ordenes/${encodeURIComponent(orden.codigo_rastreo)}/${accion}`, {
        method: 'PATCH',
      });
      notify({
        kind: 'success',
        title: accion === 'retener' ? 'Orden retenida' : 'Orden liberada',
        message: `${updated.codigo_rastreo} pasó a ${updated.estado_pago}.`,
      });
      await refresh();
    });
  }

  async function changeSettlementState(liq, target) {
    await runOperation('liq-' + liq.id_liquidacion, async () => {
      const updated = await api(`/liquidaciones/${liq.id_liquidacion}/estado`, {
        method: 'PATCH',
        body: { estado: target },
      });
      notify({
        kind: 'success',
        title: 'Estado de liquidación actualizado',
        message: `Liquidación #${updated.id_liquidacion} cambió a ${updated.estado}.`,
      });
      setPaymentConfirmation(null);
      await refresh();
    });
  }

  const heading = (
      <div className="page-heading">
        <div>
          <h1>Tarifas y Liquidaciones</h1>
          <p>{role === 'liquidador'
            ? 'Cotiza fletes, revisa órdenes retenidas y ejecuta cortes por transportista.'
            : 'Consulta fletes, órdenes y estados de cuenta por transportista.'}</p>
        </div>
        <div className="topbar-actions">
          <span className={'service-status service-status--' + status}>
            {status === 'online' ? 'Liquidación en línea' : status === 'offline' ? 'Liquidación sin conexión' : 'Verificando Liquidación'}
          </span>
          <button type="button" className="button" disabled={loading} onClick={() => void refresh()}>
            <RefreshCw size={16} className={loading ? 'spinning' : ''} aria-hidden="true" /> Actualizar
          </button>
        </div>
      </div>
  );

  return (
    <>
      {heading}
      <section className="metrics" aria-label="Indicadores financieros de Liquidación">
        {cards.map(({ label, value, detail, Icon, color }) => (
          <article className="panel metric" key={label}>
            <div className="metric-top">
              <span>{label}</span>
              <span className={'metric-icon metric-icon--' + color}><Icon size={19} aria-hidden="true" /></span>
            </div>
            <strong className="metric-value">{loading ? '—' : value}</strong>
            <span className="metric-detail">{detail}</span>
          </article>
        ))}
      </section>

      <div className="operations" aria-label="Acciones de Tarifas y Liquidación">
        {actions.filter(([key]) => canManage || key === 'quote').map(([key, label, Icon], index) => (
          <button
            key={key}
            type="button"
            className={'button' + (index === 0 ? ' button--primary' : '')}
            aria-expanded={action === key}
            disabled={Boolean(working)}
            onClick={() => {
              setCutEmpty(false);
              setAction((current) => (current === key ? null : key));
            }}
          >
            <Icon size={17} aria-hidden="true" /> {label}
          </button>
        ))}
        {action && (
          <button className="icon-button" type="button" aria-label="Cerrar formulario" disabled={Boolean(working)} onClick={() => setAction(null)}>
            <X size={19} aria-hidden="true" />
          </button>
        )}
      </div>

      {action && (
        <section className="panel operation-panel" aria-labelledby="liq-op-title">
          <div className="panel-heading">
            <div>
              <h2 id="liq-op-title">
                {actions.find(([key]) => key === action)?.[1]}
              </h2>
              <p>
                {action === 'quote' && 'PostgreSQL compara peso físico vs. peso volumétrico (volumen_m3 × 250) sobre tarifas_zona.'}
                {action === 'settle' && 'Ejecuta CALL sp_generar_liquidacion: consolida órdenes PENDIENTE y excluye automáticamente las RETENIDO.'}
                {action === 'order' && 'Recupera una orden de una guía entregada; el flete y las multas se calculan desde los datos reales.'}
                {action === 'rate' && 'Registra una nueva ruta tarifaria en tarifas_zona.'}
              </p>
            </div>
          </div>
          <form
            key={action}
            className="operation-form"
            aria-busy={working === action}
            onSubmit={(event) => {
              event.preventDefault();
              void handleFormSubmit(action, new FormData(event.currentTarget));
            }}
          >
            {action === 'quote' && (
              <>
                <CityAutocomplete
                  name="origen"
                  label="Ciudad origen"
                  value={quoteOrigin}
                  onChange={setQuoteOrigin}
                  cities={originCities}
                  placeholder="Escribe para buscar (ej. Barranquilla)"
                />
                <CityAutocomplete
                  name="destino"
                  label="Ciudad destino"
                  value={quoteDestination}
                  onChange={setQuoteDestination}
                  cities={destinationCities}
                  placeholder="Escribe para buscar (ej. Sabanagrande)"
                />
                <Field label="Peso físico (kg)">
                  <input name="peso_kg" type="number" step="0.01" min="0.01" defaultValue="1" required />
                </Field>
                <Field
                  label="Volumen (m³)"
                  hint={`Equivale a ${(Math.max(Number(quoteVolume) || 0, 0) * 250).toFixed(2)} kg volumétricos (ej. caja 20×20×10 cm = 0.004 m³)`}
                >
                  <input
                    name="volumen_m3"
                    type="number"
                    step="0.001"
                    min="0"
                    value={quoteVolume}
                    onChange={(event) => setQuoteVolume(event.target.value)}
                    required
                  />
                </Field>
                <label className="check-field"><input name="express" type="checkbox" /> Servicio express</label>
              </>
            )}

            {action === 'settle' && (
              <>
                <Field label="Transportista">
                  <select name="id_transportista" defaultValue={estadoCuenta[0]?.id_transportista ?? 1} required
                    onChange={() => setCutEmpty(false)}>
                    {estadoCuenta.map((item) => (
                      <option key={item.id_transportista} value={item.id_transportista}>
                        #{item.id_transportista} · {item.nombre} ({item.ordenes_pendientes} pendientes / {item.ordenes_retenidas} retenidas)
                      </option>
                    ))}
                    {!estadoCuenta.length && <option value="1">Transportista #1</option>}
                  </select>
                </Field>
                <Field label="Fecha de corte">
                  <input name="fecha_corte" type="date" defaultValue={todayIso()} required />
                </Field>
              </>
            )}

            {action === 'order' && (
              <>
                <Field label="Código de rastreo">
                  <input name="codigo_rastreo" placeholder="GUIA-1011" required />
                </Field>
                <Field label="Transportista">
                  <select name="id_transportista" defaultValue={estadoCuenta[0]?.id_transportista ?? 1} required>
                    {estadoCuenta.map((item) => (
                      <option key={item.id_transportista} value={item.id_transportista}>
                        #{item.id_transportista} · {item.nombre}
                      </option>
                    ))}
                    {!estadoCuenta.length && <option value="1">Transportista #1</option>}
                  </select>
                </Field>

              </>
            )}

            {action === 'carrier' && <><Field label="Nombre"><input name="nombre" required maxLength={120}/></Field><Field label="Documento"><input name="documento" required maxLength={30}/></Field></>}
            {action === 'rate' && (
              <>
                <Field label="Ciudad origen">
                  <input name="origen_ciudad" placeholder="Bogotá" required />
                </Field>
                <Field label="Ciudad destino">
                  <input name="destino_ciudad" placeholder="Medellín" required />
                </Field>
                <Field label="Tarifa base (COP)">
                  <input name="tarifa_base" type="number" step="0.01" min="0" defaultValue="12000" required />
                </Field>
                <Field label="Costo por kg (COP)">
                  <input name="costo_por_kg" type="number" step="0.01" min="0.01" defaultValue="2500" required />
                </Field>
                <Field label="Recargo express (COP)">
                  <input name="recargo_express" type="number" step="0.01" min="0" defaultValue="0" />
                </Field>
              </>
            )}

            {action === 'settle' && cutEmpty && (
              <div className="form-feedback" role="status">
                <p>Este transportista no tiene órdenes pendientes para el corte.</p>
                <button type="button" className="button" onClick={viewRetainedOrders}>Ver órdenes retenidas</button>
              </div>
            )}
            <div className="form-actions">
              <button className="button button--primary" type="submit" disabled={Boolean(working)}>
                {working === action ? 'Procesando…' : action === 'settle' ? 'Generar corte' : actions.find(([key]) => key === action)?.[1]}
              </button>
            </div>
          </form>

          {action === 'quote' && quote && (
            <div className="sla-result" role="status">
              <strong>{money.format(quote.valor_flete)}</strong>
              <span>
                Ruta <strong>{quote.origen} → {quote.destino}</strong> · Base {money.format(quote.tarifa_base ?? 0)} + ({quote.peso_cobrable} kg ×{' '}
                {money.format(quote.costo_por_kg ?? 0)}/kg) · Peso físico: <strong>{quote.peso_kg} kg</strong> vs. Volumétrico:{' '}
                <strong>{quote.peso_volumetrico} kg</strong> (se cobra <strong>{quote.criterio_peso}</strong>). {quote.express && `Recargo express: ${money.format(quote.recargo_express)}.`}
              </span>
            </div>
          )}
        </section>
      )}

      <section className="panel" aria-labelledby="ordenes-title">
        <div className="panel-heading financial-heading">
          <div>
            <h2 id="ordenes-title">Órdenes de Pago por Envío</h2>
            <p>Solo las órdenes pendientes entran al corte. Montos en COP.</p>
          </div>
          <div className="db-tabs" style={{ padding: 0 }} role="group" aria-label="Filtrar órdenes por estado">
            {['TODAS', 'PENDIENTE', 'RETENIDO', 'LIQUIDADO'].map((estado) => (
              <button
                key={estado}
                ref={estado === 'RETENIDO' ? retainedTab : undefined}
                type="button"
                className="button button--small"
                aria-pressed={orderFilter === estado}
                onClick={() => setOrderFilter(estado)}
              >
                {estado === 'TODAS' ? 'Todas' : orderLabels[estado]}
              </button>
            ))}
          </div>
        </div>
        <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de órdenes de pago" hidden={!filteredOrders.length}>
          <table className="shipment-table">
            <thead>
              <tr>
                <th scope="col">Orden</th>
                <th scope="col">Código rastreo</th>
                <th scope="col">Transportista</th>
                <th scope="col" className="amount">Flete</th>
                <th scope="col" className="amount">Bono</th>
                <th scope="col" className="amount">Multa</th>
                <th scope="col" className="amount">Neto</th>
                <th scope="col">Estado</th>
                <th scope="col">Liquidación</th>
                {canManage && <th scope="col">Acción</th>}
              </tr>
            </thead>
            <tbody>
              {filteredOrders.map((orden) => {
                const reason = retentionReason(orden);
                const releasing = orden.estado_pago === 'RETENIDO';
                const processing = working === 'orden-' + orden.id_orden;
                const reasonId = 'retention-reason-' + orden.id_orden;
                return (
                  <tr key={orden.id_orden}>
                  <td>#{orden.id_orden}</td>
                  <td><strong>{orden.codigo_rastreo}</strong></td>
                  <td>{orden.transportista_nombre} (#{orden.id_transportista})</td>
                  <td className="amount">{money.format(orden.valor_flete)}</td>
                  <td className="amount">{money.format(orden.monto_bono)}</td>
                  <td className="amount">{money.format(orden.monto_multa)}</td>
                  <td className="amount"><strong>{money.format(orden.neto_orden)}</strong></td>
                  <td><StatusBadge value={orden.estado_pago} labels={orderLabels} />{orden.sincronizacion_pendiente&&<span className="cell-secondary">Sincronización pendiente</span>}{orden.incidencia_bloqueante&&<span className="cell-secondary">Incidencia bloqueante</span>}</td>
                  <td>{orden.id_liquidacion ? `Liq #${orden.id_liquidacion}` : '—'}</td>
                  {canManage && <td>
                    {orden.estado_pago === 'LIQUIDADO' ? '—' : (
                      <div className="financial-action">
                      <button
                        type="button"
                        className="button button--small"
                        disabled={Boolean(working) || Boolean(reason)}
                        aria-describedby={reason ? reasonId : undefined}
                        onClick={() => void toggleRetention(orden)}
                      >
                        {releasing ? (processing ? 'Liberando…' : 'Liberar') : (processing ? 'Reteniendo…' : 'Retener')}
                      </button>
                      {reason && <span className="field-hint" id={reasonId}>{reason}</span>}
                      </div>
                    )}
                  </td>}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
        {!filteredOrders.length && (
          <div className="empty actionable-empty">
            <p>{loading ? 'Cargando órdenes de pago…' : 'No hay órdenes para este estado.'}</p>
            {!loading && orderFilter === 'PENDIENTE' && retainedOrders.length > 0 && (
              <button type="button" className="button" onClick={viewRetainedOrders}>Ver órdenes retenidas</button>
            )}
          </div>
        )}
      </section>

      <div className="settlement-layout">
        <section className="panel" aria-labelledby="liquidaciones-title">
          <div className="panel-heading">
            <div>
              <h2 id="liquidaciones-title">Cortes de Liquidación</h2>
              <p>El corte queda cerrado al registrarse como pagado.</p>
            </div>
            <Lock size={19} className="panel-icon" aria-hidden="true" />
          </div>
          <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de liquidaciones">
            <table className="history-table">
              <thead>
                <tr>
                  <th scope="col">ID</th>
                  <th scope="col">Transportista</th>
                  <th scope="col">Corte</th>
                  <th scope="col" className="amount">Órdenes</th>
                  <th scope="col" className="amount">Neto</th>
                  <th scope="col">Progreso</th>
                  {canManage && <th scope="col">Acción</th>}
                </tr>
              </thead>
              <tbody>
                {liquidaciones.map((liq) => {
                  const next = settlementActions[liq.estado];
                  const confirming = liq.estado === 'APROBADA' && paymentConfirmation === liq.id_liquidacion;
                  const processing = working === 'liq-' + liq.id_liquidacion;
                  const confirmationId = 'payment-confirmation-' + liq.id_liquidacion;
                  return (
                    <tr key={liq.id_liquidacion}>
                      <td>#{liq.id_liquidacion}</td>
                      <td>{liq.transportista_nombre}</td>
                      <td>{liq.fecha_corte}</td>
                      <td className="amount">{number.format(liq.total_ordenes)}</td>
                      <td className="amount"><strong>{money.format(liq.total_neto)}</strong></td>
                      <td><SettlementProgress settlement={liq} /></td>
                      {canManage && <td>
                        {next ? <div className="financial-action">
                          {confirming && <p className="field-hint" id={confirmationId}>Confirma que el pago ya se realizó.</p>}
                          <button
                            type="button"
                            className={'button button--small' + (confirming ? ' button--primary' : '')}
                            disabled={Boolean(working)}
                            aria-describedby={confirming ? confirmationId : undefined}
                            onClick={() => {
                              if (next.next === 'PAGADA' && !confirming) setPaymentConfirmation(liq.id_liquidacion);
                              else void changeSettlementState(liq, next.next);
                            }}
                          >
                            {processing ? next.busy : confirming ? 'Confirmar pago' : next.label}
                          </button>
                          {confirming && <button type="button" className="button button--small" disabled={Boolean(working)}
                            onClick={(event) => {
                              const actionButton = event.currentTarget.previousElementSibling;
                              setPaymentConfirmation(null);
                              actionButton?.focus();
                            }}>Cancelar</button>}
                        </div> : '—'}
                      </td>}
                    </tr>
                  );
                })}
                {!liquidaciones.length && (
                  <tr>
                    <td colSpan={canManage ? 7 : 6} className="empty">
                      {loading ? 'Cargando liquidaciones…' : 'Aún no se han generado cortes de liquidación.'}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        <EstadoCuenta estadoCuenta={estadoCuenta} loading={loading} />
      </div>

      <section className="panel" aria-labelledby="tarifas-title">
        <div className="panel-heading">
          <div>
            <h2 id="tarifas-title">Tarifas Configuradas por Zona (tarifas_zona)</h2>
            <p>Rutas disponibles para el cálculo de fletes en <code>fn_calcular_flete</code></p>
          </div>
          <Calculator size={19} className="panel-icon" aria-hidden="true" />
        </div>
        <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de tarifas">
          <table className="recent-table">
            <thead>
              <tr>
                <th scope="col">ID</th>
                <th scope="col">Origen</th>
                <th scope="col">Destino</th>
                <th scope="col" className="amount">Tarifa base</th>
                <th scope="col" className="amount">Costo / kg</th>
                <th scope="col" className="amount">Recargo express</th>
              </tr>
            </thead>
            <tbody>
              {tarifas.map((tarifa) => (
                <tr key={tarifa.id_tarifa}>
                  <td>#{tarifa.id_tarifa}</td>
                  <td><strong>{tarifa.origen_ciudad}</strong></td>
                  <td><strong>{tarifa.destino_ciudad}</strong></td>
                  <td className="amount">{money.format(tarifa.tarifa_base)}</td>
                  <td className="amount">{money.format(tarifa.costo_por_kg)}</td>
                  <td className="amount">{money.format(tarifa.recargo_express)}</td>
                </tr>
              ))}
              {!tarifas.length && (
                <tr>
                  <td colSpan={6} className="empty">
                    {loading ? 'Cargando tarifas…' : 'Sin tarifas disponibles para el perfil actual.'}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </>
  );
}
