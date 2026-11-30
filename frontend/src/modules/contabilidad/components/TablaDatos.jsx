import { useMemo, useState } from 'react'
import { Vacio } from './Ui.jsx'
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
  enlace.click()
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

  function cambiarOrden(clave) {
    setOrden((actual) => ({
      clave,
      dir: actual.clave === clave && actual.dir === 'asc' ? 'desc' : 'asc',
    }))
    setPagina(1)
  }

  const columnasVisibles = useMemo(
    () => columnas.filter((columna) => columna.ocultar !== true),
    [columnas],
  )

  const nombreBase = archivo.replace(/\.csv$/i, '')

  function exportarCsv() {
    descargarCsv(`${nombreBase}.csv`, [
      columnasVisibles.map((columna) => columna.titulo),
      ...ordenadas.map((fila) => columnasVisibles.map((columna) => valorDe(columna, fila))),
    ])
  }

  function exportarAExcel() {
    exportarExcel({ nombre: nombreBase, titulo, columnas, filas: ordenadas, meta })
  }

  function exportarAPdf() {
    exportarPdf({ titulo, columnas, filas: ordenadas, meta })
  }

  return (
    <div className="cont-tabla-datos">
      {(buscar || exportar || imprimir) && (
        <div className="cont-tabla-toolbar cont-print-hide">
          {buscar && (
            <input
              className="cont-input cont-buscar-tabla"
              type="search"
              value={texto}
              onChange={(evento) => { setTexto(evento.target.value); setPagina(1) }}
              placeholder={`Buscar en ${titulo}...`}
              aria-label={`Buscar en ${titulo}`}
            />
          )}
          <span className="cont-tabla-conteo">{ordenadas.length} {titulo}</span>
          <div className="cont-actions">
            {exportar && (
              <>
                <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={ordenadas.length === 0} onClick={exportarCsv}>
                  CSV
                </button>
                <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={ordenadas.length === 0} onClick={exportarAExcel}>
                  Excel
                </button>
                <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={ordenadas.length === 0} onClick={exportarAPdf}>
                  PDF
                </button>
              </>
            )}
            {imprimir && (
              <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={ordenadas.length === 0} onClick={() => window.print()}>
                Imprimir
              </button>
            )}
          </div>
        </div>
      )}

      <div className="cont-table-wrap">
        <table className={`cont-table${compacto ? ' cont-table-compacta' : ''}`}>
          <thead>
            <tr>
              {columnasVisibles.map((columna) => (
                <th
                  key={columna.clave}
                  className={columna.alinear === 'num' ? 'cont-num' : columna.alinear === 'der' ? 'cont-right' : ''}
                  style={columna.ancho ? { width: columna.ancho } : undefined}
                  scope="col"
                >
                  <button type="button" className="cont-th-btn" onClick={() => cambiarOrden(columna.clave)}>
                    {columna.titulo}
                    <span className="cont-th-orden">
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
                  <div className="cont-carga" role="status" aria-live="polite">
                    <span className="cont-spinner" aria-hidden="true" />
                    Cargando {titulo}...
                  </div>
                </td>
              </tr>
            )}
            {!cargando && visibles.length === 0 && (
              <tr><td colSpan={columnasVisibles.length}><Vacio>{vacio}</Vacio></td></tr>
            )}
            {visibles.map((fila, indice) => (
              <tr key={idFila(fila, inicio + indice)} className={filaClassName ? filaClassName(fila) : undefined}>
                {columnasVisibles.map((columna) => (
                  <td
                    key={columna.clave}
                    className={columna.alinear === 'num' ? 'cont-num' : columna.alinear === 'der' ? 'cont-right' : ''}
                  >
                    {columna.render ? columna.render(fila) : valorDe(columna, fila) ?? '-'}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
          {pie && <tfoot><tr>{pie}</tr></tfoot>}
        </table>
      </div>

      {totalPaginas > 1 && (
        <div className="cont-tabla-pager cont-print-hide">
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={paginaSegura <= 1} onClick={() => setPagina(paginaSegura - 1)}>Anterior</button>
          <span>Página {paginaSegura} de {totalPaginas}</span>
          <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={paginaSegura >= totalPaginas} onClick={() => setPagina(paginaSegura + 1)}>Siguiente</button>
        </div>
      )}
    </div>
  )
}
