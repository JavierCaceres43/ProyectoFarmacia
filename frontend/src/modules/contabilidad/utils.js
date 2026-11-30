const importes = new Intl.NumberFormat('es-BO', {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
})

export function dinero(valor) {
  return importes.format(Number(valor) || 0)
}

export function fechaCorta(valor) {
  if (!valor) return '—'
  const fecha = new Date(valor)
  return Number.isNaN(fecha.getTime()) ? String(valor) : fecha.toLocaleDateString('es-BO')
}

export function rangoPorDefecto() {
  const hoy = new Date()
  const anio = hoy.getFullYear()
  const mes = String(hoy.getMonth() + 1).padStart(2, '0')
  const ultimo = new Date(anio, hoy.getMonth() + 1, 0).getDate()
  return {
    desde: `${anio}-${mes}-01`,
    hasta: `${anio}-${mes}-${String(ultimo).padStart(2, '0')}`,
  }
}
