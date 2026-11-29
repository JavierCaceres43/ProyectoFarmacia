import { apiFetch } from '../../../services/api.js';

export const movimientosCajaApi = {
  listar: (idSesion) => apiFetch(`/caja/sesiones/${idSesion}/movimientos`),
  registrar: (payload) => apiFetch('/caja/movimientos', {
    method: 'POST',
    body: JSON.stringify(payload),
  }),
  actualizar: (id, payload) => apiFetch(`/caja/movimientos/${id}`, {
    method: 'PUT',
    body: JSON.stringify(payload),
  }),
  anular: (id, motivo) => apiFetch(`/caja/movimientos/${id}/anular`, {
    method: 'POST',
    body: JSON.stringify({ motivo }),
  }),
};
