import { Router } from 'express';
import {
  getActivos,
  getAsientos,
  getBalance,
  getCuentas,
  getLibroDiario,
  getLibroMayor,
  getModelos,
  getPeriodos,
  postActivarModelo,
  postAjuste,
  postBloquearCuenta,
  postCerrarPeriodo,
  postConfigurarModelo,
  postCuenta,
  postReabrirPeriodo,
  postRevertirAsiento,
} from './contabilidad.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verContabilidad = requirePermission('CONTABILIDAD_CONSULTAR');
const gestionarContabilidad = requirePermission('CONTABILIDAD_GESTIONAR');
const gestionarPeriodos = requirePermission('PERIODOS_GESTIONAR');
const gestionarActivos = requirePermission('ACTIVOS_GESTIONAR');

router.get('/contabilidad/cuentas', verContabilidad, getCuentas);
router.post('/contabilidad/cuentas', gestionarContabilidad, postCuenta);
router.post('/contabilidad/cuentas/:id/bloquear', gestionarContabilidad, postBloquearCuenta);

router.get('/contabilidad/modelos', verContabilidad, getModelos);
router.post('/contabilidad/modelos', gestionarContabilidad, postConfigurarModelo);
router.post('/contabilidad/modelos/:id/activar', gestionarContabilidad, postActivarModelo);

router.get('/contabilidad/periodos', gestionarPeriodos, getPeriodos);
router.post('/contabilidad/periodos/cerrar', gestionarPeriodos, postCerrarPeriodo);
router.post('/contabilidad/periodos/reabrir', gestionarPeriodos, postReabrirPeriodo);

router.get('/contabilidad/asientos', verContabilidad, getAsientos);
router.post('/contabilidad/asientos/ajuste', gestionarContabilidad, postAjuste);
router.post('/contabilidad/asientos/:id/revertir', gestionarContabilidad, postRevertirAsiento);

router.get('/contabilidad/activos', gestionarActivos, getActivos);

router.get('/contabilidad/libro-diario', verContabilidad, getLibroDiario);
router.get('/contabilidad/libro-mayor', verContabilidad, getLibroMayor);
router.get('/contabilidad/balance', verContabilidad, getBalance);

export default router;