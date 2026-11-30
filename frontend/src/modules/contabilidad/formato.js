export const formatoMonto = (valor, moneda = 'BOB') =>
  new Intl.NumberFormat('es-BO', {
    style: 'currency',
    currency: moneda,
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(Number(valor ?? 0))

export const formatoNumero = (valor) =>
  new Intl.NumberFormat('es-BO', { maximumFractionDigits: 2 }).format(Number(valor ?? 0))

export const formatoFecha = (valor) => {
  if (!valor) return '-'
  const texto = String(valor)
  if (/^\d{4}-\d{2}-\d{2}$/.test(texto)) return texto
  const fecha = new Date(texto)
  return Number.isNaN(fecha.getTime()) ? texto : fecha.toLocaleDateString('es-BO')
}

export const formatoPorcentaje = (valor) =>
  `${new Intl.NumberFormat('es-BO', { minimumFractionDigits: 1, maximumFractionDigits: 1 }).format(Number(valor || 0))}%`
