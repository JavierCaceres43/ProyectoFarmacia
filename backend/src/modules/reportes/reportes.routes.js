import { Router } from 'express';
import {
  getAntiguedadCobrar,
  getReporteCompras,
  getReporteInventario,
  getReporteVentas,
  getUtilidadProducto,
} from './reportes.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verReportes = requirePermission('REPORTES_VER');

router.get('/reportes/ventas', verReportes, getReporteVentas);
router.get('/reportes/compras', verReportes, getReporteCompras);
router.get('/reportes/inventario', verReportes, getReporteInventario);
router.get('/reportes/antiguedad-cobrar', verReportes, getAntiguedadCobrar);
router.get('/reportes/utilidad-producto', verReportes, getUtilidadProducto);

export default router;