import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const listarCuentas = (soloActivas = true) => solicitar(`/contabilidad/cuentas?solo_activas=${soloActivas}`)

export const registrarCuenta = (datos) => solicitar('/contabilidad/cuentas', cuerpo('POST', datos))

export const bloquearCuenta = (id) => solicitar(`/contabilidad/cuentas/${id}/bloquear`, { method: 'POST' })

export const listarModelos = (tipoOperacion) => {
  const sufijo = tipoOperacion ? `?tipo_operacion=${encodeURIComponent(tipoOperacion)}` : ''
  return solicitar(`/contabilidad/modelos${sufijo}`)
}

export const configurarModelo = (datos) => solicitar('/contabilidad/modelos', cuerpo('POST', datos))

export const activarModelo = (id) => solicitar(`/contabilidad/modelos/${id}/activar`, { method: 'POST' })

export const listarPeriodos = (anio) => {
  const sufijo = anio ? `?anio=${anio}` : ''
  return solicitar(`/contabilidad/periodos${sufijo}`)
}

export const cerrarPeriodo = (anio, mes) => solicitar('/contabilidad/periodos/cerrar', cuerpo('POST', { anio, mes }))

export const reabrirPeriodo = (anio, mes, motivo) => solicitar('/contabilidad/periodos/reabrir', cuerpo('POST', { anio, mes, motivo }))

export const listarAsientos = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['id_asiento', 'desde', 'hasta', 'tipo_origen', 'id_cuenta']) {
    if (filtros[nombre] !== undefined && filtros[nombre] !== null && filtros[nombre] !== '') {
      query.set(nombre, filtros[nombre])
    }
  }
  const sufijo = query.toString()
  return solicitar(`/contabilidad/asientos${sufijo ? `?${sufijo}` : ''}`)
}

export const registrarAjuste = (datos) => solicitar('/contabilidad/asientos/ajuste', cuerpo('POST', datos))

export const revertirAsiento = (id, motivo) => solicitar(`/contabilidad/asientos/${id}/revertir`, cuerpo('POST', { motivo }))

export const listarActivos = (soloEnUso = true) => solicitar(`/contabilidad/activos?solo_en_uso=${soloEnUso}`)

export const libroDiario = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/contabilidad/libro-diario${sufijo ? `?${sufijo}` : ''}`)
}

export const libroMayor = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['id_cuenta', 'desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/contabilidad/libro-mayor${sufijo ? `?${sufijo}` : ''}`)
}

export const balanceComprobacion = (filtros = {}) => {
  const query = new URLSearchParams()
  for (const nombre of ['desde', 'hasta']) {
    if (filtros[nombre]) query.set(nombre, filtros[nombre])
  }
  const sufijo = query.toString()
  return solicitar(`/contabilidad/balance${sufijo ? `?${sufijo}` : ''}`)
}