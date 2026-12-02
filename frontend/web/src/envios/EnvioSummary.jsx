import { Boxes, PackageCheck, PackageOpen, Truck, Warehouse } from 'lucide-react';

const number = new Intl.NumberFormat('es-CO');
export const stateLabels = {
  CREADA: 'Creada',
  EN_BODEGA: 'En bodega',
  EN_RUTA: 'En ruta',
  ENTREGADO: 'Entregada',
  DEVUELTO: 'Devuelta',
};

export const states = Object.keys(stateLabels);

export function StateBadge({ state }) {
  return <span className={'state-badge state-badge--' + state.toLowerCase()}>{stateLabels[state] ?? state}</span>;
}

export function Metrics({ bodegas, guias, loading }) {
  const occupied = bodegas.reduce((total, item) => total + Number(item.ocupacion_actual), 0);
  const capacity = bodegas.reduce((total, item) => total + Number(item.capacidad_maxima), 0);
  const inTransit = guias.filter((guia) => guia.estado_actual === 'EN_RUTA').length;
  const delivered = guias.filter((guia) => guia.estado_actual === 'ENTREGADO').length;
  const cards = [
    { label: 'Bodegas', value: number.format(bodegas.length), detail: 'Centros registrados', Icon: Warehouse, color: 'blue' },
    { label: 'Ocupación', value: number.format(occupied), detail: number.format(capacity) + ' cupos totales', Icon: Boxes, color: 'purple' },
    { label: 'Guías en ruta', value: number.format(inTransit), detail: number.format(guias.length) + ' guías registradas', Icon: Truck, color: 'amber' },
    { label: 'Entregas', value: number.format(delivered), detail: 'Guías entregadas', Icon: PackageCheck, color: 'green' },
  ];

  return (
    <section className="metrics" aria-label="Indicadores de Envíos">
      {cards.map(({ label, value, detail, Icon, color }) => (
        <article className="panel metric" key={label}>
          <div className="metric-top">
            <span>{label}</span>
            <span className={'metric-icon metric-icon--' + color}><Icon size={19} aria-hidden="true" /></span>
          </div>
          <strong className="metric-value">{loading ? '—' : value}</strong>
          {!loading && <span className="metric-detail">{detail}</span>}
        </article>
      ))}
    </section>
  );
}

export function WarehouseCapacity({ bodegas, loading }) {
  return (
    <section className="panel" aria-labelledby="capacity-title">
      <div className="panel-heading">
        <div>
          <h2 id="capacity-title">Capacidad de bodegas</h2>
          <p>Ocupación frente a los cupos disponibles</p>
        </div>
        <Warehouse size={19} className="panel-icon" aria-hidden="true" />
      </div>
      <div className="warehouse-list">
        {bodegas.map((bodega) => {
          const occupied = Number(bodega.ocupacion_actual);
          const capacity = Number(bodega.capacidad_maxima);
          const percentage = capacity > 0 ? Math.round((occupied / capacity) * 100) : 0;
          return (
            <div className="warehouse-row" key={bodega.id_bodega}>
              <div>
                <span className="warehouse-name">{bodega.nombre}</span>
                <small>{bodega.ciudad} · {bodega.estado}</small>
              </div>
              <span className="warehouse-count">{number.format(occupied)} / {number.format(capacity)}</span>
              <progress
                aria-label={'Ocupación de ' + bodega.nombre}
                value={Math.min(percentage, 100)}
                max="100"
                className={percentage >= 100 ? 'progress-full' : percentage >= 75 ? 'progress-warning' : ''}
              />
            </div>
          );
        })}
        {!bodegas.length && <p className="empty">{loading ? 'Cargando bodegas…' : 'Sin bodegas para mostrar.'}</p>}
      </div>
    </section>
  );
}

export function TrackingCode({ guia }) {
  return (
    <span className="tracking-code">
      <span className="tracking-icon"><PackageOpen size={16} aria-hidden="true" /></span>
      <span><strong>{guia.codigo_rastreo}</strong><small>Guía #{guia.id_guia}</small></span>
    </span>
  );
}

export function WarehouseName({ bodegas, id }) {
  return bodegas.find((bodega) => bodega.id_bodega === id)?.nombre ?? (id == null ? '—' : '#' + id);
}
