import { Router } from 'express';
import {
  getExistencias,
  getProductos,
  getCategorias,
  getLotes,
  getMovimientos,
  getAlertas,
  postAjuste,
  postBloquear,
  postDesbloquear,
  postCorregirVencimiento,
} from './inventario.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const consultar = requirePermission('INVENTARIO_CONSULTAR');
const ajustar = requirePermission('INVENTARIO_AJUSTAR');
const aprobar = requirePermission('INVENTARIO_AJUSTE_APROBAR');
const auxiliares = requirePermission(
  'INVENTARIO_CONSULTAR',
  'INVENTARIO_AJUSTAR',
  'INVENTARIO_AJUSTE_APROBAR',
);

router.get('/inventario/existencias', consultar, getExistencias);
router.get('/inventario/productos', auxiliares, getProductos);
router.get('/inventario/categorias', auxiliares, getCategorias);
router.get('/inventario/movimientos', consultar, getMovimientos);
router.get('/inventario/alertas-vencimiento', consultar, getAlertas);
router.get('/inventario/lotes/:idProducto', consultar, getLotes);

router.post('/inventario/ajustes', ajustar, postAjuste);
router.post('/inventario/lotes/:id/bloquear', ajustar, postBloquear);
router.post('/inventario/lotes/:id/desbloquear', aprobar, postDesbloquear);
router.post('/inventario/lotes/:id/vencimiento', aprobar, postCorregirVencimiento);

export default router;
