import {
  activarModelo,
  bloquearCuenta,
  cerrarPeriodo,
  configurarModelo,
  consultarAsientos,
  listarActivos,
  listarCuentas,
  listarModelos,
  listarPeriodos,
  registrarAjuste,
  registrarCuenta,
  reabrirPeriodo,
  reporteBalanceComprobacion,
  reporteLibroDiario,
  reporteMayor,
  revertirAsiento,
} from './contabilidad.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getCuentas(req, res, next) {
  try { responder(res, await listarCuentas(req.user, req.query.solo_activas !== 'false')); } catch (err) { next(err); }
}

export async function postCuenta(req, res, next) {
  try { responder(res, await registrarCuenta(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function postBloquearCuenta(req, res, next) {
  try { responder(res, await bloquearCuenta(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function getModelos(req, res, next) {
  try { responder(res, await listarModelos(req.user, req.query.tipo_operacion)); } catch (err) { next(err); }
}

export async function postConfigurarModelo(req, res, next) {
  try { responder(res, await configurarModelo(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function postActivarModelo(req, res, next) {
  try { responder(res, await activarModelo(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function getPeriodos(req, res, next) {
  try { responder(res, await listarPeriodos(req.user, req.query.anio)); } catch (err) { next(err); }
}

export async function postCerrarPeriodo(req, res, next) {
  try { responder(res, await cerrarPeriodo(req.user, req.body?.anio, req.body?.mes)); } catch (err) { next(err); }
}

export async function postReabrirPeriodo(req, res, next) {
  try { responder(res, await reabrirPeriodo(req.user, req.body?.anio, req.body?.mes, req.body?.motivo)); } catch (err) { next(err); }
}

export async function getAsientos(req, res, next) {
  try { responder(res, await consultarAsientos(req.user, req.query)); } catch (err) { next(err); }
}

export async function postAjuste(req, res, next) {
  try { responder(res, await registrarAjuste(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function postRevertirAsiento(req, res, next) {
  try { responder(res, await revertirAsiento(req.user, req.params.id, req.body?.motivo)); } catch (err) { next(err); }
}

export async function getActivos(req, res, next) {
  try { responder(res, await listarActivos(req.user, req.query.solo_en_uso !== 'false')); } catch (err) { next(err); }
}

export async function getLibroDiario(req, res, next) {
  try { responder(res, await reporteLibroDiario(req.user, req.query)); } catch (err) { next(err); }
}

export async function getLibroMayor(req, res, next) {
  try { responder(res, await reporteMayor(req.user, req.query)); } catch (err) { next(err); }
}

export async function getBalance(req, res, next) {
  try { responder(res, await reporteBalanceComprobacion(req.user, req.query)); } catch (err) { next(err); }
}