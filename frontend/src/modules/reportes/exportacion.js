import { formatearCelda, formatearMoneda } from './formato.js'
import { isoLocal } from './filtros.js'
import { datosMetadata, lineasMetadataCsv } from './metadata.js'

function valorCsv(valor) {
  if (valor === null || valor === undefined) return ''
  return String(valor)
}

export function escaparCsv(valor) {
  const contenido = valorCsv(valor)
  const requiereComillas = contenido.includes(';')
    || contenido.includes('"')
    || contenido.includes('\n')
    || contenido.includes('\r')
  if (!requiereComillas) return contenido
  return `"${contenido.replace(/"/g, '""')}"`
}

function columnasDe(seccion) {
  if (seccion.filas.length > 0) return Object.keys(seccion.filas[0] ?? {})
  return Object.keys(seccion.etiquetas ?? {})
}

function etiqueta(seccion, columna) {
  return seccion.etiquetas?.[columna] ?? columna
}

export function construirCsv(secciones, metadata) {
  const bloques = []
  const cabecera = lineasMetadataCsv(metadata)
  if (cabecera.length > 0) {
    bloques.push(cabecera.map((linea) => escaparCsv(linea)).join('\r\n'))
  }
  for (const seccion of secciones ?? []) {
    const filas = seccion.filas ?? []
    if (filas.length === 0) continue
    const columnas = columnasDe({ ...seccion, filas })
    const lineas = [
      escaparCsv(seccion.titulo ?? ''),
      columnas.map((columna) => escaparCsv(etiqueta(seccion, columna))).join(';'),
      ...filas.map((fila) => columnas.map((columna) => escaparCsv(fila?.[columna])).join(';')),
    ]
    bloques.push(lineas.join('\r\n'))
  }
  return bloques.join('\r\n\r\n')
}

export function descargarCsv(nombre, contenido) {
  const nombreArchivo = nombre.endsWith('.csv') ? nombre : `${nombre}.csv`
  const url = URL.createObjectURL(new Blob(['\uFEFF', contenido], { type: 'text/csv;charset=utf-8' }))
  const enlace = document.createElement('a')
  enlace.href = url
  enlace.download = nombreArchivo
  document.body.appendChild(enlace)
  enlace.click()
  enlace.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 0)
}

function escaparHtml(valor) {
  return String(valor ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;')
}

function renderizarCeldaHtml(valor, columna, moneda) {
  if (valor === null || valor === undefined || valor === '') return '—'
  if (moneda.includes(columna)) {
    const numero = Number(valor)
    if (Number.isFinite(numero)) return escaparHtml(formatearMoneda(numero))
  }
  return escaparHtml(formatearCelda(valor))
}

function renderizarTabla(seccion) {
  const filas = seccion.filas ?? []
  const columnas = columnasDe({ ...seccion, filas })
  const moneda = seccion.moneda ?? []
  return `
    <section>
      <h2>${escaparHtml(seccion.titulo ?? '')}</h2>
      <table>
        <thead><tr>${columnas.map((columna) => `<th>${escaparHtml(etiqueta(seccion, columna))}</th>`).join('')}</tr></thead>
        <tbody>${filas.map((fila) => `<tr>${columnas.map((columna) => `<td>${renderizarCeldaHtml(fila?.[columna], columna, moneda)}</td>`).join('')}</tr>`).join('')}</tbody>
      </table>
    </section>`
}

function renderizarMetadataHtml(metadata) {
  const filas = datosMetadata(metadata)
  if (filas.length === 0) return ''
  const items = filas.map((fila) => `
    <div${fila.etiqueta === 'Filtros aplicados' ? ' class="ancho"' : ''}>
      <dt>${escaparHtml(fila.etiqueta)}</dt>
      <dd>${escaparHtml(fila.valor)}</dd>
    </div>`).join('')
  return `<dl class="meta">${items}</dl>`
}

export function imprimirSecciones(secciones, titulo, metadata) {
  const contenido = (secciones ?? []).filter((seccion) => (seccion.filas ?? []).length > 0)
  const ventana = window.open('', '_blank')
  if (!ventana) {
    throw new Error('No se pudo abrir la ventana de impresión. Revise el bloqueo de ventanas emergentes.')
  }

  const html = `<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>${escaparHtml(titulo)}</title>
  <style>
    body { font-family: Arial, sans-serif; color: #172033; margin: 24px; }
    h1 { font-size: 24px; margin-bottom: 24px; }
    h2 { font-size: 17px; margin: 24px 0 10px; }
    table { width: 100%; border-collapse: collapse; margin-bottom: 24px; }
    th, td { border: 1px solid #c7cfda; padding: 7px 9px; text-align: left; vertical-align: top; }
    th { background: #edf1f6; }
    tr { break-inside: avoid; }
    h2 { break-after: avoid; }
    section { break-inside: avoid-page; }
    .meta { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 6px 24px; margin: 0 0 20px; padding: 12px 16px; border: 1px solid #c7cfda; border-radius: 6px; background: #f8fafc; }
    .meta div { margin: 0; }
    .meta dt { font-size: 10px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; color: #64748b; }
    .meta dd { margin: 0; font-size: 12px; }
    .meta .ancho { grid-column: 1 / -1; }
    @page { margin: 14mm; }
    @media print { body { margin: 0; } }
  </style>
</head>
<body>
  <h1>${escaparHtml(titulo)}</h1>
  ${renderizarMetadataHtml(metadata)}
  ${contenido.map(renderizarTabla).join('\n')}
</body>
</html>`

  ventana.document.open()
  ventana.document.write(html)
  ventana.document.close()
  ventana.focus()
  ventana.print()
}

export function nombreExportacion(nombre) {
  return `${nombre}-${isoLocal()}`
}
