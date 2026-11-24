import {
  consultarFiltrosHistorial,
  consultarHistorial,
  generarRespaldo,
  listarParametros,
  modificarParametro,
  obtenerConfiguracionRespaldo,
} from './administracion.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getHistorial(req, res, next) {
  try { responder(res, await consultarHistorial(req.user, req.query)); } catch (err) { next(err); }
}

export async function getFiltrosHistorial(req, res, next) {
  try { responder(res, await consultarFiltrosHistorial(req.user)); } catch (err) { next(err); }
}

export async function getParametros(req, res, next) {
  try { responder(res, await listarParametros(req.user)); } catch (err) { next(err); }
}

export async function putParametro(req, res, next) {
  try { responder(res, await modificarParametro(req.user, req.params.clave, req.body?.valor)); } catch (err) { next(err); }
}

export async function getConfiguracionRespaldo(req, res, next) {
  try { responder(res, await obtenerConfiguracionRespaldo(req.user)); } catch (err) { next(err); }
}

export async function postRespaldo(req, res, next) {
  try { responder(res, await generarRespaldo(req.user)); } catch (err) { next(err); }
}
