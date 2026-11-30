import { Router } from 'express';
import { requirePermission } from '../../middlewares/session.js';
import {
  getActivos,
  getBalance,
  getCuentas,
  getLibroDiario,
  getLibroMayor,
  postActivo,
  postBajaActivo,
  postDepreciacion,
} from './contabilidad.controller.js';

const router = Router();
const consultar = requirePermission('CONTABILIDAD_CONSULTAR');
const activos = requirePermission('ACTIVOS_GESTIONAR', 'CONTABILIDAD_CONSULTAR');
const gestionarActivos = requirePermission('ACTIVOS_GESTIONAR');

router.get('/contabilidad/cuentas', requirePermission('CONTABILIDAD_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR'), getCuentas);
router.get('/contabilidad/reportes/libro-diario', consultar, getLibroDiario);
router.get('/contabilidad/reportes/mayor', consultar, getLibroMayor);
router.get('/contabilidad/reportes/balance', consultar, getBalance);

router.get('/contabilidad/activos', activos, getActivos);
router.post('/contabilidad/activos', gestionarActivos, postActivo);
router.post('/contabilidad/activos/:id/baja', gestionarActivos, postBajaActivo);
router.post('/contabilidad/activos/depreciacion', gestionarActivos, postDepreciacion);

export default router;
