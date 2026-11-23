import { translateSqlError } from '../shared/sqlErrors.js';

export function errorHandler(err, req, res, next) {
  const { status, message } = translateSqlError(err);
  if (status >= 500) console.error('[error]', err);
  res.status(status).json({ ok: false, error: message });
}

export function notFound(req, res) {
  res.status(404).json({ ok: false, error: 'Ruta no encontrada' });
}
