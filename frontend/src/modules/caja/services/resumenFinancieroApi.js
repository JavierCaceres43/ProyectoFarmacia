import { apiFetch } from '../../../services/api.js';

export const resumenFinancieroApi = {
  obtener: () => apiFetch('/caja/resumen-financiero'),
};
