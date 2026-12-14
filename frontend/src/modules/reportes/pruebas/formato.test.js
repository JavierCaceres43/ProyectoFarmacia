import assert from 'node:assert/strict'
import test from 'node:test'
import { formatearCelda, formatearMoneda } from '../formato.js'

test('formatearCelda convierte fechas ISO sin cambiar de zona', () => {
  assert.equal(formatearCelda('2026-12-07'), '07/12/2026')
  assert.equal(formatearCelda('2026-01-01T12:30:00Z'), '01/01/2026')
})

test('formatearCelda deja vacíos y texto', () => {
  assert.equal(formatearCelda(null), '—')
  assert.equal(formatearCelda(undefined), '—')
  assert.equal(formatearCelda('Paracetamol'), 'Paracetamol')
  assert.equal(formatearCelda(10), '10')
})

test('formatearMoneda usa bolivianos', () => {
  const texto = formatearMoneda(1234.5)
  assert.ok(texto.includes('1.234,50') || texto.includes('1,234.50'))
  assert.ok(texto.includes('Bs'))
  assert.equal(formatearMoneda('abc'), 'abc')
})
