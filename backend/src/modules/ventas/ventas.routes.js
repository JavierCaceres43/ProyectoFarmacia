import { Router } from 'express';
import {
  getComprobante,
  getCuentasPorCobrar,
  getVentas,
  postAnular,
  postCobro,
  postCobroCuenta,
  postDevolucion,
  postRevertirCobro,
  postVenta,
} from './ventas.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verVentas = requirePermission('VENTAS_CONSULTAR');
const registrarVenta = requirePermission('VENTAS_REGISTRAR');
const anularVenta = requirePermission('VENTAS_ANULAR');
const devolverVenta = requirePermission('VENTAS_DEVOLVER');
const gestionarCredito = requirePermission('CREDITO_GESTIONAR');

router.get('/ventas', verVentas, getVentas);
router.get('/ventas/:id/comprobante', verVentas, getComprobante);
router.post('/ventas', registrarVenta, postVenta);
router.post('/ventas/:id/anular', anularVenta, postAnular);
router.post('/ventas/:id/devoluciones', devolverVenta, postDevolucion);
router.post('/ventas/cobros', registrarVenta, postCobro);
router.post('/ventas/cobros/:id/revertir', registrarVenta, postRevertirCobro);

router.get('/ventas/cuentas-por-cobrar', gestionarCredito, getCuentasPorCobrar);
router.post('/ventas/cuentas-por-cobrar/cobros', gestionarCredito, postCobroCuenta);

export default router;