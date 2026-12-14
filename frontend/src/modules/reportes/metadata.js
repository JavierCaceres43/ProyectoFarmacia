// Metadata común de los reportes: quién generó el reporte, qué rango de
// fechas cubre y qué filtros se aplicaron. Se muestra en pantalla y se
// incluye al exportar a CSV o al imprimir.

const FORMATO_FECHA = new Intl.DateTimeFormat('es-BO', {
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
})

const FORMATO_FECHA_HORA = new Intl.DateTimeFormat('es-BO', {
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
})

function aFecha(valor) {
  if (!valor) return null
  if (valor instanceof Date) return Number.isNaN(valor.getTime()) ? null : valor
  // 'YYYY-MM-DD' se interpreta como fecha local, no UTC.
  const fecha = new Date(String(valor).length === 10 ? `${valor}T00:00:00` : valor)
  return Number.isNaN(fecha.getTime()) ? null : fecha
}

export function formatearFechaReporte(valor) {
  const fecha = aFecha(valor)
  return fecha ? FORMATO_FECHA.format(fecha) : String(valor ?? '')
}

export function formatearFechaHoraReporte(valor = new Date()) {
  const fecha = aFecha(valor)
  return fecha ? FORMATO_FECHA_HORA.format(fecha) : ''
}

export function nombreUsuarioReporte(usuario) {
  const nombre = usuario?.nombre || 'Usuario no identificado'
  return usuario?.rol ? `${nombre} · ${usuario.rol}` : nombre
}

export function rangoReporte({ desde, hasta, rango } = {}) {
  if (rango) return rango
  const inicio = formatearFechaReporte(desde)
  const fin = formatearFechaReporte(hasta)
  if (inicio && fin) return `${inicio} al ${fin}`
  if (inicio) return `Desde ${inicio}`
  if (fin) return `Hasta ${fin}`
  return 'Sin rango de fechas'
}

export function crearMetadata({ usuario, desde, hasta, rango, filtros = [] } = {}) {
  return {
    usuario: { nombre: usuario?.nombre || '', rol: usuario?.rol || '' },
    desde: desde || null,
    hasta: hasta || null,
    rango: rango || null,
    filtros: (filtros || []).filter(
      (filtro) => filtro && String(filtro.valor ?? '').trim() !== '',
    ),
  }
}

// Filas etiqueta/valor para la cabecera del CSV y de la impresión.
export function datosMetadata(metadata, generadoEn = new Date()) {
  if (!metadata) return []
  const filas = [
    { etiqueta: 'Generado', valor: formatearFechaHoraReporte(generadoEn) },
    { etiqueta: 'Usuario', valor: nombreUsuarioReporte(metadata.usuario) },
    { etiqueta: 'Rango de fechas', valor: rangoReporte(metadata) },
  ]
  if (metadata.filtros.length > 0) {
    filas.push({
      etiqueta: 'Filtros aplicados',
      valor: metadata.filtros.map((filtro) => `${filtro.etiqueta}: ${filtro.valor}`).join(' · '),
    })
  }
  return filas
}

export function lineasMetadataCsv(metadata, generadoEn) {
  return datosMetadata(metadata, generadoEn).map((fila) => `${fila.etiqueta}: ${fila.valor}`)
}
