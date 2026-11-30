import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react'

const CLAVE = 'farmacia_maman_contabilidad_config_v1'

// Los importes de la base están expresados en bolivianos; la UI siempre muestra Bs.
export const MONEDAS = [
  { codigo: 'BOB', etiqueta: 'Boliviano (Bs.)' },
]

export const RANGOS = [
  { codigo: 'mes', etiqueta: 'Mes actual' },
  { codigo: 'trimestre', etiqueta: 'Trimestre fiscal' },
  { codigo: 'anio', etiqueta: 'Año fiscal' },
]

const FILAS_PERMITIDAS = [10, 25, 50, 100]
const MONEDAS_PERMITIDAS = new Set(MONEDAS.map((item) => item.codigo))
const RANGOS_PERMITIDOS = new Set(RANGOS.map((item) => item.codigo))

export const CONFIG_POR_DEFECTO = {
  nombreFarmacia: 'Farmacia Maman',
  moneda: 'BOB',
  anioFiscal: new Date().getFullYear(),
  mesInicioFiscal: 1,
  rangoReportes: 'mes',
  filasPorPagina: 25,
  mostrarCodigos: true,
  compacto: false,
  prefijoComprobante: 'AS-',
  piePagina: 'Farmacia Maman · Importes en bolivianos (Bs.)',
  diasGraciaCierre: 5,
  plantillasAjuste: [
    { etiqueta: 'Gasto operativo', glosa: 'Gasto operativo de la farmacia', debeCodigo: '5.2.1', haberCodigo: '1.1.1', montoSugerido: '100.00' },
    { etiqueta: 'Depreciación', glosa: 'Depreciación mensual de activos fijos', debeCodigo: '5.2.3', haberCodigo: '1.2.2', montoSugerido: '150.00' },
    { etiqueta: 'Diferencia de caja', glosa: 'Regularización de diferencia de arqueo', debeCodigo: '2.1.7', haberCodigo: '1.1.1', montoSugerido: '25.00' },
  ],
  bitacora: [],
}

function enteroValido(valor, min, max) {
  const numero = Number(valor)
  return Number.isInteger(numero) && numero >= min && numero <= max ? numero : null
}

function texto(valor, maximo, defecto = '') {
  if (typeof valor !== 'string') return defecto
  return valor.trim().slice(0, maximo)
}

/** Valida todo lo que se lee de localStorage o se pasa a actualizar(). */
export function sanitizarConfig(valores = {}) {
  const limite = CONFIG_POR_DEFECTO
  const nombre = typeof valores.nombreFarmacia === 'string' ? valores.nombreFarmacia.trim() : ''
  const anio = enteroValido(valores.anioFiscal, 2000, 2100)
  const mes = enteroValido(valores.mesInicioFiscal, 1, 12)
  const filas = enteroValido(valores.filasPorPagina, 10, 100)
  const diasGracia = enteroValido(valores.diasGraciaCierre, 0, 30)
  const plantillas = Array.isArray(valores.plantillasAjuste)
    ? valores.plantillasAjuste.slice(0, 10).map((plantilla) => ({
      etiqueta: texto(plantilla?.etiqueta, 24),
      glosa: texto(plantilla?.glosa, 80),
      debeCodigo: texto(plantilla?.debeCodigo, 20),
      haberCodigo: texto(plantilla?.haberCodigo, 20),
      montoSugerido: texto(plantilla?.montoSugerido, 12, '0.00'),
    })).filter((plantilla) => plantilla.etiqueta && plantilla.glosa && plantilla.debeCodigo && plantilla.haberCodigo)
    : []
  const bitacora = Array.isArray(valores.bitacora)
    ? valores.bitacora.slice(0, 30).map((entrada) => ({
      fecha: texto(entrada?.fecha, 30),
      usuario: texto(entrada?.usuario, 40),
      accion: texto(entrada?.accion, 60),
      detalle: texto(entrada?.detalle, 160),
    })).filter((entrada) => entrada.fecha && entrada.accion)
    : []

  return {
    nombreFarmacia: nombre.length >= 1 && nombre.length <= 60 ? nombre : limite.nombreFarmacia,
    moneda: MONEDAS_PERMITIDAS.has(valores.moneda) ? valores.moneda : limite.moneda,
    anioFiscal: anio ?? limite.anioFiscal,
    mesInicioFiscal: mes ?? limite.mesInicioFiscal,
    rangoReportes: RANGOS_PERMITIDOS.has(valores.rangoReportes) ? valores.rangoReportes : limite.rangoReportes,
    filasPorPagina: FILAS_PERMITIDAS.includes(filas) ? filas : limite.filasPorPagina,
    mostrarCodigos: typeof valores.mostrarCodigos === 'boolean' ? valores.mostrarCodigos : limite.mostrarCodigos,
    compacto: typeof valores.compacto === 'boolean' ? valores.compacto : limite.compacto,
    prefijoComprobante: texto(valores.prefijoComprobante, 10, limite.prefijoComprobante),
    piePagina: texto(valores.piePagina, 120, limite.piePagina),
    diasGraciaCierre: diasGracia ?? limite.diasGraciaCierre,
    plantillasAjuste: plantillas.length > 0 ? plantillas : limite.plantillasAjuste,
    bitacora,
  }
}

