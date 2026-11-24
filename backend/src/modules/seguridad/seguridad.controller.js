import {
  actualizarPerfil,
  asignarPermisosRol,
  cambiarEstadoUsuario,
  consultarPermisosRol,
  listarPermisos,
  listarRoles,
  listarUsuarios,
  modificarUsuario,
  obtenerPerfil,
  registrarRol,
  registrarUsuario,
  restablecerContrasena,
} from './seguridad.service.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

export async function getPerfil(req, res, next) {
  try { responder(res, await obtenerPerfil(req.user)); } catch (err) { next(err); }
}

export async function putPerfil(req, res, next) {
  try { responder(res, await actualizarPerfil(req.user, req.body?.nombre)); } catch (err) { next(err); }
}

export async function getUsuarios(req, res, next) {
  try { responder(res, await listarUsuarios(req.user, req.query.estado)); } catch (err) { next(err); }
}

export async function postUsuario(req, res, next) {
  try { responder(res, await registrarUsuario(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function putUsuario(req, res, next) {
  try { responder(res, await modificarUsuario(req.user, req.params.id, req.body || {})); } catch (err) { next(err); }
}

export async function postHabilitarUsuario(req, res, next) {
  try { responder(res, await cambiarEstadoUsuario(req.user, req.params.id, true)); } catch (err) { next(err); }
}

export async function postDeshabilitarUsuario(req, res, next) {
  try { responder(res, await cambiarEstadoUsuario(req.user, req.params.id, false)); } catch (err) { next(err); }
}

export async function postRestablecerContrasena(req, res, next) {
  try { responder(res, await restablecerContrasena(req.user, req.params.id, req.body || {})); } catch (err) { next(err); }
}

export async function getRoles(req, res, next) {
  try { responder(res, await listarRoles(req.user)); } catch (err) { next(err); }
}

export async function postRol(req, res, next) {
  try { responder(res, await registrarRol(req.user, req.body || {})); } catch (err) { next(err); }
}

export async function getPermisos(req, res, next) {
  try { responder(res, await listarPermisos(req.user)); } catch (err) { next(err); }
}

export async function getPermisosRol(req, res, next) {
  try { responder(res, await consultarPermisosRol(req.user, req.params.id)); } catch (err) { next(err); }
}

export async function putPermisosRol(req, res, next) {
  try { responder(res, await asignarPermisosRol(req.user, req.params.id, req.body || {})); } catch (err) { next(err); }
}
