import { apiFetch } from '../../../services/api.js';

function query(params, nombres) {
  const qs = new URLSearchParams();
  for (const nombre of nombres) {
    const valor = params[nombre];
    if (valor !== undefined && valor !== null && valor !== '') qs.set(nombre, valor);
  }
  const texto = qs.toString();
  return texto ? `?${texto}` : '';
}

function cuerpo(method, datos) {
  return { method, body: JSON.stringify(datos) };
}

export const operacionesApi = {
  listarSesiones: (filtros = {}) => apiFetch(
    `/caja/sesiones${query(filtros, ['id_caja', 'id_usuario', 'desde', 'hasta'])}`,
  ),
  abrirSesion: (datos) => apiFetch('/caja/sesiones', cuerpo('POST', datos)),
  cerrarSesion: (id, datos) => apiFetch(`/caja/sesiones/${id}/cerrar`, cuerpo('POST', datos)),
  consultarMovimientos: (id) => apiFetch(`/caja/sesiones/${id}/movimientos`),
  registrarMovimiento: (id, datos) => apiFetch(`/caja/sesiones/${id}/movimientos`, cuerpo('POST', datos)),
  listarMediosPago: (soloHabilitados = false) => apiFetch(
    `/caja/medios-pago?solo_habilitados=${soloHabilitados}`,
  ),
  registrarMedioPago: (datos) => apiFetch('/caja/medios-pago', cuerpo('POST', datos)),
  habilitarMedioPago: (id, habilitar) => apiFetch(
    `/caja/medios-pago/${id}/habilitar`,
    cuerpo('POST', { habilitar }),
  ),
  listarCuentasBancarias: () => apiFetch('/caja/cuentas-bancarias'),
  registrarCuentaBancaria: (datos) => apiFetch('/caja/cuentas-bancarias', cuerpo('POST', datos)),
  listarCuentasContables: (soloActivas = true) => apiFetch(
    `/contabilidad/cuentas?solo_activas=${soloActivas}`,
  ),
};
