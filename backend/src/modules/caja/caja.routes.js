import { Router } from 'express';
import {
  getCajas, postCaja, postDeshabilitarCaja, postHabilitarCaja,
  getCuentasBancarias, postCuentaBancaria, putCuentaBancaria, postInactivarCuentaBancaria, postHabilitarCuentaBancaria, deleteCuentaBancaria,
  getMediosPago, postMedioPago, putMedioPago, postHabilitarMedioPago, postDeshabilitarMedioPago, deleteMedioPago,
  getCuentasContables,
} from './caja.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();
router.get('/cajas', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getCajas);
router.post('/cajas', requirePermission('CAJA_GESTIONAR'), postCaja);
router.post('/cajas/:id/deshabilitar', requirePermission('CAJA_GESTIONAR'), postDeshabilitarCaja);
router.post('/cajas/:id/habilitar', requirePermission('CAJA_GESTIONAR'), postHabilitarCaja);


router.get('/caja/cuentas-bancarias', requirePermission('MEDIOS_PAGO_GESTIONAR', 'CONTABILIDAD_CONSULTAR'), getCuentasBancarias);
router.post('/caja/cuentas-bancarias', requirePermission('MEDIOS_PAGO_GESTIONAR'), postCuentaBancaria);
router.put('/caja/cuentas-bancarias/:id', requirePermission('MEDIOS_PAGO_GESTIONAR'), putCuentaBancaria);
router.post('/caja/cuentas-bancarias/:id/inactivar', requirePermission('MEDIOS_PAGO_GESTIONAR'), postInactivarCuentaBancaria);
router.post('/caja/cuentas-bancarias/:id/habilitar', requirePermission('MEDIOS_PAGO_GESTIONAR'), postHabilitarCuentaBancaria);
router.delete('/caja/cuentas-bancarias/:id', requirePermission('MEDIOS_PAGO_GESTIONAR'), deleteCuentaBancaria);

router.get('/caja/medios-pago', requirePermission('CAJA_OPERAR', 'MEDIOS_PAGO_GESTIONAR'), getMediosPago);
router.post('/caja/medios-pago', requirePermission('MEDIOS_PAGO_GESTIONAR'), postMedioPago);
router.put('/caja/medios-pago/:id', requirePermission('MEDIOS_PAGO_GESTIONAR'), putMedioPago);
router.post('/caja/medios-pago/:id/habilitar', requirePermission('MEDIOS_PAGO_GESTIONAR'), postHabilitarMedioPago);
router.post('/caja/medios-pago/:id/deshabilitar', requirePermission('MEDIOS_PAGO_GESTIONAR'), postDeshabilitarMedioPago);
router.delete('/caja/medios-pago/:id', requirePermission('MEDIOS_PAGO_GESTIONAR'), deleteMedioPago);

router.get('/caja/cuentas-contables', requirePermission('MEDIOS_PAGO_GESTIONAR','CONTABILIDAD_CONSULTAR'), getCuentasContables);

export default router;
