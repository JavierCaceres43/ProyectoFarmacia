import { apiFetch } from '../../../services/api.js';

export const cajasApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.todas) qs.set('todas', 'true');
    const query = qs.toString();
    return apiFetch(`/cajas${query ? '?' + query : ''}`);
  },
  crear: (nombre) => apiFetch('/cajas', {
    method: 'POST',
    body: JSON.stringify({ nombre }),
  }),
  renombrar: (id, nombre) => apiFetch(`/cajas/${id}`, {
    method: 'PUT',
    body: JSON.stringify({ nombre }),
  }),
  deshabilitar: (id) => apiFetch(`/cajas/${id}/deshabilitar`, { method: 'POST' }),
  habilitar: (id) => apiFetch(`/cajas/${id}/habilitar`, { method: 'POST' }),
  eliminar: (id) => apiFetch(`/cajas/${id}`, { method: 'DELETE' }),
};
