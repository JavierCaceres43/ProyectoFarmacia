import { apiFetch } from '../../../services/api.js';

export const mediosPagoApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.todos) qs.set('todos', 'true');
    if (params.busqueda) qs.set('busqueda', params.busqueda);
    const q = qs.toString();
    return apiFetch(`/caja/medios-pago${q ? '?' + q : ''}`);
  },
  crear: (payload) => apiFetch('/caja/medios-pago', { method: 'POST', body: JSON.stringify(payload) }),
  modificar: (id, payload) => apiFetch(`/caja/medios-pago/${id}`, { method: 'PUT', body: JSON.stringify(payload) }),
  habilitar: (id) => apiFetch(`/caja/medios-pago/${id}/habilitar`, { method: 'POST' }),
  deshabilitar: (id) => apiFetch(`/caja/medios-pago/${id}/deshabilitar`, { method: 'POST' }),
  eliminar: (id) => apiFetch(`/caja/medios-pago/${id}`, { method: 'DELETE' }),
};
