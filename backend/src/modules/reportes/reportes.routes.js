import { Router } from 'express';
import { getReporteCompras, getReporteInventario, getReporteVentas } from './reportes.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verReportes = requirePermission('REPORTES_VER');

router.get('/reportes/ventas', verReportes, getReporteVentas);
router.get('/reportes/compras', verReportes, getReporteCompras);
router.get('/reportes/inventario', verReportes, getReporteInventario);

export default router;