import { Router } from 'express';
import {
  getCampanas,
  getHistorial,
  getPromociones,
  getPromocionesVigentes,
  getReporteDescuentos,
  getSimulacion,
  postActivarCampana,
  postAsignarAlcance,
  postAsignarProductos,
  postCampana,
  postDesactivarPromocion,
  postFinalizarCampana,
  postPromocion,
  putCampana,
  putConfigurarDescuento,
  putPromocion,
} from './promociones.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const gestionarPromociones = requirePermission('PROMOCIONES_GESTIONAR');
const verReportes = requirePermission('REPORTES_VER');

router.get('/promociones/campanas', gestionarPromociones, getCampanas);
router.post('/promociones/campanas', gestionarPromociones, postCampana);
router.put('/promociones/campanas/:id', gestionarPromociones, putCampana);
router.post('/promociones/campanas/:id/activar', gestionarPromociones, postActivarCampana);
router.post('/promociones/campanas/:id/finalizar', gestionarPromociones, postFinalizarCampana);

router.post('/promociones', gestionarPromociones, postPromocion);
router.put('/promociones/:id', gestionarPromociones, putPromocion);
router.put('/promociones/:id/descuento', gestionarPromociones, putConfigurarDescuento);
router.post('/promociones/:id/productos', gestionarPromociones, postAsignarProductos);
router.post('/promociones/:id/alcances', gestionarPromociones, postAsignarAlcance);
router.post('/promociones/:id/desactivar', gestionarPromociones, postDesactivarPromocion);

router.get('/promociones/:id/simulacion', gestionarPromociones, getSimulacion);
router.get('/promociones', gestionarPromociones, getPromociones);
router.get('/promociones/vigentes', requirePermission('PRODUCTOS_CONSULTAR', 'PROMOCIONES_GESTIONAR'), getPromocionesVigentes);
router.get('/promociones/historial', gestionarPromociones, getHistorial);
router.get('/promociones/reporte-descuentos', verReportes, getReporteDescuentos);

export default router;