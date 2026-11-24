import { Router } from 'express';
import { requirePermission } from '../../middlewares/session.js';
import {
  getConfiguracionRespaldo,
  getFiltrosHistorial,
  getHistorial,
  getParametros,
  postRespaldo,
  putParametro,
} from './administracion.controller.js';

const router = Router();
const verHistorial = requirePermission('HISTORIAL_VER');
const gestionarParametros = requirePermission('PARAMETROS_GESTIONAR');
const generarRespaldoPermiso = requirePermission('RESPALDO_GENERAR');

router.get('/administracion/historial', verHistorial, getHistorial);
router.get('/administracion/historial/filtros', verHistorial, getFiltrosHistorial);
router.get('/administracion/parametros', gestionarParametros, getParametros);
router.put('/administracion/parametros/:clave', gestionarParametros, putParametro);
router.get('/administracion/respaldos/configuracion', generarRespaldoPermiso, getConfiguracionRespaldo);
router.post('/administracion/respaldos', generarRespaldoPermiso, postRespaldo);

export default router;
