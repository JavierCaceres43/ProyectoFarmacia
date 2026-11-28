import { apiFetch } from '../../../services/api.js';

export const sesionOperativaApi = {
  actual: () => apiFetch('/caja/sesion-actual'),
  abrir: (id_caja, saldo_inicial) => apiFetch('/caja/sesiones/abrir', { method: 'POST', body: JSON.stringify({ id_caja, saldo_inicial }) }),
  cerrar: (id, saldo_contado, explicacion) => apiFetch(`/caja/sesiones/${id}/cerrar`, { method: 'POST', body: JSON.stringify({ saldo_contado, explicacion }) }),
  cerrarForzado: (id, saldo_contado, motivo) => apiFetch(`/caja/sesiones/${id}/cerrar-forzado`, { method: 'POST', body: JSON.stringify({ saldo_contado, motivo }) }),
  saldoSugerido: (id_caja) => apiFetch(`/caja/sesiones/saldo-sugerido?id_caja=${encodeURIComponent(id_caja)}`),
  resumenMedios: (id) => apiFetch(`/caja/sesiones/${id}/resumen-medios`),
  alertasAbiertas: () => apiFetch('/caja/sesiones/alertas-abiertas'),
  cerradas: (top = 20) => apiFetch(`/caja/sesiones/cerradas?top=${encodeURIComponent(top)}`),
  comprobante: (id) => apiFetch(`/caja/sesiones/${id}/comprobante`),
};
