import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

function query(parametros) {
  const qs = new URLSearchParams()
  Object.entries(parametros).forEach(([clave, valor]) => {
    if (valor !== undefined && valor !== null && valor !== '') qs.set(clave, valor)
  })
  const texto = qs.toString()
  return texto ? `?${texto}` : ''
}

export const listarCompras = (filtros = {}) => solicitar(`/compras${query(filtros)}`)

export const obtenerCompra = (id) => solicitar(`/compras/${encodeURIComponent(id)}`)

export const registrarCompra = (datos) => solicitar('/compras', cuerpo('POST', datos))

export const cambiarDestino = (id, idDetalle, destino) =>
  solicitar(
    `/compras/${encodeURIComponent(id)}/detalle/${encodeURIComponent(idDetalle)}/destino`,
    cuerpo('POST', { destino }),
  )

export const registrarCosto = (id, datos) =>
  solicitar(`/compras/${encodeURIComponent(id)}/costos`, cuerpo('POST', datos))

export const distribuirCosto = (idCosto, criterio) =>
  solicitar(`/compras/costos/${encodeURIComponent(idCosto)}/distribuir`, cuerpo('POST', { criterio }))

export const pagarCosto = (idCosto, datos) =>
  solicitar(`/compras/costos/${encodeURIComponent(idCosto)}/pagos`, cuerpo('POST', datos))

export const registrarRecepcion = (id, datos) =>
  solicitar(`/compras/${encodeURIComponent(id)}/recepciones`, cuerpo('POST', datos))

export const confirmarRecepcion = (id) =>
  solicitar(`/compras/recepciones/${encodeURIComponent(id)}/confirmar`, { method: 'POST' })

export const registrarPago = (id, datos) =>
  solicitar(`/compras/${encodeURIComponent(id)}/pagos`, cuerpo('POST', datos))

export const registrarDevolucion = (id, datos) =>
  solicitar(`/compras/${encodeURIComponent(id)}/devoluciones`, cuerpo('POST', datos))

export const registrarGasto = (datos) => solicitar('/compras/gastos', cuerpo('POST', datos))

export const listarMediosPago = () => solicitar('/compras/medios-pago')

export const obtenerCajaAbierta = () => solicitar('/compras/caja-abierta')

export const obtenerProducto = (id) => solicitar(`/compras/productos/${encodeURIComponent(id)}`)

export const listarLotes = (idProducto, incluirAgotados = false) =>
  solicitar(
    `/compras/lotes/${encodeURIComponent(idProducto)}${incluirAgotados ? '?incluir_agotados=1' : ''}`,
  )
