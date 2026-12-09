import { Router } from 'express';
import {
  getAntiguedadCobrar,
  getCierresCaja,
  getGastosPeriodo,
  getReporteCompras,
  getReporteInventario,
  getReporteVentas,
  getUtilidadProducto,
  getVentasCategoria,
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
router.get('/reportes/cierres-caja', verReportes, getCierresCaja);
router.get('/reportes/ventas-categoria', verReportes, getVentasCategoria);

export default router;