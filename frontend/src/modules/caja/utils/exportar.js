/**
 * Exportación sin dependencias externas del módulo Caja/Tesorería.
 * - Excel: tabla HTML con MIME de hoja de cálculo (compatible con Excel/LibreOffice).
 * - PDF: documento de impresión en un iframe oculto, usando el diálogo del navegador
 *   y CSS propio. El usuario puede "Guardar como PDF".
 */

function escaparHtml(valor) {
  return String(valor ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;')
}

function textoCelda(valor) {
  if (valor === null || valor === undefined || valor === '') return '-'
  if (valor instanceof Date) return valor.toLocaleDateString('es-BO')
  return String(valor)
}

function columnasVisibles(columnas) {
  return columnas.filter((columna) => columna.ocultar !== true && columna.exportar !== false)
}

function valorDe(columna, fila) {
  return columna.valor ? columna.valor(fila) : fila[columna.clave]
}

function construirTabla(columnas, filas, { alineadas = true } = {}) {
  const visibles = columnasVisibles(columnas)
  const cabecera = visibles.map((columna) => `<th>${escaparHtml(columna.titulo)}</th>`).join('')
  const cuerpo = filas.map((fila) => (
    `<tr>${visibles.map((columna) => {
      const clase = alineadas && columna.alinear === 'num' ? ' class="num"' : ''
      return `<td${clase}>${escaparHtml(textoCelda(valorDe(columna, fila)))}</td>`
    }).join('')}</tr>`
  )).join('')
  return `<table><thead><tr>${cabecera}</tr></thead><tbody>${cuerpo}</tbody></table>`
}

function nombreArchivo(nombre, extension) {
  const base = String(nombre || 'exportacion').replace(/\.[^.]+$/, '').replace(/[^\w-]/g, '_')
  return `${base}.${extension}`
}

function descargar(nombre, contenido, mime) {
  const blob = new Blob([`\uFEFF${contenido}`], { type: mime })
  const enlace = document.createElement('a')
  enlace.href = URL.createObjectURL(blob)
  enlace.download = nombre
  document.body.appendChild(enlace)
  enlace.click()
  enlace.remove()
  URL.revokeObjectURL(enlace.href)
}

/**
 * Exporta a un archivo .xls (tabla HTML) que Excel abre de forma nativa.
 * @param {{nombre:string, titulo?:string, columnas:Array, filas:Array, meta?:Object}} opciones
 */
export function exportarExcel({ nombre, titulo = 'Listado', columnas, filas, meta = {} }) {
  const metadatos = Object.entries(meta)
    .filter(([, valor]) => valor !== undefined && valor !== null && valor !== '')
    .map(([clave, valor]) => `<tr><th>${escaparHtml(clave)}</th><td colspan="${Math.max(1, columnasVisibles(columnas).length - 1)}">${escaparHtml(valor)}</td></tr>`)
    .join('')

  const html = `<!doctype html><html><head><meta charset="utf-8"><title>${escaparHtml(titulo)}</title>
<style>
  body{font-family:Calibri,Arial,sans-serif;font-size:11pt}
  h1{font-size:14pt;margin:0 0 8pt}
  table{border-collapse:collapse;width:100%;margin-bottom:12pt}
  th,td{border:1px solid #94a3b8;padding:4pt 6pt;text-align:left;vertical-align:top}
  thead th{background:#dbeafe;font-weight:bold}
  td.num{mso-number-format:"\\#\\,\\#0\\.00";text-align:right}
</style></head><body>
<h1>${escaparHtml(titulo)}</h1>
<table>${metadatos}</table>
${construirTabla(columnas, filas)}
</body></html>`

  descargar(nombreArchivo(nombre, 'xls'), html, 'application/vnd.ms-excel;charset=utf-8;')
}

/**
 * Abre el diálogo de impresión con un documento limpio; el usuario guarda en PDF.
 * @param {{titulo:string, columnas:Array, filas:Array, meta?:Object, nota?:string}} opciones
 */
export function exportarPdf({ titulo, columnas, filas, meta = {}, nota = '' }) {
  const metadatos = Object.entries(meta)
    .filter(([, valor]) => valor !== undefined && valor !== null && valor !== '')
    .map(([clave, valor]) => `<div><strong>${escaparHtml(clave)}:</strong> ${escaparHtml(valor)}</div>`)
    .join('')

  const html = `<!doctype html><html><head><meta charset="utf-8"><title>${escaparHtml(titulo)}</title>
<style>
  @page{size:A4 landscape;margin:14mm}
  body{font-family:Arial,sans-serif;font-size:9pt;color:#0f172a;margin:0}
  h1{font-size:15pt;margin:0 0 4pt}
  .meta{font-size:9pt;color:#475569;margin-bottom:10pt}
  table{border-collapse:collapse;width:100%}
  th,td{border:1px solid #cbd5e1;padding:4pt 6pt;text-align:left;vertical-align:top}
  thead th{background:#e2e8f0;font-weight:bold}
  tbody tr:nth-child(even){background:#f8fafc}
  td.num{text-align:right;font-variant-numeric:tabular-nums}
  .nota{margin-top:10pt;font-size:8pt;color:#64748b}
  @media print{body{margin:0}}
</style></head><body>
<h1>${escaparHtml(titulo)}</h1>
<div class="meta">${metadatos}</div>
${construirTabla(columnas, filas)}
${nota ? `<div class="nota">${escaparHtml(nota)}</div>` : ''}
</body></html>`

  const iframe = document.createElement('iframe')
  iframe.setAttribute('aria-hidden', 'true')
  iframe.style.cssText = 'position:fixed;right:0;bottom:0;width:0;height:0;border:0;'
  document.body.appendChild(iframe)

  const documento = iframe.contentDocument || iframe.contentWindow.document
  documento.open()
  documento.write(html)
  documento.close()

  const imprimir = () => {
    iframe.contentWindow.focus()
    iframe.contentWindow.print()
    window.setTimeout(() => iframe.remove(), 60_000)
  }
  if (documento.readyState === 'complete') imprimir()
  else iframe.contentWindow.addEventListener('load', imprimir, { once: true })
}
