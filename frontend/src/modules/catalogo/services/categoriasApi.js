import { apiFetch } from '../../../services/api.js';

export const categoriasApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.todas) qs.set('todas', 'true');
    const query = qs.toString();
    return apiFetch(`/categorias${query ? '?' + query : ''}`);
  },
  crear: (nombre) => apiFetch('/categorias', {
    method: 'POST',
    body: JSON.stringify({ nombre }),
  }),
  modificar: (id, nombre) => apiFetch(`/categorias/${id}`, {
    method: 'PUT',
    body: JSON.stringify({ nombre }),
  }),
  deshabilitar: (id) => apiFetch(`/categorias/${id}/deshabilitar`, {
    method: 'POST',
  }),
  habilitar: (id) => apiFetch(`/categorias/${id}/habilitar`, {
    method: 'POST',
  }),
};
