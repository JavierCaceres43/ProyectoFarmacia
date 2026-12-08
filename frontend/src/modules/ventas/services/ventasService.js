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

export const listarDetalleVenta = (id) => solicitar(`/ventas/${id}/detalle`)

export const registrarVenta = (datos) => solicitar('/ventas', cuerpo('POST', datos))

export const confirmarVenta = (id, datos = {}) =>
  solicitar(`/ventas/${id}/confirmar`, cuerpo('POST', datos))

export const cancelarVenta = (id) =>
  solicitar(`/ventas/${id}/cancelar`, cuerpo('POST', {}))

export const anularVenta = (id, datos) =>
  solicitar(`/ventas/${id}/anular`, cuerpo('POST', datos))

export const registrarDevolucion = (id, datos) =>
  solicitar(`/ventas/${id}/devoluciones`, cuerpo('POST', datos))

export const registrarCobro = (datos) => solicitar('/ventas/cobros', cuerpo('POST', datos))

export const listarPresentaciones = (idProducto) =>
  solicitar(`/ventas/presentaciones?id_producto=${idProducto}`)

export const listarSaldosFavor = (idCliente) =>
  solicitar(`/ventas/saldos-favor${idCliente ? `?id_cliente=${idCliente}` : ''}`)

export const revertirCobro = (id, motivo) =>
  solicitar(`/ventas/cobros/${id}/revertir`, cuerpo('POST', { motivo }))

export const listarCuentasPorCobrar = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.id_cliente) query.set('id_cliente', filtros.id_cliente)
  if (filtros.solo_pendientes !== undefined) {
    query.set('solo_pendientes', filtros.solo_pendientes ? 'true' : 'false')
  }
  const sufijo = query.toString()
  return solicitar(`/ventas/cuentas-por-cobrar${sufijo ? `?${sufijo}` : ''}`)
}

export const registrarCobroCuenta = (datos) =>
  solicitar('/ventas/cuentas-por-cobrar/cobros', cuerpo('POST', datos))

// Datos de otros módulos: solo se consumen, no se modifican.
export const obtenerSesionActual = () => solicitar('/caja/sesion-actual')
export const listarProductos = () => solicitar('/productos')
export const listarClientes = async () => {
  const data = await solicitar('/proveedores-clientes/clientes')
  // API devuelve {items,total,pagina,tamano} o array
  if (Array.isArray(data)) return data
  if (Array.isArray(data?.items)) return data.items
  return []
}
export const listarMediosPago = () => solicitar('/caja/medios-pago')
