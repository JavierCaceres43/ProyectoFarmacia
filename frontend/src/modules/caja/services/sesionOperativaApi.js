import { apiFetch } from '../../../services/api.js';

export const sesionOperativaApi = {
  actual: () => apiFetch('/caja/sesion-actual'),
  abrir: (id_caja, saldo_inicial) => apiFetch('/caja/sesiones/abrir', {
    method: 'POST',
    body: JSON.stringify({ id_caja, saldo_inicial }),
  }),
  cerrar: (id, saldo_contado, explicacion) => apiFetch(`/caja/sesiones/${id}/cerrar`, {
    method: 'POST',
    body: JSON.stringify({ saldo_contado, explicacion: explicacion || null }),
  }),
  cerrarForzado: (id, saldo_contado, motivo) => apiFetch(`/caja/sesiones/${id}/cerrar-forzado`, {
    method: 'POST',
    body: JSON.stringify({ saldo_contado, motivo }),
  }),
};
