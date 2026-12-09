import { formatearCelda, formatearMoneda } from '../formato.js'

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
}) {
  const columnas = filas.length > 0
    ? Object.keys(filas[0])
    : Object.keys(etiquetas)

  return (
    <section style={{ marginBottom: '24px' }}>
      <h2>{titulo}</h2>
      {filas.length === 0 ? (
        <div className="empty-state">Sin datos para esta sección.</div>
      ) : (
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
                {filas.map((fila, i) => (
                  <tr key={i}>
                    {columnas.map((columna) => (
                      <td key={columna}>{renderizarCelda(fila[columna], columna, moneda)}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </section>
  )
}
