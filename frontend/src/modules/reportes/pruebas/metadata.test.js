import assert from 'node:assert/strict'
import test from 'node:test'
import { crearMetadata, datosMetadata, rangoReporte } from '../metadata.js'

test('rangoReporte arma el texto del rango', () => {
  assert.equal(rangoReporte({ desde: '2026-12-01', hasta: '2026-12-07' }), '01/12/2026 al 07/12/2026')
  assert.equal(rangoReporte({ desde: '2026-12-01' }), 'Desde 01/12/2026')
  assert.equal(rangoReporte({ hasta: '2026-12-07' }), 'Hasta 07/12/2026')
  assert.equal(rangoReporte({}), 'Sin rango de fechas')
  assert.equal(rangoReporte({ rango: 'Mes actual' }), 'Mes actual')
})

test('crearMetadata descarta filtros vacíos', () => {
  const metadata = crearMetadata({
    usuario: { nombre: 'Admin', rol: 'Administradora' },
    desde: '2026-12-01',
    hasta: '2026-12-07',
    filtros: [
      { etiqueta: 'Estado', valor: 'Recibida' },
      { etiqueta: 'Proveedor', valor: '' },
      { etiqueta: 'Texto', valor: '   ' },
      null,
    ],
  })
  assert.deepEqual(metadata.filtros, [{ etiqueta: 'Estado', valor: 'Recibida' }])
  assert.equal(metadata.usuario.nombre, 'Admin')
})

test('datosMetadata resume usuario, rango y filtros', () => {
  const metadata = crearMetadata({
    usuario: { nombre: 'Admin', rol: 'Administradora' },
    desde: '2026-12-01',
    hasta: '2026-12-07',
    filtros: [{ etiqueta: 'Estado', valor: 'Recibida' }],
  })
  const filas = datosMetadata(metadata, new Date(2026, 11, 7, 10, 30))
  const etiquetas = filas.map((fila) => fila.etiqueta)
  assert.deepEqual(etiquetas, ['Generado', 'Usuario', 'Rango de fechas', 'Filtros aplicados'])
  assert.equal(filas[1].valor, 'Admin · Administradora')
  assert.equal(filas[2].valor, '01/12/2026 al 07/12/2026')
  assert.equal(filas[3].valor, 'Estado: Recibida')
  assert.deepEqual(datosMetadata(null), [])
})
