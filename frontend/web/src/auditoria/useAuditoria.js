import { useCallback, useEffect, useRef, useState } from 'react';

const emptyData = {
  perfil_solicitado: 'auditor',
  usuario_bd_incidencias: '—',
  usuario_bd_envios: '—',
  usuario_bd_liquidacion: '—',
  bitacora_auditoria: [],
  historial_envios: [],
  resumen_bodegas: [],
  estado_cuenta_transportistas: [],
};

export function useAuditoria(request, role, notify) {
  const [data, setData] = useState(emptyData);
  const [diagnostico, setDiagnostico] = useState({ perfil_solicitado: role, motores: [] });
  const [status, setStatus] = useState('checking');
  const [loading, setLoading] = useState(true);
  const active = useRef(null);

  const api = useCallback((path, options) => request('/api/auditoria' + path, options), [request]);

  const refresh = useCallback(async () => {
    active.current?.abort();
    const controller = new AbortController();
    active.current = controller;
    const options = { signal: controller.signal };
    setLoading(true);

    const [health, auditoria, diag] = await Promise.allSettled([
      api('/health', options),
      api('/auditoria', options),
      api('/auditoria/diagnostico', options),
    ]);
    if (options.signal.aborted) return;

    setStatus(health.value?.status === 'ok' ? 'online' : 'offline');
    if (auditoria.status === 'fulfilled') setData(auditoria.value);
    if (diag.status === 'fulfilled') setDiagnostico(diag.value);
    setLoading(false);

    const failure = [auditoria, diag, health].find((result) => result.status === 'rejected');
    if (failure) {
      notify({ kind: 'error', title: 'Error al consultar Auditoría', message: failure.reason.message });
    }
  }, [api, notify]);

  const runPermissionTest = useCallback(
    (payload) => api('/auditoria/test-permisos', { method: 'POST', body: payload }),
    [api],
  );

  useEffect(() => {
    setData(emptyData);
    setDiagnostico({ perfil_solicitado: role, motores: [] });
    void refresh();
    return () => active.current?.abort();
  }, [refresh, role]);

  return { data, diagnostico, status, loading, refresh, runPermissionTest };
}
