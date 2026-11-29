import { useState } from 'react';
import {
  Ban, CheckCircle2, ClipboardList, Database, Eye, History,
  Lock, PlusCircle, RefreshCw, ShieldAlert, ShieldCheck, Trash2, Warehouse,
} from 'lucide-react';
import { useAuditoria } from '../auditoria/useAuditoria.js';
import { StateBadge } from '../envios/EnvioSummary.jsx';

const number = new Intl.NumberFormat('es-CO');
const date = new Intl.DateTimeFormat('es-CO', { dateStyle: 'medium', timeStyle: 'short' });

const roleLabels = {
  operador: 'Operador',
  liquidador: 'Liquidador',
  auditor: 'Auditor',
};

const domainLabels = {
  incidencias: 'db_incidencias',
  envios: 'db_envios',
  liquidacion: 'db_liquidacion',
};

const securityTests = [
  {
    key: 'delete_auditoria',
    db: 'incidencias',
    operacion: 'delete_auditoria',
    label: 'Simular Intento de Borrado en Auditoría (DELETE)',
    primary: true,
    Icon: Trash2,
  },
  {
    key: 'insert_incidencia',
    db: 'incidencias',
    operacion: 'insert_incidencia',
    label: 'Simular Escritura no autorizada (INSERT Incidencia)',
    Icon: PlusCircle,
  },
  {
    key: 'delete_historial',
    db: 'envios',
    operacion: 'delete_historial',
    label: 'Simular Borrado Historial Envíos (DELETE)',
    Icon: Trash2,
  },
  {
    key: 'insert_bodega',
    db: 'envios',
    operacion: 'insert_bodega',
    label: 'Simular Crear Bodega (INSERT)',
    Icon: PlusCircle,
  },
  {
    key: 'insert_transportista',
    db: 'liquidacion',
    operacion: 'insert_transportista',
    label: 'Simular Crear Transportista (INSERT)',
    Icon: PlusCircle,
  },
  {
    key: 'delete_liquidacion',
    db: 'liquidacion',
    operacion: 'delete_liquidacion',
    label: 'Simular Borrado Liquidación (DELETE)',
    Icon: Trash2,
  },
  {
    key: 'select_vista',
    db: 'envios',
    operacion: 'select_vista',
    label: 'Probar Lectura de Vista (SELECT)',
    Icon: Eye,
  },
];

function PermissionPill({ allowed }) {
  return (
    <span className={'perm-pill ' + (allowed ? 'perm-pill--allow' : 'perm-pill--deny')}>
      {allowed ? <CheckCircle2 size={13} aria-hidden="true" /> : <Ban size={13} aria-hidden="true" />}
      {allowed ? 'Permitido' : 'Bloqueado'}
    </span>
  );
}

