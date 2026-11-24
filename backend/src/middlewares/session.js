import { env } from '../config/env.js';
import { sql } from '../config/db.js';
import { callProc } from '../shared/callProc.js';
import { HttpError } from '../shared/HttpError.js';
import { clearSessionCookie, verifySession } from '../shared/session.js';

const rutasPublicas = new Set([
  '/api/health',
  '/api/health/database',
  '/api/auth/login',
  '/api/auth/logout',
]);

const rutasCambioClave = new Set([
  '/api/auth/session',
  '/api/auth/cambiar-contrasena',
  '/api/auth/logout',
]);

async function autenticar(req, res) {
  const ruta = req.path.replace(/\/+$/, '');
  if (req.method === 'OPTIONS' || rutasPublicas.has(ruta)) return;

  const token = req.cookies?.[env.sessionCookieName];
  if (!token) {
    clearSessionCookie(res);
    throw new HttpError(401, 'No hay una sesión activa.', 'SESSION_REQUIRED');
  }

  let sesion;
  try {
    sesion = verifySession(token);
  } catch {
    clearSessionCookie(res);
    throw new HttpError(401, 'La sesión venció. Inicie sesión nuevamente.', 'SESSION_EXPIRED');
  }

  try {
    const recordsets = await callProc('usp_Usuario_ListarPermisos', {
      id_usuario_consulta: [sql.Int, Number(sesion.sub)],
    });
    req.user = {
      id_usuario: Number(sesion.sub),
      usuario: sesion.usuario,
      nombre: sesion.nombre,
      rol: sesion.rol,
      id_rol: sesion.id_rol,
      debe_cambiar_clave: sesion.dcv === 1,
      permisos: (recordsets?.[0] || []).map((fila) => fila.permiso || fila.nombre).filter(Boolean),
    };
  } catch (err) {
    if (err?.number === 50003) {
      clearSessionCookie(res);
      throw new HttpError(401, 'La sesión ya no está autorizada.', 'SESSION_REVOKED');
    }
    throw err;
  }

  if (req.user.debe_cambiar_clave && !rutasCambioClave.has(ruta)) {
    throw new HttpError(403, 'Debe cambiar su contraseña antes de continuar.', 'PASSWORD_CHANGE_REQUIRED');
  }
}

export function sessionMiddleware(req, res, next) {
  autenticar(req, res).then(() => next()).catch(next);
}

export function requirePermission(...permisos) {
  return (req, res, next) => {
    if (!req.user) return next(new HttpError(401, 'No hay una sesión activa.', 'SESSION_REQUIRED'));
    if (!permisos.some((permiso) => req.user.permisos.includes(permiso))) {
      return next(new HttpError(403, 'No tiene permiso para realizar esta acción.', 'FORBIDDEN'));
    }
    next();
  };
}
