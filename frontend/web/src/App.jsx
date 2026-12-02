import { useCallback, useRef, useState } from 'react';
import { Link, NavLink, Route, Routes, useLocation } from 'react-router';
import {
  Boxes, ChevronDown, ChevronRight, CircleAlert, CircleCheck, ClipboardList,
  LayoutDashboard, Menu, RefreshCw, ShieldCheck, TriangleAlert, Truck, Wallet, X,
} from 'lucide-react';
import { requestApi } from './api.js';
import { useEnvios } from './envios/useEnvios.js';
import Inicio from './pages/Inicio.jsx';
import Envios from './pages/Envios.jsx';
import Liquidaciones from './pages/Liquidaciones.jsx';
import Incidencias from './pages/Incidencias.jsx';
import Auditoria from './pages/Auditoria.jsx';

const modules = [
  { path: '/', title: 'Inicio', Icon: LayoutDashboard },
  { path: '/envios', title: 'Envíos y Bodegas', Icon: Truck },
  { path: '/liquidaciones', title: 'Tarifas y Liquidaciones', Icon: Wallet },
  { path: '/incidencias', title: 'Incidencias', Icon: TriangleAlert },
  { path: '/auditoria', title: 'Auditoría', Icon: ClipboardList },
];

const roles = [
  ['operador', 'Operador'],
  ['liquidador', 'Liquidador'],
  ['auditor', 'Auditor'],
];

const roleKey = 'cargopulse-db-role';

function savedRole() {
  const candidate = localStorage.getItem(roleKey);
  return roles.some(([value]) => value === candidate) ? candidate : 'operador';
}

function Alert({ alert, dismiss }) {
  if (!alert) return null;
  const isError = alert.kind === 'error';
  const Icon = isError ? CircleAlert : CircleCheck;
  return (
    <aside className={'alert alert--' + alert.kind} role={isError ? 'alert' : 'status'}>
      <Icon size={21} aria-hidden="true" />
      <div>
        <strong>{alert.title}</strong>
        <p>{alert.message}</p>
      </div>
      <button type="button" className="icon-button" onClick={dismiss} aria-label="Cerrar alerta">
        <X size={18} aria-hidden="true" />
      </button>
    </aside>
  );
}

export function ServiceStatus({ status, name }) {
  const text = { checking: 'verificando', online: 'en línea', offline: 'sin conexión' };
  return <span className={'service-status service-status--' + status}>{name} {text[status]}</span>;
}

export default function App() {
  const [credentials, setCredentials] = useState(null);
  const [role, setRole] = useState(savedRole);
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  async function login(e) {
    e.preventDefault(); setBusy(true); setError('');
    try {
      await requestApi('/api/envios/auth/session', {role,password});
      localStorage.setItem(roleKey,role); setCredentials({role,password}); setPassword('');
    } catch(e) {setError(e.message);} finally {setBusy(false);}
  }
  if (credentials) return <Workspace key={credentials.role} credentials={credentials} onSwitch={value=>{setRole(value);setCredentials(null);setError('');}} />;
  return <main className="login-shell"><section className="panel login-panel"><div className="brand"><span className="brand-icon"><Boxes size={28}/></span><div><h1>CargoPulse DB</h1><p>Acceso por perfil · demostración local</p></div></div><form className="login-form" onSubmit={login}><label className="field"><span>Perfil</span><select value={role} onChange={e=>setRole(e.target.value)}>{roles.map(([value,label])=><option key={value} value={value}>{label}</option>)}</select></label><label className="field"><span>Contraseña del perfil</span><input type="password" value={password} onChange={e=>setPassword(e.target.value)} required autoComplete="current-password" /></label>{error&&<p role="alert">{error}</p>}<button className="button button--primary" disabled={busy||!password}>{busy?'Validando…':'Ingresar'}</button></form><p className="cell-secondary">Credenciales de demostración: consulta el README o el archivo .env.</p></section></main>;
}

