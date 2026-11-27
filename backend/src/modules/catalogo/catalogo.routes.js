import { Router } from 'express';
import {
  getProductos,
  getCategorias,
  postCategoria,
  putCategoria,
  postDeshabilitarCategoria,
  postHabilitarCategoria,
} from './catalogo.controller.js';

import { requirePermission } from '../../middlewares/session.js';

const router = Router();
router.get('/productos', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getProductos);
router.get('/categorias', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getCategorias);
router.post('/categorias', requirePermission('PRODUCTOS_GESTIONAR'), postCategoria);
router.put('/categorias/:id', requirePermission('PRODUCTOS_GESTIONAR'), putCategoria);
router.post('/categorias/:id/deshabilitar', requirePermission('PRODUCTOS_GESTIONAR'), postDeshabilitarCategoria);
router.post('/categorias/:id/habilitar', requirePermission('PRODUCTOS_GESTIONAR'), postHabilitarCategoria);

export default router;
