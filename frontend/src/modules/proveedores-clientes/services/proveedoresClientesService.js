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

export const listarClientes = ({ texto, pagina, tamano, incluirDeshabilitados } = {}) => {
  const query = new URLSearchParams()
  if (texto) query.set('texto', texto)
  if (pagina != null) query.set('pagina', pagina)
  if (tamano != null) query.set('tamano', tamano)
  query.set('incluirDeshabilitados', incluirDeshabilitados ? '1' : '0')
  const sufijo = query.toString()
  return solicitar(`/proveedores-clientes/clientes${sufijo ? `?${sufijo}` : ''}`)
}

// Recorre todas las paginas (100 por pagina) para pantallas que necesitan
// la lista completa, como los saldos.
const TAMANO_TODOS = 100
const MAX_PAGINAS = 1000

async function listarTodos(listar, { incluirDeshabilitados } = {}) {
  const items = []
  let total = 0
  for (let pagina = 1; pagina <= MAX_PAGINAS; pagina += 1) {
    const respuesta = await listar({ pagina, tamano: TAMANO_TODOS, incluirDeshabilitados })
    const filas = Array.isArray(respuesta?.items) ? respuesta.items : []
    total = Number(respuesta?.total) || 0
    items.push(...filas)
    if (filas.length === 0 || items.length >= total) break
  }
  return items
}

export const listarTodosProveedores = (opciones) => listarTodos(listarProveedores, opciones)

export const listarTodosClientes = (opciones) => listarTodos(listarClientes, opciones)

export const crearCliente = (datos) =>
  solicitar('/proveedores-clientes/clientes', cuerpo('POST', datos))

export const actualizarCliente = (id, datos) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}`, cuerpo('PUT', datos))

export const deshabilitarCliente = (id) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}/deshabilitar`, { method: 'POST' })

export const habilitarCliente = (id) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}/habilitar`, { method: 'POST' })

export const listarPreciosProveedor = ({ texto, idProducto, pagina, tamano, incluirDeshabilitados } = {}) => {
  const query = new URLSearchParams()
  if (texto) query.set('texto', texto)
  if (idProducto != null) query.set('id_producto', idProducto)
  if (pagina != null) query.set('pagina', pagina)
  if (tamano != null) query.set('tamano', tamano)
  query.set('incluirDeshabilitados', incluirDeshabilitados ? '1' : '0')
  const sufijo = query.toString()
  return solicitar(`/proveedores-clientes/precios-proveedor${sufijo ? `?${sufijo}` : ''}`)
}

export const registrarPrecioProveedor = (datos) =>
  solicitar('/proveedores-clientes/precios-proveedor', cuerpo('POST', datos))

export const buscarProductosPrecio = ({ texto, pagina, tamano } = {}) => {
  const query = new URLSearchParams()
  if (texto) query.set('texto', texto)
  if (pagina != null) query.set('pagina', pagina)
  if (tamano != null) query.set('tamano', tamano)
  const sufijo = query.toString()
  return solicitar(`/proveedores-clientes/productos${sufijo ? `?${sufijo}` : ''}`)
}

export const consultarSaldoProveedor = (id) =>
  solicitar(`/proveedores-clientes/proveedores/${encodeURIComponent(id)}/saldo`)

export const consultarSaldoCliente = (id) =>
  solicitar(`/proveedores-clientes/clientes/${encodeURIComponent(id)}/saldo`)
