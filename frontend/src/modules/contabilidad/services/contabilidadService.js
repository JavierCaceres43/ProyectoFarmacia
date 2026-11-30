import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, datos) {
  return { method, body: JSON.stringify(datos) }
}

function rango(filtros) {
  const query = new URLSearchParams()
  query.set('desde', filtros.desde)
  query.set('hasta', filtros.hasta)
  return query.toString()
}

export const listarCuentas = (soloActivas = true) => solicitar(
  `/contabilidad/cuentas?solo_activas=${soloActivas}`,
)

export const libroDiario = (filtros) => solicitar(
  `/contabilidad/reportes/libro-diario?${rango(filtros)}`,
)

export const libroMayor = (filtros) => {
  const query = new URLSearchParams(rango(filtros))
  query.set('id_cuenta', filtros.id_cuenta)
  return solicitar(`/contabilidad/reportes/mayor?${query.toString()}`)
}

export const balanceComprobacion = (filtros) => solicitar(
  `/contabilidad/reportes/balance?${rango(filtros)}`,
)

export const listarActivos = (soloEnUso = true) => solicitar(
  `/contabilidad/activos?solo_en_uso=${soloEnUso}`,
)

export const registrarActivo = (datos) => solicitar(
  '/contabilidad/activos',
  cuerpo('POST', datos),
)

export const darDeBajaActivo = (id, motivo) => solicitar(
  `/contabilidad/activos/${id}/baja`,
  cuerpo('POST', { motivo }),
)

export const calcularDepreciacion = (anio, mes) => solicitar(
  '/contabilidad/activos/depreciacion',
  cuerpo('POST', { anio, mes }),
)
