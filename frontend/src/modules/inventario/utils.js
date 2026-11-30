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

export function numero(valor) {
  const n = Number(valor)
  return Number.isFinite(n) ? n : 0
}

export function claseEstado(estado) {
  if (estado === 'Disponible' || estado === 'Habilitado') return 'badge badge-success'
  if (estado === 'Bloqueado' || estado === 'Vencido' || estado === 'Agotado') return 'badge badge-danger'
  return 'badge'
}

export function claseSituacion(situacion) {
  return situacion === 'Vencido' ? 'badge badge-danger' : 'badge badge-warning'
}
