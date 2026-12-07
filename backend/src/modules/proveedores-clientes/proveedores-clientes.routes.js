import { Router } from 'express';
import {
  getClientes,
  postCliente,
  putCliente,
  postDeshabilitarCliente,
  postHabilitarCliente,
  getProveedores,
  postProveedor,
  putProveedor,
  postDeshabilitarProveedor,
  postHabilitarProveedor,
  getSaldoProveedor,
  getSaldoCliente,
  getPreciosProveedor,
  postPrecioProveedor,
  getProductosPrecio,
} from './proveedores-clientes.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

// ---------- Proveedores ----------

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

// ---------- Clientes ----------

router.get(
  '/proveedores-clientes/clientes',
  requirePermission('CLIENTES_GESTIONAR', 'VENTAS_REGISTRAR'),
  getClientes,
);
router.post(
  '/proveedores-clientes/clientes',
  requirePermission('CLIENTES_GESTIONAR'),
  postCliente,
);
router.put(
  '/proveedores-clientes/clientes/:id',
  requirePermission('CLIENTES_GESTIONAR'),
  putCliente,
);
router.post(
  '/proveedores-clientes/clientes/:id/deshabilitar',
  requirePermission('CLIENTES_GESTIONAR'),
  postDeshabilitarCliente,
);
router.post(
  '/proveedores-clientes/clientes/:id/habilitar',
  requirePermission('CLIENTES_GESTIONAR'),
  postHabilitarCliente,
);

// ---------- Precios por proveedor ----------

router.get(
  '/proveedores-clientes/precios-proveedor',
  requirePermission('PROVEEDORES_GESTIONAR', 'COMPRAS_CONSULTAR'),
  getPreciosProveedor,
);
router.post(
  '/proveedores-clientes/precios-proveedor',
  requirePermission('PROVEEDORES_GESTIONAR'),
  postPrecioProveedor,
);
router.get(
  '/proveedores-clientes/productos',
  requirePermission('PROVEEDORES_GESTIONAR'),
  getProductosPrecio,
);

// ---------- Saldos ----------

router.get(
  '/proveedores-clientes/proveedores/:id/saldo',
  requirePermission('PROVEEDORES_GESTIONAR', 'COMPRAS_CONSULTAR'),
  getSaldoProveedor,
);
router.get(
  '/proveedores-clientes/clientes/:id/saldo',
  requirePermission('CLIENTES_GESTIONAR', 'VENTAS_REGISTRAR'),
  getSaldoCliente,
);

export default router;
