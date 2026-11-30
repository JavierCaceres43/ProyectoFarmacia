import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const listarVentas = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta', 'id_usuario', 'id_cliente', 'estado']) {
    if (filtros[nombre] !== undefined && filtros[nombre] !== null && filtros[nombre] !== '') {
      query.set(nombre, filtros[nombre])
    }
  }
  const sufijo = query.toString()
  return solicitar(`/ventas${sufijo ? `?${sufijo}` : ''}`)
}

export const obtenerComprobante = (id) => solicitar(`/ventas/${id}/comprobante`)

export const registrarVenta = (datos) => solicitar('/ventas', cuerpo('POST', datos))

export const anularVenta = (id, datos) => solicitar(`/ventas/${id}/anular`, cuerpo('POST', datos))

export const registrarDevolucion = (id, datos) => solicitar(`/ventas/${id}/devoluciones`, cuerpo('POST', datos))

export const registrarCobro = (datos) => solicitar('/ventas/cobros', cuerpo('POST', datos))

export const revertirCobro = (id, motivo) => solicitar(`/ventas/cobros/${id}/revertir`, cuerpo('POST', { motivo }))

export const listarCuentasPorCobrar = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.id_cliente) query.set('id_cliente', filtros.id_cliente)
  if (filtros.solo_pendientes !== undefined) query.set('solo_pendientes', filtros.solo_pendientes)
  const sufijo = query.toString()
  return solicitar(`/ventas/cuentas-por-cobrar${sufijo ? `?${sufijo}` : ''}`)
}

export const registrarCobroCuenta = (datos) => solicitar('/ventas/cuentas-por-cobrar/cobros', cuerpo('POST', datos))