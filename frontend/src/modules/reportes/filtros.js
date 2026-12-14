export function isoLocal(fecha = new Date()) {
  const anio = fecha.getFullYear()
  const mes = String(fecha.getMonth() + 1).padStart(2, '0')
  const dia = String(fecha.getDate()).padStart(2, '0')
  return `${anio}-${mes}-${dia}`
}

export function rangoMesActual() {
  const hoy = new Date()
  const primerDia = new Date(hoy.getFullYear(), hoy.getMonth(), 1)
  return { desde: isoLocal(primerDia), hasta: isoLocal(hoy) }
}

export function rangoMesAnterior() {
  const hoy = new Date()
  const primerDia = new Date(hoy.getFullYear(), hoy.getMonth() - 1, 1)
  const ultimoDia = new Date(hoy.getFullYear(), hoy.getMonth(), 0)
  return { desde: isoLocal(primerDia), hasta: isoLocal(ultimoDia) }
}

export function filtrarFilas(filas = [], texto = '') {
  const termino = texto.trim().toLowerCase()
  if (!termino) return filas
  return filas.filter((fila) => Object.values(fila ?? {}).some(
    (valor) => String(valor ?? '').toLowerCase().includes(termino),
  ))
}
