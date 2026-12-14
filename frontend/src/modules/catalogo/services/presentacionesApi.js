import { apiFetch } from '../../../services/api.js';

export const presentacionesApi = {
  listar: (idProducto, soloHabilitadas = true) => {
    const qs = new URLSearchParams();
    qs.set('solo_habilitadas', soloHabilitadas ? 'true' : 'false');
    return apiFetch(`/productos/${idProducto}/presentaciones?${qs.toString()}`);
  },
  crear: (idProducto, data) => apiFetch(`/productos/${idProducto}/presentaciones`, {
    method: 'POST',
    body: JSON.stringify(data),
  }),
  modificar: (idPresentacion, data) => apiFetch(`/presentaciones/${idPresentacion}`, {
    method: 'PUT',
    body: JSON.stringify(data),
  }),
  deshabilitar: (idPresentacion) => apiFetch(`/presentaciones/${idPresentacion}/deshabilitar`, {
    method: 'POST',
  }),
  habilitar: (idPresentacion) => apiFetch(`/presentaciones/${idPresentacion}/habilitar`, {
    method: 'POST',
  }),
};
