// Muestra un valor de reporte: las fechas ISO de la API como dd/mm/aaaa
// (sin convertir de zona horaria) y los vacíos como guion.
const FECHA_ISO = /^(\d{4})-(\d{2})-(\d{2})(T[\d:.]+Z?)?$/

export function formatearCelda(valor) {
  if (valor === null || valor === undefined) return '—'
  const coincidencia = typeof valor === 'string' ? valor.match(FECHA_ISO) : null
  if (coincidencia) {
    const [, anio, mes, dia] = coincidencia
    return `${dia}/${mes}/${anio}`
  }
  return String(valor)
}

const FORMATO_MONEDA = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

export function formatearMoneda(valor) {
  const numero = Number(valor)
  return Number.isFinite(numero) ? FORMATO_MONEDA.format(numero) : formatearCelda(valor)
}
