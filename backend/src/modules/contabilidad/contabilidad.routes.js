import { Router } from 'express';
import {
  getCuentas, postCuenta, postBloquearCuenta,
  getModelos, postModelo, postActivarModelo,
  getPeriodos, postCerrarPeriodo, postReabrirPeriodo,
  getAsientos, postGenerarAsiento, postGenerarPendientes, postRevertirAsiento, postRegistrarAjuste,
  getActivos, postActivo, postCalcularDepreciacion, postBajaActivo,
  getLibroDiario, getLibroMayor, getBalance,
} from './contabilidad.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const consultar = requirePermission('CONTABILIDAD_CONSULTAR');
const gestionar = requirePermission('CONTABILIDAD_GESTIONAR');
const leerCuentas = requirePermission('CONTABILIDAD_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR');
// Los procedures usp_ModeloContable_Listar y usp_PeriodoContable_Listar exigen
// CONTABILIDAD_CONSULTAR. Aceptar solo CONTABILIDAD_GESTIONAR aquí producía un 403
// de SQL después de haber pasado el middleware.
const periodos = requirePermission('PERIODOS_GESTIONAR');
const activos = requirePermission('ACTIVOS_GESTIONAR');
const revertir = requirePermission('CONTABILIDAD_GESTIONAR', 'VENTAS_ANULAR');

router.get('/contabilidad/cuentas-contables', leerCuentas, getCuentas);
router.post('/contabilidad/cuentas-contables', gestionar, postCuenta);
router.post('/contabilidad/cuentas-contables/:id/bloquear', gestionar, postBloquearCuenta);

router.get('/contabilidad/modelos', consultar, getModelos);
router.post('/contabilidad/modelos', gestionar, postModelo);
router.post('/contabilidad/modelos/:id/activar', gestionar, postActivarModelo);

router.get('/contabilidad/periodos', consultar, getPeriodos);
router.post('/contabilidad/periodos/:anio/:mes/cerrar', periodos, postCerrarPeriodo);
router.post('/contabilidad/periodos/:anio/:mes/reabrir', periodos, postReabrirPeriodo);

router.get('/contabilidad/asientos', consultar, getAsientos);
// Las rutas específicas van antes que /asientos/:id/revertir para evitar ambigüedades.
router.post('/contabilidad/asientos/generar', gestionar, postGenerarAsiento);
router.post('/contabilidad/asientos/generar-pendientes', gestionar, postGenerarPendientes);
router.post('/contabilidad/asientos/ajuste', gestionar, postRegistrarAjuste);
router.post('/contabilidad/asientos/:id/revertir', revertir, postRevertirAsiento);

router.get('/contabilidad/activos', requirePermission('ACTIVOS_GESTIONAR', 'CONTABILIDAD_CONSULTAR'), getActivos);
router.post('/contabilidad/activos', activos, postActivo);
router.post('/contabilidad/activos/depreciacion', activos, postCalcularDepreciacion);
router.post('/contabilidad/activos/:id/baja', activos, postBajaActivo);

router.get('/contabilidad/reportes/libro-diario', consultar, getLibroDiario);
router.get('/contabilidad/reportes/mayor', consultar, getLibroMayor);
router.get('/contabilidad/reportes/balance', consultar, getBalance);

export default router;
