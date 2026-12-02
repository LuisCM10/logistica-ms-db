function errorMessage(payload, status) {
  const detail = payload?.detail ?? payload?.message;
  if (typeof detail === 'string' && detail) return detail;
  if (Array.isArray(detail)) {
    return detail.map(({ loc, msg }) => {
      const field = loc?.slice(1).join('.');
      return [field, msg].filter(Boolean).join(': ');
    }).join('\n');
  }
  if (detail) return JSON.stringify(detail);
  return 'No se pudo completar la solicitud (HTTP ' + status + ').';
}

export async function requestApi(path, { role, password, method = 'GET', body, signal } = {}) {
  const headers = new Headers({ Accept: 'application/json', 'X-DB-Role': role });
  if (password) headers.set('X-Role-Password', password);
  if (body !== undefined) headers.set('Content-Type', 'application/json');

  let response;
  try {
    response = await fetch(path, { method, headers, body: JSON.stringify(body), signal });
  } catch (error) {
    if (error.name === 'AbortError') throw error;
    throw new Error('No se pudo conectar con CargoPulse DB.', { cause: error });
  }

  const payload = await response.json().catch(() => null);
  if (!response.ok) {
    const error = new Error(errorMessage(payload, response.status));
    error.status = response.status;
    error.payload = payload;
    throw error;
  }
  if (payload === null) throw new Error('La API devolvió una respuesta inesperada.');
  return payload;
}
