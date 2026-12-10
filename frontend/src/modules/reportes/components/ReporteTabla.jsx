import { useState } from 'react'
import { formatearCelda, formatearMoneda } from '../formato.js'
import { paginaValida, paginar, totalPaginas } from '../paginacion.js'

function renderizarCelda(valor, columna, moneda) {
  if (valor === null || valor === undefined || valor === '') return '—'
  if (moneda.includes(columna)) {
    const numero = Number(valor)
    if (Number.isFinite(numero)) return formatearMoneda(numero)
  }
  return formatearCelda(valor)
}

export default function ReporteTabla({
  titulo,
  filas = [],
  etiquetas = {},
  moneda = [],
  tamanoPagina = 25,
}) {
  const [pagina, setPagina] = useState(1)
  const total = totalPaginas(filas.length, tamanoPagina)
  const paginaActual = paginaValida(pagina, filas.length, tamanoPagina)
  const filasPagina = paginar(filas, paginaActual, tamanoPagina)
  const columnas = filas.length > 0
    ? Object.keys(filas[0] ?? {})
    : Object.keys(etiquetas)

  return (
    <section style={{ marginBottom: '24px' }}>
      <h2>{titulo}</h2>
      {filas.length === 0 ? (
        <div className="empty-state">Sin datos para esta sección.</div>
      ) : (
        <>
          <div className="table-card">
            <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr>
                    {columnas.map((columna) => (
                      <th key={columna} scope="col">{etiquetas[columna] ?? columna}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {filasPagina.map((fila, i) => (
                    <tr key={(paginaActual - 1) * tamanoPagina + i}>
                      {columnas.map((columna) => (
                        <td key={columna}>{renderizarCelda(fila?.[columna], columna, moneda)}</td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
          {total > 1 && (
            <div className="toolbar" style={{ marginTop: '12px', marginBottom: '16px' }}>
              <div className="toolbar-group">
                <button
                  type="button"
                  className="btn"
                  aria-label={`Página anterior de ${titulo}`}
                  onClick={() => setPagina(paginaActual - 1)}
                  disabled={paginaActual === 1}
                >
                  Anterior
                </button>
                <span className="module-subtitle">
                  Página {paginaActual} de {total} · {filas.length} filas
                </span>
                <button
                  type="button"
                  className="btn"
                  aria-label={`Página siguiente de ${titulo}`}
                  onClick={() => setPagina(paginaActual + 1)}
                  disabled={paginaActual === total}
                >
                  Siguiente
                </button>
              </div>
            </div>
          )}
        </>
      )}
    </section>
  )
}