function leerConfig() {
  try {
    const guardado = JSON.parse(localStorage.getItem(CLAVE) || 'null')
    if (guardado && typeof guardado === 'object' && !Array.isArray(guardado)) {
      return sanitizarConfig({ ...CONFIG_POR_DEFECTO, ...guardado })
    }
  } catch {
    // Configuración corrupta: se aplican los valores por defecto.
  }
  return sanitizarConfig(CONFIG_POR_DEFECTO)
}

const ConfigContext = createContext(null)

export function ConfigContabilidadProvider({ children }) {
  const [config, setConfig] = useState(leerConfig)

  useEffect(() => {
    try {
      localStorage.setItem(CLAVE, JSON.stringify(config))
    } catch {
      // Almacenamiento no disponible: la configuración sigue activa en memoria.
    }
  }, [config])

  const actualizar = useCallback((cambios) => {
    setConfig((actual) => sanitizarConfig({ ...actual, ...cambios }))
  }, [])

  const restablecer = useCallback(() => setConfig(sanitizarConfig(CONFIG_POR_DEFECTO)), [])

  const registrarBitacora = useCallback(({ accion, detalle = '', usuario = '' }) => {
    const entrada = {
      fecha: new Date().toISOString(),
      usuario: texto(usuario, 40, 'desconocido'),
      accion: texto(accion, 60, 'Cambio de configuración'),
      detalle: texto(detalle, 160),
    }
    setConfig((actual) => sanitizarConfig({
      ...actual,
      bitacora: [entrada, ...(actual.bitacora || [])].slice(0, 30),
    }))
  }, [])

  const valor = useMemo(
    () => ({ config, actualizar, restablecer, registrarBitacora }),
    [config, actualizar, restablecer, registrarBitacora],
  )

  return <ConfigContext.Provider value={valor}>{children}</ConfigContext.Provider>
}

export function useConfigContabilidad() {
  const contexto = useContext(ConfigContext)
  if (!contexto) throw new Error('useConfigContabilidad debe usarse dentro de ConfigContabilidadProvider')
  return contexto
}

function fecha(anio, mes, dia) {
  return `${anio}-${String(mes).padStart(2, '0')}-${String(dia).padStart(2, '0')}`
}

export function rangoSegunConfig(config) {
  const configSegura = sanitizarConfig(config)
  const ahora = new Date()
  const anio = configSegura.anioFiscal
  const mesInicio = configSegura.mesInicioFiscal

  if (configSegura.rangoReportes === 'anio') {
    return { desde: `${anio}-01-01`, hasta: `${anio}-12-31` }
  }

  if (configSegura.rangoReportes === 'trimestre') {
    const fin = Math.min(12, mesInicio + 2)
    return {
      desde: fecha(anio, mesInicio, 1),
      hasta: fecha(anio, fin, new Date(anio, fin, 0).getDate()),
    }
  }

  // "Mes actual" usa la fecha real de la estación de trabajo.
  const mes = ahora.getMonth() + 1
  const anioActual = ahora.getFullYear()
  return {
    desde: fecha(anioActual, mes, 1),
    hasta: fecha(anioActual, mes, new Date(anioActual, mes, 0).getDate()),
  }
}
