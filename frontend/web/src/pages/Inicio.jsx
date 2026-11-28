import { ArrowRight, Boxes, Truck } from 'lucide-react';
import { Link } from 'react-router';
import { Metrics, StateBadge, TrackingCode, WarehouseCapacity, WarehouseName } from '../envios/EnvioSummary.jsx';

export default function Inicio({ envios }) {
  return (
    <>
      <section className="hero">
        <div className="hero-copy">
          <h1>Resumen de operaciones</h1>
          <p>Consulta la capacidad de las bodegas y el estado de las guías de envío.</p>
          <Link to="/envios" className="button button--hero">
            Abrir Envíos y Bodegas <ArrowRight size={17} aria-hidden="true" />
          </Link>
        </div>
        <div className="hero-art" aria-hidden="true">
          <Boxes className="hero-boxes" strokeWidth={1} />
          <Truck className="hero-truck" strokeWidth={1.2} />
        </div>
      </section>
      <Metrics {...envios} />
      <div className="overview-grid">
        <section className="panel" aria-labelledby="recent-title">
          <div className="panel-heading">
            <div>
              <h2 id="recent-title">Guías recientes</h2>
              <p>Últimas guías registradas en Envíos</p>
            </div>
            <Link to="/envios" className="text-link">Ver todas <ArrowRight size={15} aria-hidden="true" /></Link>
          </div>
          <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de guías recientes">
            <table className="recent-table">
              <thead><tr><th scope="col">Código</th><th scope="col">Bodega de origen</th><th scope="col">Estado</th></tr></thead>
              <tbody>
                {envios.guias.slice(0, 5).map((guia) => (
                  <tr key={guia.id_guia}>
                    <td><TrackingCode guia={guia} /></td>
                    <td><WarehouseName bodegas={envios.bodegas} id={guia.id_bodega_origen} /></td>
                    <td><StateBadge state={guia.estado_actual} /></td>
                  </tr>
                ))}
                {!envios.guias.length && <tr><td colSpan={3} className="empty">{envios.loading ? 'Cargando guías…' : 'Sin guías para mostrar.'}</td></tr>}
              </tbody>
            </table>
          </div>
        </section>
        <WarehouseCapacity {...envios} />
      </div>
    </>
  );
}
