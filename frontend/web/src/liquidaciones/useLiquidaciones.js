import { useCallback, useEffect, useRef, useState } from 'react';

const emptyData = {
  estadoCuenta: [],
  tarifas: [],
  ordenes: [],
  liquidaciones: [],
};

export function useLiquidaciones(request, role, notify) {
  const [data, setData] = useState(emptyData);
  const [status, setStatus] = useState('checking');
  const [loading, setLoading] = useState(true);
  const active = useRef(null);

  const api = useCallback((path, options) => request('/api/liquidacion' + path, options), [request]);

  const refresh = useCallback(async () => {
    active.current?.abort();
    const controller = new AbortController();
    active.current = controller;
    const options = { signal: controller.signal };
    setLoading(true);

    const [health, estadoCuenta, tarifas, ordenes, liquidaciones] = await Promise.allSettled([
      api('/health', options),
      api('/estado-cuenta', options),
      api('/tarifas', options),
      api('/ordenes', options),
      api('/liquidaciones', options),
    ]);
    if (options.signal.aborted) return;

    setStatus(health.value?.status === 'ok' ? 'online' : 'offline');
    setData({
      estadoCuenta: estadoCuenta.status === 'fulfilled' ? estadoCuenta.value : [],
      tarifas: tarifas.status === 'fulfilled' ? tarifas.value : [],
      ordenes: ordenes.status === 'fulfilled' ? ordenes.value : [],
      liquidaciones: liquidaciones.status === 'fulfilled' ? liquidaciones.value : [],
    });
    setLoading(false);

    const failure = [estadoCuenta, health, tarifas, ordenes, liquidaciones].find(
      (result) => result.status === 'rejected',
    );
    if (failure) {
      notify({
        kind: 'error',
        title: 'Consulta de Liquidación restringida o incompleta',
        message: failure.reason.message,
      });
    }
  }, [api, notify]);

  useEffect(() => {
    setData(emptyData);
    void refresh();
    return () => active.current?.abort();
  }, [refresh, role]);

  return { ...data, status, loading, api, refresh };
}
