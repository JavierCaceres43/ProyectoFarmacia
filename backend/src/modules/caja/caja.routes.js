import { Router } from 'express';
import {
  getCajas, postCaja, putCaja, postDeshabilitarCaja, postHabilitarCaja, deleteCaja,
  getSesionActual, postAbrirSesion, postCerrarSesion, postCerrarSesionForzado,
  postMovimiento, getMovimientos, putMovimiento, postAnularMovimiento,
  getSaldoSugerido, getAlertasSesionesAbiertas, getSesionesCerradas, getResumenMedios, getComprobanteSesion,
  getCuentasBancarias, postCuentaBancaria, putCuentaBancaria, postInactivarCuentaBancaria, postHabilitarCuentaBancaria, deleteCuentaBancaria,
  getMediosPago, postMedioPago, putMedioPago, postHabilitarMedioPago, postDeshabilitarMedioPago, deleteMedioPago,
  getCuentasContables,
  getReporteCajaDiario, getReporteDiferenciasCaja, getReporteResumenMediosPago,
  getMovimientosBancarios, postMovimientoBancario, postDepositoDesdeCaja,
  postAnularMovimientoBancario, postConciliarMovimientoBancario, getSaldoMovimientoBancario,
  postTransferenciaBancaria, getResumenFinanciero,
} from './caja.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

router.get('/cajas', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getCajas);
router.post('/cajas', requirePermission('CAJA_GESTIONAR'), postCaja);
router.put('/cajas/:id', requirePermission('CAJA_GESTIONAR'), putCaja);
router.post('/cajas/:id/deshabilitar', requirePermission('CAJA_GESTIONAR'), postDeshabilitarCaja);
router.post('/cajas/:id/habilitar', requirePermission('CAJA_GESTIONAR'), postHabilitarCaja);
router.delete('/cajas/:id', requirePermission('CAJA_GESTIONAR'), deleteCaja);

router.get('/caja/sesion-actual', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getSesionActual);
router.post('/caja/sesiones/abrir', requirePermission('CAJA_OPERAR'), postAbrirSesion);
router.post('/caja/sesiones/:id/cerrar', requirePermission('CAJA_OPERAR'), postCerrarSesion);
router.post('/caja/sesiones/:id/cerrar-forzado', requirePermission('CAJA_GESTIONAR'), postCerrarSesionForzado);
router.get('/caja/sesiones/saldo-sugerido', requirePermission('CAJA_OPERAR'), getSaldoSugerido);
router.get('/caja/sesiones/alertas-abiertas', requirePermission('CAJA_OPERAR', 'CAJA_GESTIONAR'), getAlertasSesionesAbiertas);
router.get('/caja/sesiones/cerradas', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getSesionesCerradas);
router.get('/caja/sesiones/:id/resumen-medios', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getResumenMedios);
router.get('/caja/sesiones/:id/comprobante', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getComprobanteSesion);

router.post('/caja/movimientos', requirePermission('CAJA_OPERAR'), postMovimiento);
router.get('/caja/sesiones/:idSesion/movimientos', requirePermission('CAJA_OPERAR', 'CAJA_CONSULTAR', 'CAJA_GESTIONAR'), getMovimientos);
router.put('/caja/movimientos/:id', requirePermission('CAJA_OPERAR', 'CAJA_GESTIONAR'), putMovimiento);
router.post('/caja/movimientos/:id/anular', requirePermission('CAJA_OPERAR', 'CAJA_GESTIONAR'), postAnularMovimiento);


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

// TES-02: reportes
router.get('/caja/reportes/diario', requirePermission('CAJA_CONSULTAR'), getReporteCajaDiario);
router.get('/caja/reportes/diferencias', requirePermission('CAJA_CONSULTAR'), getReporteDiferenciasCaja);
router.get('/caja/reportes/resumen-medios', requirePermission('CAJA_CONSULTAR'), getReporteResumenMediosPago);

// TES-02: movimientos bancarios
router.get('/caja/movimientos-bancarios', requirePermission('MEDIOS_PAGO_GESTIONAR','CAJA_CONSULTAR'), getMovimientosBancarios);
router.post('/caja/movimientos-bancarios', requirePermission('MEDIOS_PAGO_GESTIONAR'), postMovimientoBancario);
router.post('/caja/movimientos-bancarios/deposito-desde-caja', requirePermission('MEDIOS_PAGO_GESTIONAR'), postDepositoDesdeCaja);
router.post('/caja/movimientos-bancarios/transferencia', requirePermission('MEDIOS_PAGO_GESTIONAR'), postTransferenciaBancaria);
router.post('/caja/movimientos-bancarios/:id/anular', requirePermission('MEDIOS_PAGO_GESTIONAR'), postAnularMovimientoBancario);
router.post('/caja/movimientos-bancarios/:id/conciliar', requirePermission('MEDIOS_PAGO_GESTIONAR'), postConciliarMovimientoBancario);
router.get('/caja/movimientos-bancarios/saldo/:idCuenta', requirePermission('MEDIOS_PAGO_GESTIONAR','CAJA_CONSULTAR'), getSaldoMovimientoBancario);

// 023: panel financiero consolidado
router.get('/caja/resumen-financiero', requirePermission('MEDIOS_PAGO_GESTIONAR','CAJA_CONSULTAR'), getResumenFinanciero);

export default router;
