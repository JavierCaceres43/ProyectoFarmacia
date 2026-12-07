import {
  anularVenta,
  cancelarVenta,
  consultarVentas,
  confirmarVenta,
  listarCuentasPorCobrar,
  listarDetalleVenta,
  listarPresentaciones,
  listarSaldosFavor,
  obtenerComprobante,
  registrarCobro,
  registrarCobroCuenta,
  registrarDevolucion,
  registrarVenta,
  revertirCobro,
} from './ventas.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getVentas(req, res, next) {
  try { responder(res, await consultarVentas(req.user, req.query)); } catch (err) { next(err); }
}

export async function getComprobante(req, res, next) {
  try { responder(res, await obtenerComprobante(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function getDetalleVenta(req, res, next) {
  try { responder(res, await listarDetalleVenta(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function postVenta(req, res, next) {
  try { responder(res, await registrarVenta(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function postConfirmar(req, res, next) {
  try { responder(res, await confirmarVenta(req.user, { ...req.body, id_venta: req.params.id })); } catch (err) { next(err); }
}

export async function postCancelar(req, res, next) {
  try { responder(res, await cancelarVenta(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function postAnular(req, res, next) {
  try { responder(res, await anularVenta(req.user, { ...req.body, id_venta: req.params.id })); } catch (err) { next(err); }
}

export async function getPresentaciones(req, res, next) {
  try { responder(res, await listarPresentaciones(req.user, req.query.id_producto)); } catch (err) { next(err); }
}

export async function getSaldosFavor(req, res, next) {
  try { responder(res, await listarSaldosFavor(req.user, req.query.id_cliente)); } catch (err) { next(err); }
}

export async function postCobro(req, res, next) {
  try { responder(res, await registrarCobro(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function postRevertirCobro(req, res, next) {
  try { responder(res, await revertirCobro(req.user, req.params.id, req.body?.motivo)); } catch (err) { next(err); }
}

export async function postDevolucion(req, res, next) {
  try { responder(res, await registrarDevolucion(req.user, { ...req.body, id_venta: req.params.id })); } catch (err) { next(err); }
}

export async function getCuentasPorCobrar(req, res, next) {
  try { responder(res, await listarCuentasPorCobrar(req.user, req.query)); } catch (err) { next(err); }
}

export async function postCobroCuenta(req, res, next) {
  try { responder(res, await registrarCobroCuenta(req.user, req.body || {})); } catch (err) { next(err); }
}
