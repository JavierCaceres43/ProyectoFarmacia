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

export const listarExistencias = (filtros = {}) =>
  solicitar(`/inventario/existencias${query(filtros)}`)

export const listarProductos = (filtros = {}) =>
  solicitar(`/inventario/productos${query(filtros)}`)

export const listarCategorias = () => solicitar('/inventario/categorias')

export const listarLotes = (idProducto, incluirAgotados = false) =>
  solicitar(
    `/inventario/lotes/${encodeURIComponent(idProducto)}${incluirAgotados ? '?incluir_agotados=1' : ''}`,
  )

export const listarMovimientos = (filtros = {}) =>
  solicitar(`/inventario/movimientos${query(filtros)}`)

export const listarAlertas = (filtros = {}) =>
  solicitar(`/inventario/alertas-vencimiento${query(filtros)}`)

export const registrarAjuste = (datos) =>
  solicitar('/inventario/ajustes', cuerpo('POST', datos))

export const bloquearLote = (id, datos) =>
  solicitar(`/inventario/lotes/${encodeURIComponent(id)}/bloquear`, cuerpo('POST', datos))

export const desbloquearLote = (id, datos) =>
  solicitar(`/inventario/lotes/${encodeURIComponent(id)}/desbloquear`, cuerpo('POST', datos))

export const corregirVencimiento = (id, datos) =>
  solicitar(`/inventario/lotes/${encodeURIComponent(id)}/vencimiento`, cuerpo('POST', datos))
