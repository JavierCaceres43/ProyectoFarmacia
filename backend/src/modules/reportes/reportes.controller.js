import {
  antiguedadCobrar,
  cierresCaja,
  comparativoVentas,
  gastosPeriodo,
  reporteCompras,
  reporteInventario,
  reporteVentas,
  utilidadProducto,
  ultimosMovimientos,
  ventasCategoria,
  ventasCliente,
  ventasVendedor,
} from './reportes.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getReporteVentas(req, res, next) {
  try { responder(res, await reporteVentas(req.user, req.query)); } catch (err) { next(err); }
}

export async function getReporteCompras(req, res, next) {
  try { responder(res, await reporteCompras(req.user, req.query)); } catch (err) { next(err); }
}

export async function getReporteInventario(req, res, next) {
  try { responder(res, await reporteInventario(req.user, req.query)); } catch (err) { next(err); }
}

export async function getAntiguedadCobrar(req, res, next) {
  try { responder(res, await antiguedadCobrar(req.user, req.query)); } catch (err) { next(err); }
}

export async function getUtilidadProducto(req, res, next) {
  try { responder(res, await utilidadProducto(req.user, req.query)); } catch (err) { next(err); }
}

export async function getVentasCliente(req, res, next) {
  try { responder(res, await ventasCliente(req.user, req.query)); } catch (err) { next(err); }
}

export async function getGastosPeriodo(req, res, next) {
  try { responder(res, await gastosPeriodo(req.user, req.query)); } catch (err) { next(err); }
}

export async function getCierresCaja(req, res, next) {
  try { responder(res, await cierresCaja(req.user, req.query)); } catch (err) { next(err); }
}

export async function getVentasCategoria(req, res, next) {
  try { responder(res, await ventasCategoria(req.user, req.query)); } catch (err) { next(err); }
}

export async function getVentasVendedor(req, res, next) {
  try { responder(res, await ventasVendedor(req.user, req.query)); } catch (err) { next(err); }
}

export async function getUltimosMovimientos(req, res, next) {
  try { responder(res, await ultimosMovimientos(req.user, req.query)); } catch (err) { next(err); }
}

export async function getComparativoVentas(req, res, next) {
  try { responder(res, await comparativoVentas(req.user, req.query)); } catch (err) { next(err); }
}