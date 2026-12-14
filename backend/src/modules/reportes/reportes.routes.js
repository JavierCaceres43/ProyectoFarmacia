import { Router } from 'express';
import {
  getAntiguedadCobrar,
  getCierresCaja,
  getComparativoVentas,
  getGastosPeriodo,
  getReporteCompras,
  getReporteInventario,
  getReporteVentas,
  getUtilidadProducto,
  getUltimosMovimientos,
  getVentasCategoria,
  getVentasCliente,
  getVentasVendedor,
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
router.get('/reportes/ventas-vendedor', verReportes, getVentasVendedor);
router.get('/reportes/ultimos-movimientos', verReportes, getUltimosMovimientos);
router.get('/reportes/comparativo-ventas', verReportes, getComparativoVentas);

export default router;