function Workspace({credentials,onSwitch}) {
  const role=credentials.role;
  const [alert, setAlert] = useState(null);
  const [menuOpen, setMenuOpen] = useState(false);
  const request = useCallback(
    (path, options) => requestApi(path, { ...options, ...credentials }),
    [credentials],
  );
  const { pathname } = useLocation();
  const current = modules.find(({ path }) => path === (pathname.replace(/\/$/, '') || '/'));
  const envios = useEnvios(request, role, setAlert);

  function changeRole(event) {
    const value = event.target.value;
    onSwitch(value);
  }

  return (
    <div className="app-shell">
      <a className="skip-link" href="#contenido">Ir al contenido</a>
      {menuOpen && (
        <button className="menu-backdrop" onClick={() => setMenuOpen(false)} aria-label="Cerrar navegación" />
      )}
      <aside id="navigation" className={'sidebar' + (menuOpen ? ' sidebar--open' : '')}>
        <Link className="brand" to="/" onClick={() => setMenuOpen(false)}>
          <span className="brand-icon"><Boxes size={24} strokeWidth={1.8} aria-hidden="true" /></span>
          <div>
            <span className="brand-title">CargoPulse<span> DB</span></span>
            <small>Gestión logística</small>
          </div>
        </Link>
        <nav className="module-nav" aria-label="Módulos">
          {modules.map(({ path, title, Icon }) => (
            <NavLink key={path} to={path} end onClick={() => setMenuOpen(false)}>
              <Icon size={19} strokeWidth={1.8} aria-hidden="true" />
              <span>{title}</span>
            </NavLink>
          ))}
        </nav>
      </aside>
      <div className="workspace">
        <header className="topbar">
          <div className="breadcrumb">
            <button
              type="button"
              className="icon-button menu-button"
              onClick={() => setMenuOpen((open) => !open)}
              aria-expanded={menuOpen}
              aria-controls="navigation"
              aria-label={menuOpen ? 'Cerrar menú' : 'Abrir menú'}
            >
              {menuOpen ? <X size={22} aria-hidden="true" /> : <Menu size={22} aria-hidden="true" />}
            </button>
            <span className="breadcrumb-brand">CargoPulse DB</span>
            <ChevronRight className="breadcrumb-divider" size={15} aria-hidden="true" />
            <span className="breadcrumb-page">{current?.title ?? 'Página no encontrada'}</span>
          </div>
          <div className="topbar-actions">
            <ServiceStatus status={envios.status.gateway} name="Gateway" />
            <button
              type="button"
              className="icon-button refresh-button"
              disabled={envios.loading}
              onClick={() => void envios.refresh()}
              title="Sincronizar datos"
              aria-label="Sincronizar datos"
            >
              <RefreshCw size={17} className={envios.loading ? 'spinning' : ''} aria-hidden="true" />
            </button>
            <label className="role-field" title="Perfil RBAC activo enviado en cabecera X-DB-Role a los microservicios.">
              <ShieldCheck size={17} aria-hidden="true" />
              <span>Perfil</span>
              <select aria-label="Perfil solicitado" value={role} onChange={changeRole}>
                {roles.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
              </select>
              <ChevronDown className="role-chevron" size={14} aria-hidden="true" />
            </label>
            <button className="button button--small" onClick={()=>onSwitch(role)}>Salir</button>
          </div>
        </header>
        <main id="contenido" tabIndex={-1} className="page">
          <Routes>
            <Route path="/" element={<Inicio envios={envios} />} />
            <Route path="/envios" element={<Envios key={role} envios={envios} notify={setAlert} role={role} request={request} />} />
            <Route path="/liquidaciones" element={<Liquidaciones key={role} role={role} request={request} notify={setAlert} />} />
            <Route path="/incidencias" element={<Incidencias key={role} role={role} request={request} notify={setAlert} />} />
            <Route path="/auditoria" element={<Auditoria key={role} role={role} request={request} notify={setAlert} />} />
            <Route path="*" element={<><h1>Página no encontrada</h1><Link to="/">Volver a Inicio</Link></>} />
          </Routes>
        </main>
      </div>
      <Alert alert={alert} dismiss={() => setAlert(null)} />
    </div>
  );
}
