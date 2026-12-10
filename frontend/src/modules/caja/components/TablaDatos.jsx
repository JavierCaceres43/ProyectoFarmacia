import { useMemo, useState } from 'react'
import { exportarExcel, exportarPdf } from '../utils/exportar.js'

function escaparCsv(valor) {
  const texto = String(valor ?? '')
  return /[",\n;]/.test(texto) ? `"${texto.replace(/"/g, '""')}"` : texto
}

function descargarCsv(nombre, filas) {
  const contenido = filas.map((fila) => fila.map(escaparCsv).join(';')).join('\n')
  const blob = new Blob([`\uFEFF${contenido}`], { type: 'text/csv;charset=utf-8;' })
  const enlace = document.createElement('a')
  enlace.href = URL.createObjectURL(blob)
  enlace.download = nombre
  document.body.appendChild(enlace)
  enlace.click()
  enlace.remove()
  URL.revokeObjectURL(enlace.href)
}

function normalizar(valor) {
  return String(valor ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
}

function valorDe(columna, fila) {
  return columna.valor ? columna.valor(fila) : fila[columna.clave]
}

function claseAlinear(columna) {
  if (columna.alinear === 'num') return 'caja-num'
  if (columna.alinear === 'der') return 'caja-der'
  if (columna.alinear === 'centro') return 'caja-centro'
  return ''
}

export default function TablaDatos({
  columnas,
  filas,
  idFila = (fila, indice) => fila.id ?? indice,
  tamano = 25,
  titulo = 'registros',
  archivo = 'exportacion',
  meta = {},
  pie,
  buscar = true,
  exportar = true,
  imprimir = false,
  compacto = false,
  vacio = 'No hay registros para los filtros seleccionados.',
  cargando = false,
  filaClassName,
}) {
  const [texto, setTexto] = useState('')
  const [orden, setOrden] = useState({ clave: null, dir: 'asc' })
  const [pagina, setPagina] = useState(1)

  const columnasVisibles = useMemo(
    () => columnas.filter((columna) => columna.ocultar !== true),
    [columnas],
  )

  const columnasExportables = useMemo(
    () => columnasVisibles.filter((columna) => columna.exportar !== false),
    [columnasVisibles],
  )

  const filtradas = useMemo(() => {
    const busqueda = normalizar(texto.trim())
    if (!busqueda) return filas
    return filas.filter((fila) => columnas.some((columna) => normalizar(valorDe(columna, fila)).includes(busqueda)))
  }, [filas, columnas, texto])

  const ordenadas = useMemo(() => {
    if (!orden.clave) return filtradas
    const columna = columnas.find((item) => item.clave === orden.clave)
    if (!columna) return filtradas
    const factor = orden.dir === 'asc' ? 1 : -1
    return [...filtradas].sort((a, b) => {
      const va = valorDe(columna, a)
      const vb = valorDe(columna, b)
      if (typeof va === 'number' && typeof vb === 'number') return (va - vb) * factor
      return normalizar(va).localeCompare(normalizar(vb), 'es', { numeric: true }) * factor
    })
  }, [filtradas, columnas, orden])

  const totalPaginas = Math.max(1, Math.ceil(ordenadas.length / Math.max(1, tamano)))
  const paginaSegura = Math.min(pagina, totalPaginas)
  const inicio = (paginaSegura - 1) * Math.max(1, tamano)
  const visibles = ordenadas.slice(inicio, inicio + Math.max(1, tamano))
  const nombreBase = String(archivo).replace(/\.(csv|xls)$/i, '')

  function cambiarOrden(clave) {
    setOrden((actual) => ({
      clave,
      dir: actual.clave === clave && actual.dir === 'asc' ? 'desc' : 'asc',
    }))
    setPagina(1)
  }

  function exportarCsv() {
    descargarCsv(`${nombreBase}.csv`, [
      columnasExportables.map((columna) => columna.titulo),
      ...ordenadas.map((fila) => columnasExportables.map((columna) => valorDe(columna, fila))),
    ])
  }

  function exportarAExcel() {
    exportarExcel({ nombre: nombreBase, titulo, columnas: columnasExportables, filas: ordenadas, meta })
  }

  function exportarAPdf() {
    exportarPdf({ titulo, columnas: columnasExportables, filas: ordenadas, meta })
  }

  return (
    <div className="caja-tabla-datos">
      {(buscar || exportar || imprimir) && (
        <div className="caja-tabla-toolbar caja-print-hide">
          {buscar && (
            <input
              className="caja-buscar-tabla"
              type="search"
              value={texto}
              onChange={(evento) => { setTexto(evento.target.value); setPagina(1) }}
              placeholder={`Buscar en ${titulo}...`}
              aria-label={`Buscar en ${titulo}`}
            />
          )}
          <span className="caja-tabla-conteo">{ordenadas.length} {titulo}</span>
          {exportar && (
            <div className="caja-tabla-acciones">
              <button type="button" className="btn btn-small" disabled={ordenadas.length === 0} onClick={exportarCsv}>CSV</button>
              <button type="button" className="btn btn-small" disabled={ordenadas.length === 0} onClick={exportarAExcel}>Excel</button>
              <button type="button" className="btn btn-small" disabled={ordenadas.length === 0} onClick={exportarAPdf}>PDF</button>
            </div>
          )}
          {imprimir && (
            <button type="button" className="btn btn-small caja-print-hide" disabled={ordenadas.length === 0} onClick={() => window.print()}>Imprimir</button>
          )}
        </div>
      )}

      <div className="table-scroll">
        <table className={`data-table${compacto ? ' caja-tabla-compacta' : ''}`}>
          <thead>
            <tr>
              {columnasVisibles.map((columna) => (
                <th
                  key={columna.clave}
                  className={claseAlinear(columna)}
                  style={columna.ancho ? { width: columna.ancho } : undefined}
                  scope="col"
                >
                  <button type="button" className="caja-th-btn" onClick={() => cambiarOrden(columna.clave)}>
                    {columna.titulo}
                    <span className="caja-th-orden">
                      {orden.clave === columna.clave ? (orden.dir === 'asc' ? '↑' : '↓') : '↕'}
                    </span>
                  </button>
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {cargando && (
              <tr>
                <td colSpan={columnasVisibles.length}>
                  <div className="caja-carga" role="status" aria-live="polite">
                    <span className="caja-spinner" aria-hidden="true" />
                    Cargando {titulo}...
                  </div>
                </td>
              </tr>
            )}
            {!cargando && visibles.length === 0 && (
              <tr><td colSpan={columnasVisibles.length}><div className="empty-state">{vacio}</div></td></tr>
            )}
            {visibles.map((fila, indice) => (
              <tr key={idFila(fila, inicio + indice)} className={filaClassName ? filaClassName(fila) : undefined}>
                {columnasVisibles.map((columna) => (
                  <td key={columna.clave} className={claseAlinear(columna)}>
                    {columna.render ? columna.render(fila) : (valorDe(columna, fila) ?? '-')}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
          {pie && <tfoot><tr>{pie}</tr></tfoot>}
        </table>
      </div>

      {totalPaginas > 1 && (
        <div className="caja-tabla-pager caja-print-hide">
          <button type="button" className="btn btn-small" disabled={paginaSegura <= 1} onClick={() => setPagina(paginaSegura - 1)}>Anterior</button>
          <span>Página {paginaSegura} de {totalPaginas}</span>
          <button type="button" className="btn btn-small" disabled={paginaSegura >= totalPaginas} onClick={() => setPagina(paginaSegura + 1)}>Siguiente</button>
        </div>
      )}
    </div>
  )
}
