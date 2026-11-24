import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const listarHistorial = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta', 'id_usuario', 'modulo']) {
    if (filtros[nombre] !== undefined && filtros[nombre] !== null && filtros[nombre] !== '') {
      query.set(nombre, filtros[nombre])
    }
  }
  const sufijo = query.toString()
  return solicitar(`/administracion/historial${sufijo ? `?${sufijo}` : ''}`)
}

export const listarFiltrosHistorial = () => solicitar('/administracion/historial/filtros')

export const listarParametros = () => solicitar('/administracion/parametros')

export const actualizarParametro = (clave, valor) => solicitar(
  `/administracion/parametros/${encodeURIComponent(clave)}`,
  cuerpo('PUT', { valor }),
)

export const obtenerConfiguracionRespaldo = () => solicitar(
  '/administracion/respaldos/configuracion',
)

export const generarRespaldo = () => solicitar(
  '/administracion/respaldos',
  { method: 'POST' },
)
