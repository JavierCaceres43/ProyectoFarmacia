import { Router } from 'express';
import {
  getComprobante,
  getCuentasPorCobrar,
  getDetalleVenta,
  getPresentaciones,
  getSaldosFavor,
  getVentas,
  postAnular,
  postCancelar,
  postCobro,
  postCobroCuenta,
  postConfirmar,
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
const operarVentas = requirePermission('VENTAS_REGISTRAR', 'VENTAS_ANULAR');

router.get('/ventas', verVentas, getVentas);
router.get('/ventas/:id/comprobante', verVentas, getComprobante);
router.get('/ventas/:id/detalle', verVentas, getDetalleVenta);
router.post('/ventas', registrarVenta, postVenta);
router.post('/ventas/:id/confirmar', registrarVenta, postConfirmar);
router.post('/ventas/:id/cancelar', registrarVenta, postCancelar);
router.post('/ventas/:id/anular', anularVenta, postAnular);
router.post('/ventas/:id/devoluciones', devolverVenta, postDevolucion);
router.post('/ventas/cobros', operarVentas, postCobro);
router.post('/ventas/cobros/:id/revertir', operarVentas, postRevertirCobro);

router.get('/ventas/presentaciones', operarVentas, getPresentaciones);
router.get('/ventas/saldos-favor', operarVentas, getSaldosFavor);
router.get('/ventas/cuentas-por-cobrar', gestionarCredito, getCuentasPorCobrar);
router.post('/ventas/cuentas-por-cobrar/cobros', gestionarCredito, postCobroCuenta);

export default router;
