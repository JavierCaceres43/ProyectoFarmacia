function validarTamanoPagina(tamanoPagina) {
  if (!Number.isInteger(tamanoPagina) || tamanoPagina < 1) {
    throw new RangeError('El tamaño de página debe ser un número entero mayor o igual a 1.')
  }
}

export function totalPaginas(cantidadFilas, tamanoPagina) {
  validarTamanoPagina(tamanoPagina)
  if (!Number.isInteger(cantidadFilas) || cantidadFilas < 0) {
    throw new RangeError('La cantidad de filas debe ser un número entero mayor o igual a 0.')
  }
  return Math.max(1, Math.ceil(cantidadFilas / tamanoPagina))
}

export function paginaValida(pagina, cantidadFilas, tamanoPagina) {
  const total = totalPaginas(cantidadFilas, tamanoPagina)
  if (!Number.isFinite(pagina)) return 1
  const paginaEntera = Math.trunc(pagina)
  return Math.min(total, Math.max(1, paginaEntera))
}

export function paginar(filas, pagina, tamanoPagina) {
  const lista = filas ?? []
  const paginaActual = paginaValida(pagina, lista.length, tamanoPagina)
  const inicio = (paginaActual - 1) * tamanoPagina
  return lista.slice(inicio, inicio + tamanoPagina)
}
