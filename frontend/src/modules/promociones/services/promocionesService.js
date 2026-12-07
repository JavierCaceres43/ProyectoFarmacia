import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const simularPromocion = (id) => solicitar(`/promociones/${id}/simulacion`)

export const listarPromociones = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.id_campana) query.set('id_campana', filtros.id_campana)
  if (filtros.solo_vigentes) query.set('solo_vigentes', filtros.solo_vigentes)
  const sufijo = query.toString()
  return solicitar(`/promociones${sufijo ? `?${sufijo}` : ''}`)
}

export const listarPromocionesVigentes = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.id_campana) query.set('id_campana', filtros.id_campana)
  const sufijo = query.toString()
  return solicitar(`/promociones/vigentes${sufijo ? `?${sufijo}` : ''}`)
}

export const listarCampanas = (filtros = {}) => {
  const query = new URLSearchParams()
  if (filtros.estado) query.set('estado', filtros.estado)
  const sufijo = query.toString()
  return solicitar(`/promociones/campanas${sufijo ? `?${sufijo}` : ''}`)
}

export const registrarCampana = (datos) => solicitar(
  '/promociones/campanas',
  cuerpo('POST', datos),
)

export const modificarCampana = (id, datos) => solicitar(
  `/promociones/campanas/${id}`,
  cuerpo('PUT', datos),
)

export const activarCampana = (id) => solicitar(
  `/promociones/campanas/${id}/activar`,
  { method: 'POST' },
)

export const finalizarCampana = (id, datos) => solicitar(
  `/promociones/campanas/${id}/finalizar`,
  cuerpo('POST', datos),
)

export const registrarPromocion = (datos) => solicitar(
  '/promociones',
  cuerpo('POST', datos),
)

export const modificarPromocion = (id, nombre) => solicitar(
  `/promociones/${id}`,
  cuerpo('PUT', { nombre }),
)

export const configurarDescuento = (id, datos) => solicitar(
  `/promociones/${id}/descuento`,
  cuerpo('PUT', datos),
)

export const asignarProductos = (id, productos) => solicitar(
  `/promociones/${id}/productos`,
  cuerpo('POST', { productos }),
)

export const asignarAlcance = (id, alcances) => solicitar(
  `/promociones/${id}/alcances`,
  cuerpo('POST', { alcances }),
)

export const desactivarPromocion = (id, motivo) => solicitar(
  `/promociones/${id}/desactivar`,
  cuerpo('POST', { motivo }),
)

export const listarHistorial = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre] !== undefined && filtros[nombre] !== null && filtros[nombre] !== '') {
      query.set(nombre, filtros[nombre])
    }
  }
  const sufijo = query.toString()
  return solicitar(`/promociones/historial${sufijo ? `?${sufijo}` : ''}`)
}

export const reporteDescuentos = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta', 'id_promocion']) {
    if (filtros[nombre] !== undefined && filtros[nombre] !== null && filtros[nombre] !== '') {
      query.set(nombre, filtros[nombre])
    }
  }
  const sufijo = query.toString()
  return solicitar(`/promociones/reporte-descuentos${sufijo ? `?${sufijo}` : ''}`)
}