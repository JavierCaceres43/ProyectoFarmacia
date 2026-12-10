import { apiFetch } from '../../../services/api.js';
const qs = (obj) => {
  const p = new URLSearchParams();
  Object.entries(obj||{}).forEach(([k,v])=>{ if(v!==undefined && v!==null && v!=='') p.set(k,v); });
  const s = p.toString(); return s ? `?${s}` : '';
};

function generarClaveIdempotencia() {
  const uuid = globalThis.crypto?.randomUUID?.();
  if (uuid) return uuid;
  return `${Date.now()}-${Math.random().toString(36).slice(2)}`;
}

function headersConIdempotencia(clave) {
  return { 'Content-Type': 'application/json', 'Idempotency-Key': clave };
}

export const movimientosBancariosApi = {
  listar: (params) => apiFetch(`/caja/movimientos-bancarios${qs(params)}`),
  registrar: (body) => apiFetch('/caja/movimientos-bancarios', { method:'POST', body: JSON.stringify(body) }),
  depositarDesdeCaja: (body) => {
    const claveIdempotencia = generarClaveIdempotencia();
    const headers = headersConIdempotencia(claveIdempotencia);
    return apiFetch('/caja/movimientos-bancarios/deposito-desde-caja', { method:'POST', headers, body: JSON.stringify(body) });
  },
  transferir: (body) => {
    const claveIdempotencia = generarClaveIdempotencia();
    const headers = headersConIdempotencia(claveIdempotencia);
    return apiFetch('/caja/movimientos-bancarios/transferencia', { method:'POST', headers, body: JSON.stringify(body) });
  },
  anular: (id, motivo) => apiFetch(`/caja/movimientos-bancarios/${id}/anular`, { method:'POST', body: JSON.stringify({ motivo }) }),
  conciliar: (id, conciliar) => apiFetch(`/caja/movimientos-bancarios/${id}/conciliar`, { method:'POST', body: JSON.stringify({ conciliar }) }),
  saldo: (idCuenta) => apiFetch(`/caja/movimientos-bancarios/saldo/${idCuenta}`),
};
