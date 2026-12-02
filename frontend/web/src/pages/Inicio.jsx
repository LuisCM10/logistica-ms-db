import { ArrowRight, Search } from 'lucide-react';
import { Link, useNavigate } from 'react-router';
import { Metrics, StateBadge, TrackingCode, WarehouseCapacity, WarehouseName } from '../envios/EnvioSummary.jsx';

function shipmentLink(code) {
  return '/envios?' + new URLSearchParams({ guia: code }).toString() + '#guias';
}

export default function Inicio({ envios }) {
  const navigate = useNavigate();

  function search(event) {
    event.preventDefault();
    const code = new FormData(event.currentTarget).get('guia').trim();
    navigate(code ? shipmentLink(code) : '/envios#guias');
  }

  return (
    <>
      <section className="hero">
        <div className="hero-copy">
          <h1>Resumen de operaciones</h1>
          <p>Consulta el estado de los envíos y la capacidad disponible en tus bodegas.</p>
        </div>
        <form className="hero-search" onSubmit={search} role="search" aria-label="Buscar una guía">
          <label htmlFor="quick-tracking-code">Consultar una guía</label>
          <div className="hero-search-controls">
            <div className="search-input">
              <Search size={17} aria-hidden="true" />
              <input id="quick-tracking-code" name="guia" type="search" placeholder="Código de rastreo"
                required autoComplete="off" spellCheck={false} />
            </div>
            <button type="submit" className="button button--primary">Buscar guía</button>
          </div>
        </form>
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
                    <td>
                      <Link className="tracking-link" to={shipmentLink(guia.codigo_rastreo)}
                        aria-label={'Consultar guía ' + guia.codigo_rastreo}>
                        <TrackingCode guia={guia} />
                      </Link>
                    </td>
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
