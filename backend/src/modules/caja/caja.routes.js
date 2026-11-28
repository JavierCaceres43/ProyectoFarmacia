import { Router } from 'express';
import {
  getCajas,
  postCaja,
  postDeshabilitarCaja,
  postHabilitarCaja,
} from './caja.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();
router.get('/cajas', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getCajas);
router.post('/cajas', requirePermission('CAJA_GESTIONAR'), postCaja);
router.post('/cajas/:id/deshabilitar', requirePermission('CAJA_GESTIONAR'), postDeshabilitarCaja);
router.post('/cajas/:id/habilitar', requirePermission('CAJA_GESTIONAR'), postHabilitarCaja);

export default router;
