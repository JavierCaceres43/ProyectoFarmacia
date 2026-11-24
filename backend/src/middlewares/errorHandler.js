import { translateSqlError } from '../shared/sqlErrors.js';

export function errorHandler(err, req, res, next) {
  const { status, codigo, message } = translateSqlError(err);
  if (status >= 500) console.error('[error]', err);
  res.status(status).json({ ok: false, error: { codigo, mensaje: message } });
}

export function notFound(req, res) {
  res.status(404).json({ ok: false, error: 'Ruta no encontrada' });
}
