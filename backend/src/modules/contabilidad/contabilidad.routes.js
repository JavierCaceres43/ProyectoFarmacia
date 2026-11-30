import { Router } from 'express';
import { requirePermission } from '../../middlewares/session.js';
import {
  getActivos,
  getAsientos,
  getBalance,
  getCuentas,
  getLibroDiario,
  getLibroMayor,
  getModelos,
  getPeriodos,
  postActivo,
  postActivarModelo,
  postAjuste,
  postBajaActivo,
  postBloquearCuenta,
  postCerrarPeriodo,
  postCuenta,
  postDepreciacion,
  postGenerarPendientes,
  postModelo,
  postReabrirPeriodo,
  postRevertirAsiento,
} from './contabilidad.controller.js';

const router = Router();
const consultar = requirePermission('CONTABILIDAD_CONSULTAR');
const gestionar = requirePermission('CONTABILIDAD_GESTIONAR');
const periodos = requirePermission('PERIODOS_GESTIONAR');
const revertir = requirePermission('CONTABILIDAD_GESTIONAR', 'VENTAS_ANULAR');
const activos = requirePermission('ACTIVOS_GESTIONAR', 'CONTABILIDAD_CONSULTAR');
const gestionarActivos = requirePermission('ACTIVOS_GESTIONAR');

router.get('/contabilidad/cuentas', requirePermission('CONTABILIDAD_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR'), getCuentas);
router.post('/contabilidad/cuentas', gestionar, postCuenta);
router.post('/contabilidad/cuentas/:id/bloquear', gestionar, postBloquearCuenta);

router.get('/contabilidad/modelos', consultar, getModelos);
router.post('/contabilidad/modelos', gestionar, postModelo);
router.post('/contabilidad/modelos/:id/activar', gestionar, postActivarModelo);

router.get('/contabilidad/periodos', consultar, getPeriodos);
router.post('/contabilidad/periodos/:anio/:mes/cerrar', periodos, postCerrarPeriodo);
router.post('/contabilidad/periodos/:anio/:mes/reabrir', periodos, postReabrirPeriodo);

router.get('/contabilidad/asientos', consultar, getAsientos);
router.post('/contabilidad/asientos/generar-pendientes', gestionar, postGenerarPendientes);
router.post('/contabilidad/asientos/ajuste', gestionar, postAjuste);
router.post('/contabilidad/asientos/:id/revertir', revertir, postRevertirAsiento);

router.get('/contabilidad/reportes/libro-diario', consultar, getLibroDiario);
router.get('/contabilidad/reportes/mayor', consultar, getLibroMayor);
router.get('/contabilidad/reportes/balance', consultar, getBalance);

router.get('/contabilidad/activos', activos, getActivos);
router.post('/contabilidad/activos', gestionarActivos, postActivo);
router.post('/contabilidad/activos/:id/baja', gestionarActivos, postBajaActivo);
router.post('/contabilidad/activos/depreciacion', gestionarActivos, postDepreciacion);

export default router;
