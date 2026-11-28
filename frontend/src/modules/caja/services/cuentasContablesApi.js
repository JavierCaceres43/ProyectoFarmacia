import { apiFetch } from '../../../services/api.js';

export const cuentasContablesApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.todas) qs.set('todas', 'true');
    const q = qs.toString();
    return apiFetch(`/caja/cuentas-contables${q ? '?' + q : ''}`);
  },
};
