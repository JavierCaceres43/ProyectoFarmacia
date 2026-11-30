export const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

export const ESTADOS_COMPRA = ['Registrada', 'Recibida parcial', 'Recibida', 'Anulada']

export function hoyISO() {
  const d = new Date()
  const mes = String(d.getMonth() + 1).padStart(2, '0')
  const dia = String(d.getDate()).padStart(2, '0')
  return `${d.getFullYear()}-${mes}-${dia}`
}

export function formatearFecha(valor) {
  if (!valor) return '—'
  const texto = String(valor).slice(0, 10)
  const [anio, mes, dia] = texto.split('-')
  if (!anio || !mes || !dia) return texto
  return `${dia}/${mes}/${anio}`
}

export function claseEstado(estado) {
  if (estado === 'Recibida') return 'badge badge-success'
  if (estado === 'Recibida parcial') return 'badge badge-warning'
  if (estado === 'Anulada') return 'badge badge-danger'
  return 'badge'
}

export function numero(valor) {
  const n = Number(valor)
  return Number.isFinite(n) ? n : 0
}

export function totalLineas(lineas) {
  return lineas.reduce(
    (total, linea) => total + numero(linea.cantidad) * numero(linea.costo_unitario),
    0,
  )
}
