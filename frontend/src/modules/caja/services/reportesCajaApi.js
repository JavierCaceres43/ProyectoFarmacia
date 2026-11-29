import { apiFetch } from '../../../services/api.js';
const qs = (obj) => {
  const p = new URLSearchParams();
  Object.entries(obj||{}).forEach(([k,v])=>{ if(v!==undefined && v!==null && v!=='') p.set(k,v); });
  const s = p.toString(); return s ? `?${s}` : '';
};
export const reportesCajaApi = {
  diario: (params) => apiFetch(`/caja/reportes/diario${qs(params)}`),
  diferencias: (params) => apiFetch(`/caja/reportes/diferencias${qs(params)}`),
  resumenMedios: (params) => apiFetch(`/caja/reportes/resumen-medios${qs(params)}`),
};
