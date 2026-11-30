import { apiFetch } from '../../../services/api.js';

export const codigosApi = {
  listar: (idProducto) => apiFetch(`/productos/${idProducto}/codigos`),
  asociar: (idProducto, data) => apiFetch(`/productos/${idProducto}/codigos`, {
    method: 'POST',
    body: JSON.stringify(data),
  }),
  reemplazar: (idCodigo, nuevoCodigo) => apiFetch(`/codigos/${idCodigo}`, {
    method: 'PUT',
    body: JSON.stringify({ nuevo_codigo: nuevoCodigo }),
  }),
  generarQR: (idProducto) => apiFetch(`/productos/${idProducto}/qr`, {
    method: 'POST',
  }),
};
