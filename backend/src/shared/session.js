import { randomBytes } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';

let developmentSecret = null;

function getSecret() {
  if (env.sessionSecret) return env.sessionSecret;
  if (!developmentSecret) developmentSecret = randomBytes(32).toString('hex');
  return developmentSecret;
}

export function signSession(usuario, minutos) {
  return jwt.sign(
    {
      sub: String(usuario.id_usuario),
      usuario: usuario.usuario,
      nombre: usuario.nombre,
      rol: usuario.rol,
      id_rol: usuario.id_rol,
      dcv: usuario.debe_cambiar_clave ? 1 : 0,
    },
    getSecret(),
    { algorithm: 'HS256', expiresIn: Math.max(1, minutos) * 60, issuer: 'farmacia-maman', audience: 'farmacia-web' },
  );
}

export function verifySession(token) {
  return jwt.verify(token, getSecret(), { algorithms: ['HS256'], issuer: 'farmacia-maman', audience: 'farmacia-web' });
}

export function sessionCookieOptions(minutos) {
  return {
    httpOnly: true,
    sameSite: 'lax',
    secure: env.nodeEnv === 'production',
    path: '/',
    maxAge: Math.max(1, minutos) * 60 * 1000,
  };
}

export function setSessionCookie(res, token, minutos) {
  res.cookie(env.sessionCookieName, token, sessionCookieOptions(minutos));
}

export function clearSessionCookie(res) {
  res.clearCookie(env.sessionCookieName, {
    httpOnly: true,
    sameSite: 'lax',
    secure: env.nodeEnv === 'production',
    path: '/',
  });
}
