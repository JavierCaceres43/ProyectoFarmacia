import { apiFetch } from '../../../services/api.js'

async function pedir(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, datos) {
  return { method, body: JSON.stringify(datos) }
}

function query(parametros = {}) {
  const qs = new URLSearchParams()
  Object.entries(parametros).forEach(([clave, valor]) => {
    if (valor !== undefined && valor !== null && valor !== '') qs.set(clave, valor)
  })
  const texto = qs.toString()
  return texto ? `?${texto}` : ''
}

const id = (valor) => encodeURIComponent(valor)

export const contabilidadApi = {
  listarCuentas: (filtros = {}) => pedir(`/contabilidad/cuentas-contables${query(filtros)}`),
  registrarCuenta: (datos) => pedir('/contabilidad/cuentas-contables', cuerpo('POST', datos)),
  bloquearCuenta: (idCuenta) => pedir(`/contabilidad/cuentas-contables/${id(idCuenta)}/bloquear`, cuerpo('POST', {})),

  listarModelos: (filtros = {}) => pedir(`/contabilidad/modelos${query(filtros)}`),
  configurarModelo: (datos) => pedir('/contabilidad/modelos', cuerpo('POST', datos)),
  activarModelo: (idModelo) => pedir(`/contabilidad/modelos/${id(idModelo)}/activar`, cuerpo('POST', {})),

  listarPeriodos: (filtros = {}) => pedir(`/contabilidad/periodos${query(filtros)}`),
  cerrarPeriodo: (anio, mes) => pedir(`/contabilidad/periodos/${id(anio)}/${id(mes)}/cerrar`, cuerpo('POST', {})),
  reabrirPeriodo: (anio, mes, motivo) => pedir(`/contabilidad/periodos/${id(anio)}/${id(mes)}/reabrir`, cuerpo('POST', { motivo })),

  listarAsientos: (filtros = {}) => pedir(`/contabilidad/asientos${query(filtros)}`),
  generarAsiento: (datos) => pedir('/contabilidad/asientos/generar', cuerpo('POST', datos)),
  generarPendientes: () => pedir('/contabilidad/asientos/generar-pendientes', cuerpo('POST', {})),
  revertirAsiento: (idAsiento, motivo) => pedir(`/contabilidad/asientos/${id(idAsiento)}/revertir`, cuerpo('POST', { motivo })),
  registrarAjuste: (datos) => pedir('/contabilidad/asientos/ajuste', cuerpo('POST', datos)),

  listarActivos: (filtros = {}) => pedir(`/contabilidad/activos${query(filtros)}`),
  registrarActivo: (datos) => pedir('/contabilidad/activos', cuerpo('POST', datos)),
  calcularDepreciacion: (datos) => pedir('/contabilidad/activos/depreciacion', cuerpo('POST', datos)),
  darBajaActivo: (idActivo, motivo) => pedir(`/contabilidad/activos/${id(idActivo)}/baja`, cuerpo('POST', { motivo })),

  libroDiario: (filtros = {}) => pedir(`/contabilidad/reportes/libro-diario${query(filtros)}`),
  libroMayor: (filtros = {}) => pedir(`/contabilidad/reportes/mayor${query(filtros)}`),
  balance: (filtros = {}) => pedir(`/contabilidad/reportes/balance${query(filtros)}`),
}
