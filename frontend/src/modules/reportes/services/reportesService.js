import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

export const reporteVentas = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/ventas${sufijo ? `?${sufijo}` : ''}`)
}

export const reporteCompras = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta', 'fecha_base', 'estado']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/compras${sufijo ? `?${sufijo}` : ''}`)
}

export const reporteInventario = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.dias_vencimiento) query.set('dias_vencimiento', filtros.dias_vencimiento)
  const sufijo = query.toString()
  return solicitar(`/reportes/inventario${sufijo ? `?${sufijo}` : ''}`)
}

export const antiguedadCobrar = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.fecha_corte) query.set('fecha_corte', filtros.fecha_corte)
  const sufijo = query.toString()
  return solicitar(`/reportes/antiguedad-cobrar${sufijo ? `?${sufijo}` : ''}`)
}

export const utilidadProducto = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/utilidad-producto${sufijo ? `?${sufijo}` : ''}`)
}

export const ventasCliente = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/ventas-cliente${sufijo ? `?${sufijo}` : ''}`)
}

export const gastosPeriodo = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/gastos-periodo${sufijo ? `?${sufijo}` : ''}`)
}

export const cierresCaja = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/cierres-caja${sufijo ? `?${sufijo}` : ''}`)
}

export const ventasCategoria = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/ventas-categoria${sufijo ? `?${sufijo}` : ''}`)
}

export const ventasVendedor = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/ventas-vendedor${sufijo ? `?${sufijo}` : ''}`)
}

export const comparativoVentas = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde1', 'hasta1', 'desde2', 'hasta2']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/comparativo-ventas${sufijo ? `?${sufijo}` : ''}`)
}

// Último movimiento por módulo y movimientos recientes (fechas opcionales)
export const ultimosMovimientos = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/reportes/ultimos-movimientos${sufijo ? `?${sufijo}` : ''}`)
}