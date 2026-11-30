import { Router } from 'express';
import {
  getCompras,
  getCompra,
  postCompra,
  postDestino,
  postCosto,
  postDistribucion,
  postPagoCosto,
  postRecepcion,
  postConfirmarRecepcion,
  postPago,
  postDevolucion,
  postGasto,
  getMediosPago,
  getCajaAbierta,
  getProducto,
  getLotes,
} from './compras.controller.js';
import { requirePermission } from '../../middlewares/session.js';

const router = Router();

const verCompras = requirePermission('COMPRAS_CONSULTAR');
const registrarCompra = requirePermission('COMPRAS_REGISTRAR');
const pagarCompra = requirePermission('COMPRAS_PAGAR');
const recibirCompra = requirePermission('RECEPCION_REGISTRAR');
const registrarGasto = requirePermission('GASTOS_REGISTRAR');
const consultarAuxiliares = requirePermission(
  'COMPRAS_CONSULTAR',
  'COMPRAS_REGISTRAR',
  'COMPRAS_PAGAR',
  'RECEPCION_REGISTRAR',
  'GASTOS_REGISTRAR',
);

// Rutas estáticas primero: /compras/:id capturaría "medios-pago", "costos", etc.
router.get('/compras/medios-pago', consultarAuxiliares, getMediosPago);
router.get('/compras/caja-abierta', consultarAuxiliares, getCajaAbierta);
router.get('/compras/productos/:id', consultarAuxiliares, getProducto);
router.get('/compras/lotes/:idProducto', consultarAuxiliares, getLotes);

router.post('/compras/gastos', registrarGasto, postGasto);
router.post('/compras/costos/:id/distribuir', registrarCompra, postDistribucion);
router.post('/compras/costos/:id/pagos', pagarCompra, postPagoCosto);
router.post('/compras/recepciones/:id/confirmar', recibirCompra, postConfirmarRecepcion);

router.get('/compras', verCompras, getCompras);
router.post('/compras', registrarCompra, postCompra);
router.get('/compras/:id', verCompras, getCompra);

router.post('/compras/:id/detalle/:idDetalle/destino', registrarCompra, postDestino);
router.post('/compras/:id/costos', registrarCompra, postCosto);
router.post('/compras/:id/recepciones', recibirCompra, postRecepcion);
router.post('/compras/:id/pagos', pagarCompra, postPago);
router.post('/compras/:id/devoluciones', registrarCompra, postDevolucion);

export default router;
