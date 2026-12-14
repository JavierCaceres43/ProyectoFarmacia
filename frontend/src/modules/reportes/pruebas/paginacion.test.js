import assert from 'node:assert/strict'
import test from 'node:test'
import { paginar, paginaValida, totalPaginas } from '../paginacion.js'

test('totalPaginas cubre los bordes', () => {
  assert.equal(totalPaginas(0, 25), 1)
  assert.equal(totalPaginas(1, 25), 1)
  assert.equal(totalPaginas(25, 25), 1)
  assert.equal(totalPaginas(26, 25), 2)
  assert.equal(totalPaginas(50, 25), 2)
  assert.equal(totalPaginas(51, 25), 3)
})

test('totalPaginas rechaza tamaños y cantidades inválidas', () => {
  for (const tamano of [0, -1, 1.5, NaN, Infinity, '25']) {
    assert.throws(() => totalPaginas(1, tamano), RangeError)
  }
  assert.throws(() => totalPaginas(-1, 25), RangeError)
})

test('paginaValida ajusta al rango disponible', () => {
  assert.equal(paginaValida(0, 50, 25), 1)
  assert.equal(paginaValida(-5, 50, 25), 1)
  assert.equal(paginaValida(1, 50, 25), 1)
  assert.equal(paginaValida(2, 50, 25), 2)
  assert.equal(paginaValida(99, 50, 25), 2)
  assert.equal(paginaValida(NaN, 50, 25), 1)
  assert.equal(paginaValida(1, 0, 25), 1)
})

test('paginar recorta sin mutar el arreglo', () => {
  const filas = Array.from({ length: 51 }, (_, i) => ({ i }))
  const copia = [...filas]
  assert.deepEqual(paginar([], 1, 25), [])
  assert.equal(paginar(filas, 1, 25).length, 25)
  assert.equal(paginar(filas, 1, 25)[0].i, 0)
  assert.equal(paginar(filas, 2, 25)[0].i, 25)
  assert.equal(paginar(filas, 3, 25).length, 1)
  assert.equal(paginar(filas, 3, 25)[0].i, 50)
  assert.equal(paginar(filas, 99, 25)[0].i, 50)
  assert.equal(paginar(filas, -1, 25)[0].i, 0)
  assert.deepEqual(filas, copia)
})
