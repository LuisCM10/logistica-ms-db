import { useEffect, useRef } from 'react';

function Field({ label, children, controlId, error }) {
  if (controlId) {
    return (
      <div className="field">
        <label htmlFor={controlId}>{label}</label>
        {children}
        {error && <span className="field-error" id={controlId + '-error'} role="alert">{error}</span>}
      </div>
    );
  }
  return <label className="field"><span>{label}</span>{children}</label>;
}

function WarehouseSelect({ bodegas, error }) {
  return (
    <Field label="Bodega de origen" controlId="envio-origen" error={error}>
      <select id="envio-origen" name="bodega" required aria-invalid={error ? true : undefined}
        aria-describedby={error ? 'envio-origen-error' : undefined}>
        {!bodegas.length && <option value="">Sin bodegas disponibles</option>}
        {bodegas.map((bodega) => (
          <option key={bodega.id_bodega} value={bodega.id_bodega}>{bodega.nombre}</option>
        ))}
      </select>
    </Field>
  );
}

const definitions = {
  warehouse: { title: 'Nueva bodega', button: 'Crear bodega', busy: 'Creando bodega…' },
  guide: { title: 'Registrar guía', button: 'Guardar guía', busy: 'Guardando guía…' },
  dispatch: { title: 'Despachar lote', button: 'Confirmar despacho', busy: 'Despachando lote…' },
  sla: { title: 'Consultar cumplimiento SLA', button: 'Consultar SLA', busy: 'Consultando SLA…' },
};

export default function EnvioForms({ action, bodegas, carriers, working, onSubmit, sla, error, onClearError }) {
  const formRef = useRef(null);
  const errorRef = useRef(null);
  const definition = definitions[action];
  const hasWarehouse = action === 'guide' || action === 'dispatch';
  const hasCarrier = hasWarehouse || action === 'sla';
  const availableCarriers = carriers.filter((carrier) => carrier.activo || action === 'sla');
  const warehouseError = error?.field === 'bodega' ? error.message : undefined;
  const carrierError = error?.field === 'transportista' ? error.message : undefined;
  const blockedReason = hasWarehouse && !bodegas.length
    ? 'Se necesita una bodega de origen para continuar.'
    : hasCarrier && !availableCarriers.length ? 'Se necesita un transportista disponible para continuar.' : null;

  useEffect(() => {
    if (!error) return;
    const target = error.field ? formRef.current?.elements.namedItem(error.field) : errorRef.current;
    target?.focus();
  }, [error]);

  return (
    <section className="panel operation-panel" aria-labelledby="operation-title">
      <div className="panel-heading"><h2 id="operation-title">{definition.title}</h2></div>
      <form
        ref={formRef}
        key={action}
        className="operation-form"
        aria-busy={working === action}
        onChange={(event) => {
          if (error?.field === event.target.name) onClearError();
        }}
        onSubmit={(event) => {
          event.preventDefault();
          void onSubmit(action, new FormData(event.currentTarget));
        }}
      >
        {action === 'warehouse' && (
          <>
            <Field label="Nombre"><input name="nombre" required /></Field>
            <Field label="Ciudad"><input name="ciudad" required /></Field>
            <Field label="Capacidad máxima"><input name="capacidad" type="number" defaultValue="3" required /></Field>
          </>
        )}
        {action === 'guide' && <Field label="Código de rastreo"><input name="codigo" required /></Field>}
        {hasWarehouse && <WarehouseSelect bodegas={bodegas} error={warehouseError} />}
        {hasCarrier && (
          <Field label="Transportista" controlId="envio-transportista" error={carrierError}>
            <select id="envio-transportista" name="transportista" required aria-invalid={carrierError ? true : undefined}
              aria-describedby={carrierError ? 'envio-transportista-error' : undefined}>
              <option value="">Selecciona un transportista</option>
              {availableCarriers.map(c => <option key={c.id_transportista} value={c.id_transportista}>#{c.id_transportista} · {c.nombre}</option>)}
            </select>
          </Field>
        )}
        {action === 'guide' && (
          <>
            <Field label="Bodega de destino"><select name="destino" required><option value="">Selecciona destino</option>{bodegas.map(b => <option key={b.id_bodega} value={b.id_bodega}>{b.nombre} · {b.ciudad}</option>)}</select></Field>
            <Field label="Entrega estimada"><input type="datetime-local" name="estimada" required /></Field>
            <label className="check-field"><input type="checkbox" name="express" /> Servicio express</label>
            <Field label="Peso (kg)"><input name="peso" type="number" min="0.01" step="any" defaultValue="5" required /></Field>
            <Field label="Volumen (m³)"><input name="volumen" type="number" min="0.001" step="any" defaultValue="0.04" required /></Field>
            <Field label="Estado inicial">
              <select name="estado">
                <option value="EN_BODEGA">En bodega</option>
                <option value="CREADA">Creada</option>
              </select>
            </Field>
          </>
        )}
        {error && !error.field && (
          <p ref={errorRef} tabIndex={-1} className="form-feedback form-feedback--error" role="alert">{error.message}</p>
        )}
        <div className="form-actions">
          {blockedReason && <p id="envio-submit-reason" className="field-hint">{blockedReason}</p>}
          <button className="button button--primary" type="submit" disabled={Boolean(working) || Boolean(blockedReason)}
            aria-describedby={blockedReason ? 'envio-submit-reason' : undefined}>
            {working === action ? definition.busy : definition.button}
          </button>
        </div>
      </form>
      {action === 'sla' && sla && (
        <div className="sla-result" role="status">
          <strong>{sla.entregas_evaluadas ? Number(sla.porcentaje_cumplimiento).toLocaleString('es-CO', { maximumFractionDigits: 2 })+'%' : 'Sin datos'}</strong>
          <span>Entregas a tiempo del transportista #{sla.id_transportista} · {sla.entregas_evaluadas} evaluadas</span>
        </div>
      )}
    </section>
  );
}
