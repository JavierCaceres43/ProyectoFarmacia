import { apiFetch } from '../../../services/api.js';

export const preciosApi = {
  sugerir: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.margen !== undefined && params.margen !== null) qs.set('margen_porc', params.margen);
    if (params.soloProblemas !== undefined) qs.set('solo_problemas', params.soloProblemas);
    const query = qs.toString();
    return apiFetch(`/productos/sugerencia-precios${query ? '?' + query : ''}`);
  },
};
