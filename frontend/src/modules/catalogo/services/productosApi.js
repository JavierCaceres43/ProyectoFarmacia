import { apiFetch } from '../../../services/api.js';

export const productosApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.texto) qs.set('texto', params.texto);
    if (params.idCategoria) qs.set('id_categoria', params.idCategoria);
    if (params.soloHabilitados !== undefined) qs.set('solo_habilitados', params.soloHabilitados);
    const query = qs.toString();
    return apiFetch(`/productos${query ? '?' + query : ''}`);
  },
  obtener: (id) => apiFetch(`/productos/${id}`),
  crear: (data) => apiFetch('/productos', {
    method: 'POST',
    body: JSON.stringify(data),
  }),
  modificar: (id, data) => apiFetch(`/productos/${id}`, {
    method: 'PUT',
    body: JSON.stringify(data),
  }),
  deshabilitar: (id, confirmarConStock = false) => apiFetch(`/productos/${id}/deshabilitar`, {
    method: 'POST',
    body: JSON.stringify({ confirmar_con_stock: confirmarConStock }),
  }),
  habilitar: (id) => apiFetch(`/productos/${id}/habilitar`, {
    method: 'POST',
  }),
  obtenerPorCodigo: (codigo) => apiFetch(`/productos/codigo/${codigo}`),
};
