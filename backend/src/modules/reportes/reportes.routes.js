import { Router } from 'express';
import {
  getAntiguedadCobrar,
  getGastosPeriodo,
  getReporteCompras,
  getReporteInventario,
  getReporteVentas,
  getUtilidadProducto,
  getVentasCliente,
} from './reportes.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verReportes = requirePermission('REPORTES_VER');

router.get('/reportes/ventas', verReportes, getReporteVentas);
router.get('/reportes/compras', verReportes, getReporteCompras);
router.get('/reportes/inventario', verReportes, getReporteInventario);
router.get('/reportes/antiguedad-cobrar', verReportes, getAntiguedadCobrar);
router.get('/reportes/utilidad-producto', verReportes, getUtilidadProducto);
router.get('/reportes/ventas-cliente', verReportes, getVentasCliente);
router.get('/reportes/gastos-periodo', verReportes, getGastosPeriodo);

export default router;