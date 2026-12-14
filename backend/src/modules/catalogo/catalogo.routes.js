import { Router } from 'express';
import {
  getProductos,
  getProducto,
  postProducto,
  putProducto,
  postDeshabilitarProducto,
  postHabilitarProducto,
  getProductoPorCodigo,
  getCodigos,
  postCodigo,
  putCodigo,
  postQR,
  getPresentaciones,
  postPresentacion,
  putPresentacion,
  postDeshabilitarPresentacion,
  postHabilitarPresentacion,
  getSugerenciaPrecios,
  getCategorias,
  postCategoria,
  putCategoria,
  postDeshabilitarCategoria,
  postHabilitarCategoria,
} from './catalogo.controller.js';

import { requirePermission } from '../../middlewares/session.js';

const router = Router();
router.get('/productos/sugerencia-precios', requirePermission('PRODUCTOS_GESTIONAR', 'COMPRAS_CONSULTAR'), getSugerenciaPrecios);
router.get('/productos', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getProductos);
router.get('/productos/codigo/:codigo', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getProductoPorCodigo);
router.get('/productos/:id/codigos', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getCodigos);
router.post('/productos/:id/codigos', requirePermission('PRODUCTOS_GESTIONAR'), postCodigo);
router.put('/codigos/:id', requirePermission('PRODUCTOS_GESTIONAR'), putCodigo);
router.post('/productos/:id/qr', requirePermission('PRODUCTOS_GESTIONAR'), postQR);
router.get('/productos/:id/presentaciones', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getPresentaciones);
router.post('/productos/:id/presentaciones', requirePermission('PRODUCTOS_GESTIONAR'), postPresentacion);
router.put('/presentaciones/:id', requirePermission('PRODUCTOS_GESTIONAR'), putPresentacion);
router.post('/presentaciones/:id/deshabilitar', requirePermission('PRODUCTOS_GESTIONAR'), postDeshabilitarPresentacion);
router.post('/presentaciones/:id/habilitar', requirePermission('PRODUCTOS_GESTIONAR'), postHabilitarPresentacion);
router.get('/productos/:id', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getProducto);
router.post('/productos', requirePermission('PRODUCTOS_GESTIONAR'), postProducto);
router.put('/productos/:id', requirePermission('PRODUCTOS_GESTIONAR'), putProducto);
router.post('/productos/:id/deshabilitar', requirePermission('PRODUCTOS_GESTIONAR'), postDeshabilitarProducto);
router.post('/productos/:id/habilitar', requirePermission('PRODUCTOS_GESTIONAR'), postHabilitarProducto);
router.get('/categorias', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getCategorias);
router.post('/categorias', requirePermission('PRODUCTOS_GESTIONAR'), postCategoria);
router.put('/categorias/:id', requirePermission('PRODUCTOS_GESTIONAR'), putCategoria);
router.post('/categorias/:id/deshabilitar', requirePermission('PRODUCTOS_GESTIONAR'), postDeshabilitarCategoria);
router.post('/categorias/:id/habilitar', requirePermission('PRODUCTOS_GESTIONAR'), postHabilitarCategoria);

export default router;
