import { env } from '../../config/env.js';
import { clearSessionCookie, setSessionCookie, signSession } from '../../shared/session.js';
import { cambiarContrasena, cerrarSesion, login, obtenerSesion } from './auth.service.js';

function responderSesion(res, datos) {
  const token = signSession(datos.usuario, datos.minutos_inactividad);
  setSessionCookie(res, token, datos.minutos_inactividad);
  res.json({ ok: true, data: datos });
}

export async function postLogin(req, res, next) {
  try {
    const datos = await login(req.body || {});
    responderSesion(res, datos);
  } catch (err) {
    next(err);
  }
}

export async function getSesion(req, res, next) {
  try {
    const datos = await obtenerSesion(req.user);
    responderSesion(res, datos);
  } catch (err) {
    next(err);
  }
}

export async function postCambiarContrasena(req, res, next) {
  try {
    const datos = await cambiarContrasena(req.user, req.body || {});
    responderSesion(res, datos);
  } catch (err) {
    next(err);
  }
}

export async function postLogout(req, res) {
  try {
    await cerrarSesion(req.cookies?.[env.sessionCookieName]);
  } catch (err) {
    console.error('[auth] No se pudo registrar el cierre de sesión:', err?.message || err);
  } finally {
    clearSessionCookie(res);
  }
  res.json({ ok: true });
}
