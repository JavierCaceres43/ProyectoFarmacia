import { Router } from 'express';
import {
  getProveedores,
  postProveedor,
  putProveedor,
  postDeshabilitarProveedor,
  postHabilitarProveedor,
} from './proveedores-clientes.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

router.get(
  '/proveedores-clientes/proveedores',
  requirePermission('PROVEEDORES_GESTIONAR', 'COMPRAS_CONSULTAR'),
  getProveedores,
);
router.post(
  '/proveedores-clientes/proveedores',
  requirePermission('PROVEEDORES_GESTIONAR'),
  postProveedor,
);
router.put(
  '/proveedores-clientes/proveedores/:id',
  requirePermission('PROVEEDORES_GESTIONAR'),
  putProveedor,
);
router.post(
  '/proveedores-clientes/proveedores/:id/deshabilitar',
  requirePermission('PROVEEDORES_GESTIONAR'),
  postDeshabilitarProveedor,
);
router.post(
  '/proveedores-clientes/proveedores/:id/habilitar',
  requirePermission('PROVEEDORES_GESTIONAR'),
  postHabilitarProveedor,
);

export default router;
