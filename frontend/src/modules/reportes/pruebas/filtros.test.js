import assert from 'node:assert/strict'
import test from 'node:test'
import { filtrarFilas, isoLocal, rangoComparable, rangoMesActual, rangoMesAnterior } from '../filtros.js'

test('isoLocal usa la fecha local y no se corre de día', () => {
  assert.equal(isoLocal(new Date(2026, 0, 1)), '2026-01-01')
  assert.equal(isoLocal(new Date(2026, 0, 1, 23, 30)), '2026-01-01')
  assert.equal(isoLocal(new Date(2026, 11, 31, 0, 5)), '2026-12-31')
  assert.equal(isoLocal(new Date(2026, 8, 9)), '2026-09-09')
})

test('rangoMesActual va del día 1 a la fecha dada', () => {
  assert.deepEqual(rangoMesActual(new Date(2026, 11, 14)), { desde: '2026-12-01', hasta: '2026-12-14' })
  assert.deepEqual(rangoMesActual(new Date(2026, 0, 1)), { desde: '2026-01-01', hasta: '2026-01-01' })
})

test('rangoMesAnterior cruza el cambio de año', () => {
  assert.deepEqual(rangoMesAnterior(new Date(2026, 0, 15)), { desde: '2025-12-01', hasta: '2025-12-31' })
})

test('rangoMesAnterior respeta meses cortos y bisiestos', () => {
  assert.deepEqual(rangoMesAnterior(new Date(2028, 2, 10)), { desde: '2028-02-01', hasta: '2028-02-29' })
  assert.deepEqual(rangoMesAnterior(new Date(2026, 5, 10)), { desde: '2026-05-01', hasta: '2026-05-31' })
})

test('rangoComparable usa el mismo tramo del mes anterior', () => {
  assert.deepEqual(rangoComparable(new Date(2026, 11, 14)), {
    periodo1: { desde: '2026-11-01', hasta: '2026-11-14' },
    periodo2: { desde: '2026-12-01', hasta: '2026-12-14' },
  })
})

test('rangoComparable recorta al último día del mes anterior', () => {
  assert.deepEqual(rangoComparable(new Date(2026, 2, 31)), {
    periodo1: { desde: '2026-02-01', hasta: '2026-02-28' },
    periodo2: { desde: '2026-03-01', hasta: '2026-03-31' },
  })
})

test('rangoComparable cruza el cambio de año', () => {
  assert.deepEqual(rangoComparable(new Date(2026, 0, 5)), {
    periodo1: { desde: '2025-12-01', hasta: '2025-12-05' },
    periodo2: { desde: '2026-01-01', hasta: '2026-01-05' },
  })
})

test('rangoComparable respeta febrero bisiesto', () => {
  assert.deepEqual(rangoComparable(new Date(2028, 2, 29)), {
    periodo1: { desde: '2028-02-01', hasta: '2028-02-29' },
    periodo2: { desde: '2028-03-01', hasta: '2028-03-29' },
  })
})

test('filtrarFilas compara contra cualquier celda', () => {
  const filas = [
    { producto: 'Paracetamol', marca: 'Ancal', total: 10 },
    { producto: 'Jeringa', marca: 'Otra', total: 20 },
  ]
  assert.equal(filtrarFilas(filas, '').length, 2)
  assert.equal(filtrarFilas(filas, 'PARA').length, 1)
  assert.equal(filtrarFilas(filas, 'ancal').length, 1)
  assert.equal(filtrarFilas(filas, '20').length, 1)
  assert.equal(filtrarFilas(filas, 'x').length, 0)
  assert.deepEqual(filtrarFilas(), [])
})
