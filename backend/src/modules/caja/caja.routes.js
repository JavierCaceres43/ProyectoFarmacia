import { Router } from 'express';
import {
  getCajas,
  postCaja,
  postDeshabilitarCaja,
  postHabilitarCaja,
  getSesiones,
  postSesion,
  postCerrarSesion,
  getMovimientos,
  postMovimiento,
  getMediosPago,
  postMedioPago,
  postHabilitarMedioPago,
  getCuentasBancarias,
  postCuentaBancaria,
} from './caja.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();
const operar = requirePermission('CAJA_OPERAR');
const consultar = requirePermission('CAJA_CONSULTAR', 'CAJA_OPERAR');
const gestionar = requirePermission('MEDIOS_PAGO_GESTIONAR');

router.get('/cajas', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getCajas);
router.post('/cajas', requirePermission('CAJA_GESTIONAR'), postCaja);
router.post('/cajas/:id/deshabilitar', requirePermission('CAJA_GESTIONAR'), postDeshabilitarCaja);
router.post('/cajas/:id/habilitar', requirePermission('CAJA_GESTIONAR'), postHabilitarCaja);

router.get('/caja/sesiones', consultar, getSesiones);
router.post('/caja/sesiones', operar, postSesion);
router.post('/caja/sesiones/:id/cerrar', operar, postCerrarSesion);
router.get('/caja/sesiones/:id/movimientos', consultar, getMovimientos);
router.post('/caja/sesiones/:id/movimientos', operar, postMovimiento);

router.get('/caja/medios-pago', requirePermission('CAJA_OPERAR', 'MEDIOS_PAGO_GESTIONAR'), getMediosPago);
router.post('/caja/medios-pago', gestionar, postMedioPago);
router.post('/caja/medios-pago/:id/habilitar', gestionar, postHabilitarMedioPago);

router.get('/caja/cuentas-bancarias', requirePermission('MEDIOS_PAGO_GESTIONAR', 'CONTABILIDAD_CONSULTAR'), getCuentasBancarias);
router.post('/caja/cuentas-bancarias', gestionar, postCuentaBancaria);

export default router;
