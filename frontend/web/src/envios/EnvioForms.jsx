function Field({ label, children }) {
  return <label className="field"><span>{label}</span>{children}</label>;
}

function WarehouseSelect({ bodegas }) {
  return (
    <Field label="Bodega de origen">
      <select name="bodega" required>
        {!bodegas.length && <option value="">Sin bodegas disponibles</option>}
        {bodegas.map((bodega) => (
          <option key={bodega.id_bodega} value={bodega.id_bodega}>{bodega.nombre}</option>
        ))}
      </select>
    </Field>
  );
}

const definitions = {
  warehouse: { title: 'Nueva bodega', button: 'Crear bodega' },
  guide: { title: 'Registrar guía', button: 'Crear guía' },
  dispatch: { title: 'Despachar lote', button: 'Confirmar despacho' },
  sla: { title: 'Consultar cumplimiento SLA', button: 'Consultar SLA' },
};

export default function EnvioForms({ action, bodegas, carriers, working, onSubmit, sla }) {
  const definition = definitions[action];
  const hasWarehouse = action === 'guide' || action === 'dispatch';
  const hasCarrier = hasWarehouse || action === 'sla';

  return (
    <section className="panel operation-panel" aria-labelledby="operation-title">
      <div className="panel-heading"><h2 id="operation-title">{definition.title}</h2></div>
      <form
        key={action}
        className="operation-form"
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
        {hasWarehouse && <WarehouseSelect bodegas={bodegas} />}
        {hasCarrier && (
          <Field label="Transportista"><select name="transportista" required>
            <option value="">Selecciona un transportista</option>
            {carriers.filter(c => c.activo || action === 'sla').map(c => <option key={c.id_transportista} value={c.id_transportista}>#{c.id_transportista} · {c.nombre}</option>)}
          </select></Field>
        )}
        {action === 'guide' && (
          <>
            <Field label="Bodega de destino"><select name="destino" required><option value="">Selecciona destino</option>{bodegas.map(b => <option key={b.id_bodega} value={b.id_bodega}>{b.nombre} · {b.ciudad}</option>)}</select></Field>
            <Field label="Entrega estimada"><input type="datetime-local" name="estimada" required /></Field>
            <Field label="Servicio express"><input type="checkbox" name="express" /></Field>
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
        <button className="button button--primary" type="submit" disabled={Boolean(working) || (hasWarehouse && !bodegas.length) || (hasCarrier && !carriers.length)}>
          {working === action ? 'Procesando…' : definition.button}
        </button>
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
