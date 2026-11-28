import { apiFetch } from '../../../services/api.js';

export const cuentasBancariasApi = {
  listar: () => apiFetch('/caja/cuentas-bancarias'),
  crear: (payload) => apiFetch('/caja/cuentas-bancarias', { method: 'POST', body: JSON.stringify(payload) }),
  modificar: (id, payload) => apiFetch(`/caja/cuentas-bancarias/${id}`, { method: 'PUT', body: JSON.stringify(payload) }),
  inactivar: (id) => apiFetch(`/caja/cuentas-bancarias/${id}/inactivar`, { method: 'POST' }),
};
