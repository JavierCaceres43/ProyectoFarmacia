import { apiFetch } from '../../../services/api.js';

export const cuentasBancariasApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.busqueda) qs.set('busqueda', params.busqueda);
    const q = qs.toString();
    return apiFetch(`/caja/cuentas-bancarias${q ? '?' + q : ''}`);
  },
  crear: (payload) => apiFetch('/caja/cuentas-bancarias', { method: 'POST', body: JSON.stringify(payload) }),
  modificar: (id, payload) => apiFetch(`/caja/cuentas-bancarias/${id}`, { method: 'PUT', body: JSON.stringify(payload) }),
  inactivar: (id) => apiFetch(`/caja/cuentas-bancarias/${id}/inactivar`, { method: 'POST' }),
  habilitar: (id) => apiFetch(`/caja/cuentas-bancarias/${id}/habilitar`, { method: 'POST' }),
  eliminar: (id) => apiFetch(`/caja/cuentas-bancarias/${id}`, { method: 'DELETE' }),
};
