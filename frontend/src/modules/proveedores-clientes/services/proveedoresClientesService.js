import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const listarProveedores = ({ texto, pagina, tamano, incluirDeshabilitados } = {}) => {
  const query = new URLSearchParams()
  if (texto) query.set('texto', texto)
  if (pagina != null) query.set('pagina', pagina)
  if (tamano != null) query.set('tamano', tamano)
  query.set('incluirDeshabilitados', incluirDeshabilitados ? '1' : '0')
  const sufijo = query.toString()
  return solicitar(`/proveedores-clientes/proveedores${sufijo ? `?${sufijo}` : ''}`)
}

export const crearProveedor = (datos) =>
  solicitar('/proveedores-clientes/proveedores', cuerpo('POST', datos))

export const actualizarProveedor = (id, datos) =>
  solicitar(`/proveedores-clientes/proveedores/${encodeURIComponent(id)}`, cuerpo('PUT', datos))

export const habilitarProveedor = (id) =>
  solicitar(`/proveedores-clientes/proveedores/${encodeURIComponent(id)}/habilitar`, { method: 'POST' })

export const deshabilitarProveedor = (id) =>
  solicitar(`/proveedores-clientes/proveedores/${encodeURIComponent(id)}/deshabilitar`, { method: 'POST' })

export const listarClientes = ({ texto, incluirDeshabilitados } = {}) => {
  const query = new URLSearchParams()
  if (texto) query.set('texto', texto)
  query.set('incluirDeshabilitados', incluirDeshabilitados ? '1' : '0')
  const sufijo = query.toString()
  return solicitar(`/proveedores-clientes/clientes${sufijo ? `?${sufijo}` : ''}`)
}

export const crearCliente = (datos) =>
  solicitar('/proveedores-clientes/clientes', cuerpo('POST', datos))

export const actualizarCliente = (id, datos) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}`, cuerpo('PUT', datos))

export const deshabilitarCliente = (id) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}/deshabilitar`, { method: 'POST' })

export const consultarSaldoProveedor = (id) =>
  solicitar(`/proveedores-clientes/proveedores/${encodeURIComponent(id)}/saldo`)

export const consultarSaldoCliente = (id) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}/saldo`)
