import assert from 'node:assert/strict'
import test from 'node:test'
import { construirCsv, escaparCsv } from '../exportacion.js'

test('escaparCsv respeta separadores, comillas y saltos', () => {
  assert.equal(escaparCsv('José ñ'), 'José ñ')
  assert.equal(escaparCsv('a;b'), '"a;b"')
  assert.equal(escaparCsv('a"b'), '"a""b"')
  assert.equal(escaparCsv('a\nb'), '"a\nb"')
  assert.equal(escaparCsv('a\r\nb'), '"a\r\nb"')
  assert.equal(escaparCsv(null), '')
  assert.equal(escaparCsv(undefined), '')
  assert.equal(escaparCsv(100.5), '100.5')
})

test('construirCsv arma secciones con etiquetas y CRLF', () => {
  const csv = construirCsv([
    {
      titulo: 'Ventas; 2026',
      filas: [{ producto: 'A;B', total: 100.5, nota: 'a"b\nc', vacio: null }],
      etiquetas: { producto: 'Producto', total: 'Total', nota: 'Nota', vacio: 'Vacío' },
    },
    { titulo: 'Vacía', filas: [], etiquetas: { x: 'X' } },
  ])
  assert.equal(
    csv,
    '"Ventas; 2026"\r\nProducto;Total;Nota;Vacío\r\n"A;B";100.5;"a""b\nc";',
  )
  assert.ok(!csv.includes('Vacía'))
})

test('construirCsv sin secciones devuelve cadena vacía', () => {
  assert.equal(construirCsv([]), '')
  assert.equal(construirCsv(), '')
})
