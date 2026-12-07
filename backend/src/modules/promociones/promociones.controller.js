import {
  activarCampana,
  asignarAlcance,
  asignarProductos,
  configurarDescuento,
  desactivarPromocion,
  finalizarCampana,
  historialPromociones,
  listarCampanas,
  listarPromociones,
  listarPromocionesVigentes,
  modificarCampana,
  modificarPromocion,
  registrarCampana,
  registrarPromocion,
  reporteDescuentos,
  simularPromocion,
} from './promociones.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getCampanas(req, res, next) {
  try { responder(res, await listarCampanas(req.user, req.query)); } catch (err) { next(err); }
}

export async function postCampana(req, res, next) {
  try { responder(res, await registrarCampana(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function putCampana(req, res, next) {
  try { responder(res, await modificarCampana(req.user, req.params.id, req.body || {})); } catch (err) { next(err); }
}

export async function postActivarCampana(req, res, next) {
  try { responder(res, await activarCampana(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function postFinalizarCampana(req, res, next) {
  try { responder(res, await finalizarCampana(req.user, req.params.id, req.body?.desactivar, req.body?.motivo)); } catch (err) { next(err); }
}

export async function postPromocion(req, res, next) {
  try { responder(res, await registrarPromocion(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function putPromocion(req, res, next) {
  try { responder(res, await modificarPromocion(req.user, req.params.id, req.body?.nombre)); } catch (err) { next(err); }
}

export async function putConfigurarDescuento(req, res, next) {
  try { responder(res, await configurarDescuento(req.user, { ...req.body, id_promocion: req.params.id })); } catch (err) { next(err); }
}

export async function postAsignarProductos(req, res, next) {
  try { responder(res, await asignarProductos(req.user, req.params.id, req.body?.productos)); } catch (err) { next(err); }
}

export async function postAsignarAlcance(req, res, next) {
  const alcances = Array.isArray(req.body) ? req.body : req.body?.alcances;
  try { responder(res, await asignarAlcance(req.user, req.params.id, alcances)); } catch (err) { next(err); }
}

export async function postDesactivarPromocion(req, res, next) {
  try { responder(res, await desactivarPromocion(req.user, req.params.id, req.body?.motivo)); } catch (err) { next(err); }
}

export async function getSimulacion(req, res, next) {
  try { responder(res, await simularPromocion(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function getPromociones(req, res, next) {
  try { responder(res, await listarPromociones(req.user, req.query)); } catch (err) { next(err); }
}

export async function getPromocionesVigentes(req, res, next) {
  try { responder(res, await listarPromocionesVigentes(req.user, req.query)); } catch (err) { next(err); }
}

export async function getHistorial(req, res, next) {
  try { responder(res, await historialPromociones(req.user, req.query)); } catch (err) { next(err); }
}

export async function getReporteDescuentos(req, res, next) {
  try { responder(res, await reporteDescuentos(req.user, req.query)); } catch (err) { next(err); }
}