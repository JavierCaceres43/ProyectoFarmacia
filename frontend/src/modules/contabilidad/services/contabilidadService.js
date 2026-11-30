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

function consulta(filtros, nombres) {
  const query = new URLSearchParams()
  for (const nombre of nombres) {
    const valor = filtros[nombre]
    if (valor !== undefined && valor !== null && valor !== '') query.set(nombre, valor)
  }
  const texto = query.toString()
  return texto ? `?${texto}` : ''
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

export const registrarCuenta = (datos) => solicitar(
  '/contabilidad/cuentas',
  cuerpo('POST', datos),
)

export const bloquearCuenta = (id) => solicitar(
  `/contabilidad/cuentas/${id}/bloquear`,
  cuerpo('POST', {}),
)

export const listarModelos = (tipoOperacion = '') => solicitar(
  `/contabilidad/modelos${consulta({ tipo_operacion: tipoOperacion }, ['tipo_operacion'])}`,
)

export const configurarModelo = (datos) => solicitar(
  '/contabilidad/modelos',
  cuerpo('POST', datos),
)

export const activarModelo = (id) => solicitar(
  `/contabilidad/modelos/${id}/activar`,
  cuerpo('POST', {}),
)

export const listarPeriodos = (anio = '') => solicitar(
  `/contabilidad/periodos${consulta({ anio }, ['anio'])}`,
)

export const cerrarPeriodo = (anio, mes) => solicitar(
  `/contabilidad/periodos/${anio}/${mes}/cerrar`,
  cuerpo('POST', {}),
)

export const reabrirPeriodo = (anio, mes, motivo) => solicitar(
  `/contabilidad/periodos/${anio}/${mes}/reabrir`,
  cuerpo('POST', { motivo }),
)

export const consultarAsientos = (filtros = {}) => solicitar(
  `/contabilidad/asientos${consulta(filtros, ['desde', 'hasta', 'tipo_origen', 'id_cuenta', 'id_asiento'])}`,
)

export const generarPendientes = () => solicitar(
  '/contabilidad/asientos/generar-pendientes',
  cuerpo('POST', {}),
)

export const revertirAsiento = (id, motivo) => solicitar(
  `/contabilidad/asientos/${id}/revertir`,
  cuerpo('POST', { motivo }),
)

export const registrarAjuste = (datos) => solicitar(
  '/contabilidad/asientos/ajuste',
  cuerpo('POST', datos),
)
