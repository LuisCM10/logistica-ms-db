import { useCallback, useEffect, useRef, useState } from 'react';

export function useEnvios(request, role, notify) {
  const [data, setData] = useState({ bodegas: [], guias: [] });
  const [status, setStatus] = useState({ gateway: 'checking', envios: 'checking' });
  const [loading, setLoading] = useState(true);
  const active = useRef(null);

  const api = useCallback((path, options) => request('/api/envios' + path, options), [request]);

  const refresh = useCallback(async () => {
    active.current?.abort();
    const controller = new AbortController();
    active.current = controller;
    const options = { signal: controller.signal };
    setLoading(true);

    const [gateway, health, bodegas, guias] = await Promise.allSettled([
      request('/health', options),
      api('/health', options),
      api('/bodegas', options),
      api('/guias', options),
    ]);
    if (options.signal.aborted) return;

    setStatus({
      gateway: gateway.value?.status === 'ok' ? 'online' : 'offline',
      envios: health.value?.status === 'ok' ? 'online' : 'offline',
    });
    setData({ bodegas: bodegas.value ?? [], guias: guias.value ?? [] });
    setLoading(false);

    const failure = [bodegas, guias, health, gateway].find((result) => result.status === 'rejected');
    if (failure) notify({ kind: 'error', title: 'Actualización incompleta', message: failure.reason.message });
  }, [api, notify, request]);

  useEffect(() => {
    setData({ bodegas: [], guias: [] });
    void refresh();
    return () => active.current?.abort();
  }, [refresh, role]);

  return { ...data, status, loading, api, refresh };
}