export default function Auditoria({ role, request, notify }) {
  const { data, diagnostico, status, loading, refresh, runPermissionTest } = useAuditoria(request, role, notify);
  const [selectedDb, setSelectedDb] = useState('incidencias');
  const [testingKey, setTestingKey] = useState(null);
  const [lastResult, setLastResult] = useState(null);

  const activeMotor = diagnostico.motores.find((motor) => motor.dominio === selectedDb) ?? diagnostico.motores[0];

  async function executeTest(test) {
    setTestingKey(test.key);
    try {
      const response = await runPermissionTest({ db: test.db, operacion: test.operacion });
      setLastResult({
        blocked: false,
        status: 200,
        title: test.label,
        message: response.mensaje,
        pgcode: null,
        usuario_bd: response.usuario_bd,
        base_datos: response.base_datos,
        perfil: response.perfil_solicitado,
      });
      notify({
        kind: 'success',
        title: 'Operación permitida por PostgreSQL',
        message: `${response.mensaje} (Usuario BD: ${response.usuario_bd} en ${response.base_datos})`,
      });
    } catch (error) {
      const payload = error.payload ?? {};
      const httpStatus = error.status ?? 403;
      setLastResult({
        blocked: true,
        status: httpStatus,
        title: test.label,
        message: error.message,
        pgcode: payload.pgcode ?? '42501',
        usuario_bd: payload.usuario_bd ?? data.usuario_bd_incidencias,
        base_datos: payload.base_datos ?? domainLabels[test.db],
        perfil: payload.perfil_solicitado ?? role,
      });
      notify({
        kind: 'error',
        title: `Bloqueo RBAC de PostgreSQL (HTTP ${httpStatus})`,
        message: error.message,
      });
    } finally {
      setTestingKey(null);
    }
  }

  const cards = [
    {
      label: 'Perfil activo',
      value: roleLabels[role] ?? role,
      detail: 'BD incidencias: ' + data.usuario_bd_incidencias,
      Icon: ShieldCheck,
      color: 'blue',
    },
    {
      label: 'Motores supervisados',
      value: number.format(diagnostico.motores.length || 3),
      detail: 'envíos, liquidación, incidencias',
      Icon: Database,
      color: 'purple',
    },
    {
      label: 'Bitácora incidencias',
      value: number.format(data.bitacora_auditoria.length),
      detail: 'Vista vw_bitacora_auditoria',
      Icon: ClipboardList,
      color: 'amber',
    },
    {
      label: 'Trazabilidad envíos',
      value: number.format(data.historial_envios.length),
      detail: 'Tabla inmutable historial_estados',
      Icon: History,
      color: 'green',
    },
  ];

  return (
    <>
      <div className="page-heading">
        <div>
          <h1>Auditoría y Consola de Seguridad</h1>
          <p>Supervisa la bitácora inmutable, verifica los permisos RBAC en vivo y prueba rechazos nativos de PostgreSQL.</p>
        </div>
        <div className="topbar-actions">
          <span className={'service-status service-status--' + status}>
            {status === 'online' ? 'Auditoría en línea' : status === 'offline' ? 'Auditoría sin conexión' : 'Verificando Auditoría'}
          </span>
          <button
            type="button"
            className="button"
            disabled={loading}
            onClick={() => void refresh()}
          >
            <RefreshCw size={16} className={loading ? 'spinning' : ''} aria-hidden="true" /> Actualizar
          </button>
        </div>
      </div>

      <section className="metrics" aria-label="Indicadores de Auditoría y Seguridad">
        {cards.map(({ label, value, detail, Icon, color }) => (
          <article className="panel metric" key={label}>
            <div className="metric-top">
              <span>{label}</span>
              <span className={'metric-icon metric-icon--' + color}><Icon size={19} aria-hidden="true" /></span>
            </div>
            <strong className="metric-value">{loading && label !== 'Perfil activo' ? '—' : value}</strong>
            <span className="metric-detail">{detail}</span>
          </article>
        ))}
      </section>

      <section className="panel" aria-labelledby="rbac-console-title">
        <div className="panel-heading">
          <div>
            <h2 id="rbac-console-title">Consola de Seguridad RBAC</h2>
            <p>
              Dispara operaciones SQL controladas usando el perfil seleccionado arriba (<strong>{roleLabels[role] ?? role}</strong>).
              Las pruebas exitosas se revierten automáticamente para no alterar los datos.
            </p>
          </div>
          <Lock size={20} className="panel-icon" aria-hidden="true" />
        </div>
        <div className="rbac-console">
          <div className="operations" aria-label="Simulaciones RBAC">
            {securityTests.map((test) => {
              const Icon = test.Icon;
              return (
                <button
                  key={test.key}
                  type="button"
                  className={'button' + (test.primary ? ' button--danger' : '')}
                  disabled={Boolean(testingKey)}
                  onClick={() => void executeTest(test)}
                >
                  <Icon size={16} aria-hidden="true" />
                  {testingKey === test.key ? 'Probando…' : test.label}
                </button>
              );
            })}
          </div>

          {lastResult && (
            <div
              className={'rbac-result ' + (lastResult.blocked ? 'rbac-result--blocked' : 'rbac-result--allowed')}
              role="status"
            >
              <div className="rbac-result-head">
                <span className="rbac-result-title">
                  {lastResult.blocked ? <ShieldAlert size={18} aria-hidden="true" /> : <ShieldCheck size={18} aria-hidden="true" />}
                  {lastResult.title}
                </span>
                <div className="rbac-meta">
                  <span className="rbac-chip">HTTP {lastResult.status}</span>
                  {lastResult.pgcode && <span className="rbac-chip">SQLSTATE {lastResult.pgcode}</span>}
                  <span className="rbac-chip">Usuario BD: {lastResult.usuario_bd}</span>
                  <span className="rbac-chip">Base: {lastResult.base_datos}</span>
                </div>
              </div>
              <pre className="rbac-code">
                {lastResult.blocked
                  ? `ERROR [${lastResult.pgcode ?? '42501'}]: ${lastResult.message}`
                  : `OK [200]: ${lastResult.message}`}
              </pre>
            </div>
          )}
        </div>
      </section>

      <section className="panel" aria-labelledby="matrix-title">
        <div className="panel-heading">
          <div>
            <h2 id="matrix-title">Matriz de Permisos Efectivos en PostgreSQL</h2>
            <p>Privilegios reales consultados en tiempo real sobre el catálogo de cada base de datos</p>
          </div>
          <Database size={20} className="panel-icon" aria-hidden="true" />
        </div>
        <div className="db-tabs" role="group" aria-label="Seleccionar base de datos">
          {Object.entries(domainLabels).map(([key, label]) => (
            <button
              key={key}
              type="button"
              className="button button--small"
              aria-pressed={selectedDb === key}
              onClick={() => setSelectedDb(key)}
            >
              {label}
            </button>
          ))}
        </div>
        {activeMotor && (
          <div className="db-identity">
            <span>
              Servidor: <strong>{activeMotor.servidor}</strong> · Base: <strong>{activeMotor.base_datos}</strong>
            </span>
            <span>
              Usuario efectivo: <strong>{activeMotor.usuario_bd}</strong> · Roles:{' '}
              <strong>{activeMotor.roles_asignados.join(', ') || '—'}</strong>
            </span>
          </div>
        )}
        <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de permisos efectivos">
          <table className="matrix-table">
            <thead>
              <tr>
                <th scope="col">Objeto</th>
                <th scope="col">Tipo</th>
                <th scope="col">SELECT</th>
                <th scope="col">INSERT</th>
                <th scope="col">UPDATE</th>
                <th scope="col">DELETE</th>
              </tr>
            </thead>
            <tbody>
              {(activeMotor?.objetos ?? []).map((obj) => (
                <tr key={obj.objeto}>
                  <td><strong>{obj.objeto}</strong></td>
                  <td><span className="state-badge">{obj.tipo === 'VIEW' ? 'Vista' : 'Tabla'}</span></td>
                  <td><PermissionPill allowed={obj.puede_select} /></td>
                  <td><PermissionPill allowed={obj.puede_insert} /></td>
                  <td><PermissionPill allowed={obj.puede_update} /></td>
                  <td><PermissionPill allowed={obj.puede_delete} /></td>
                </tr>
              ))}
              {!(activeMotor?.objetos ?? []).length && (
                <tr>
                  <td colSpan={6} className="empty">
                    {loading ? 'Consultando privilegios en PostgreSQL…' : 'Sin información de privilegios disponible.'}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      <section className="panel" aria-labelledby="audit-log-title">
        <div className="panel-heading">
          <div>
            <h2 id="audit-log-title">Bitácora de Auditoría (vw_bitacora_auditoria)</h2>
            <p>Eventos registrados automáticamente en db_incidencias (solo lectura, sin UPDATE ni DELETE)</p>
          </div>
          <ClipboardList size={20} className="panel-icon" aria-hidden="true" />
        </div>
        <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de bitácora de auditoría">
          <table className="audit-table">
            <thead>
              <tr>
                <th scope="col">Audit</th>
                <th scope="col">Incidencia</th>
                <th scope="col">Código rastreo</th>
                <th scope="col">Tipo</th>
                <th scope="col">Estado</th>
                <th scope="col">Acción</th>
                <th scope="col">Detalle</th>
                <th scope="col">Usuario BD</th>
                <th scope="col">Fecha</th>
              </tr>
            </thead>
            <tbody>
              {data.bitacora_auditoria.map((item) => (
                <tr key={item.id_audit}>
                  <td>#{item.id_audit}</td>
                  <td>#{item.id_incidencia}</td>
                  <td><strong>{item.codigo_rastreo ?? '—'}</strong></td>
                  <td>{item.tipo_incidencia ?? '—'}</td>
                  <td><span className="state-badge">{item.estado_incidencia ?? '—'}</span></td>
                  <td><strong>{item.accion}</strong></td>
                  <td>{item.detalle ?? '—'}</td>
                  <td>{item.usuario_bd}</td>
                  <td>{item.fecha_evento ? date.format(new Date(item.fecha_evento)) : '—'}</td>
                </tr>
              ))}
              {!data.bitacora_auditoria.length && (
                <tr>
                  <td colSpan={9} className="empty">
                    {loading
                      ? 'Cargando bitácora de auditoría…'
                      : 'Aún no hay eventos en vw_bitacora_auditoria (se alimentará al registrar incidencias y su trigger en el módulo del Integrante 5).'}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      <div className="overview-grid">
        <section className="panel" aria-labelledby="trace-envios-title">
          <div className="panel-heading">
            <div>
              <h2 id="trace-envios-title">Trazabilidad Inmutable de Envíos (historial_estados)</h2>
              <p>Últimos movimientos auditados en db_envios</p>
            </div>
            <History size={20} className="panel-icon" aria-hidden="true" />
          </div>
          <div className="table-scroll" tabIndex={0} role="region" aria-label="Tabla de historial inmutable de envíos">
            <table className="history-table">
              <thead>
                <tr>
                  <th scope="col">Registro</th>
                  <th scope="col">Guía</th>
                  <th scope="col">Transición</th>
                  <th scope="col">Usuario BD</th>
                  <th scope="col">Fecha</th>
                </tr>
              </thead>
              <tbody>
                {data.historial_envios.slice(0, 10).map((row) => (
                  <tr key={row.id_historial}>
                    <td>#{row.id_historial}</td>
                    <td>Guía #{row.id_guia}</td>
                    <td>
                      {row.estado_anterior ? <StateBadge state={row.estado_anterior} /> : 'Inicio'}{' '}
                      → <StateBadge state={row.estado_nuevo} />
                    </td>
                    <td>{row.usuario_bd ?? '—'}</td>
                    <td>{row.fecha_cambio ? date.format(new Date(row.fecha_cambio)) : '—'}</td>
                  </tr>
                ))}
                {!data.historial_envios.length && (
                  <tr>
                    <td colSpan={5} className="empty">
                      {loading ? 'Cargando trazabilidad…' : 'Sin registros en historial_estados.'}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </section>

        <section className="panel" aria-labelledby="view-bodegas-title">
          <div className="panel-heading">
            <div>
              <h2 id="view-bodegas-title">Vista Consolidada (vw_resumen_bodegas_guias)</h2>
              <p>Consultada directamente desde la vista SQL de solo lectura</p>
            </div>
            <Warehouse size={19} className="panel-icon" aria-hidden="true" />
          </div>
          <div className="warehouse-list">
            {data.resumen_bodegas.map((bodega) => {
              const pct = Number(bodega.porcentaje_ocupacion ?? 0);
              return (
                <div className="warehouse-row" key={bodega.id_bodega}>
                  <div>
                    <span className="warehouse-name">{bodega.nombre}</span>
                    <small>
                      {bodega.ciudad} · {number.format(bodega.total_guias)} guías ({number.format(bodega.guias_en_ruta)} en ruta, {number.format(bodega.guias_entregadas)} entregadas)
                    </small>
                  </div>
                  <span className="warehouse-count">
                    {number.format(bodega.ocupacion_actual)} / {number.format(bodega.capacidad_maxima)} ({pct}%)
                  </span>
                  <progress
                    aria-label={'Ocupación de ' + bodega.nombre}
                    value={Math.min(pct, 100)}
                    max="100"
                    className={pct >= 100 ? 'progress-full' : pct >= 75 ? 'progress-warning' : ''}
                  />
                </div>
              );
            })}
            {!data.resumen_bodegas.length && (
              <p className="empty">{loading ? 'Cargando vista de bodegas…' : 'Sin datos en vw_resumen_bodegas_guias.'}</p>
            )}
          </div>
        </section>
      </div>
    </>
  );
}
