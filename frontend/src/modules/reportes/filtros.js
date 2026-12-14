export function isoLocal(fecha = new Date()) {
  const anio = fecha.getFullYear()
  const mes = String(fecha.getMonth() + 1).padStart(2, '0')
  const dia = String(fecha.getDate()).padStart(2, '0')
  return `${anio}-${mes}-${dia}`
}

export function rangoMesActual(hoy = new Date()) {
  const primerDia = new Date(hoy.getFullYear(), hoy.getMonth(), 1)
  return { desde: isoLocal(primerDia), hasta: isoLocal(hoy) }
}

export function rangoMesAnterior(hoy = new Date()) {
  const primerDia = new Date(hoy.getFullYear(), hoy.getMonth() - 1, 1)
  const ultimoDia = new Date(hoy.getFullYear(), hoy.getMonth(), 0)
  return { desde: isoLocal(primerDia), hasta: isoLocal(ultimoDia) }
}

// Períodos comparables: el mes actual hasta hoy contra el mismo tramo
// del mes anterior (recortado al último día si ese mes es más corto).
export function rangoComparable(hoy = new Date()) {
  const anio = hoy.getFullYear()
  const mes = hoy.getMonth()
  const dia = hoy.getDate()
  const ultimoDiaAnterior = new Date(anio, mes, 0).getDate()
  const diaAnterior = Math.min(dia, ultimoDiaAnterior)
  return {
    periodo1: {
      desde: isoLocal(new Date(anio, mes - 1, 1)),
      hasta: isoLocal(new Date(anio, mes - 1, diaAnterior)),
    },
    periodo2: {
      desde: isoLocal(new Date(anio, mes, 1)),
      hasta: isoLocal(hoy),
    },
  }
}

export function filtrarFilas(filas = [], texto = '') {
  const termino = texto.trim().toLowerCase()
  if (!termino) return filas
  return filas.filter((fila) => Object.values(fila ?? {}).some(
    (valor) => String(valor ?? '').toLowerCase().includes(termino),
  ))
}
