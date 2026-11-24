function erroresAnidados(err) {
  if (!err || typeof err !== 'object') return [];
  return [err, ...(err.precedingErrors || []).flatMap(erroresAnidados), ...erroresAnidados(err.originalError)];
}

export function translateSqlError(err) {
  if (err instanceof Error && Number.isInteger(err.status)) {
    return { status: err.status, codigo: err.codigo ?? null, message: err.message };
  }

  const errores = erroresAnidados(err);
  const errorSql = errores.find((error) => [50001, 50002, 50003, 50004, 50005].includes(Number(error?.number)))
    || errores.find((error) => Number.isInteger(error?.number));
  const number = errorSql?.number ?? err?.code;
  const message = errorSql?.message || err?.message || 'Error de base de datos';

  if (number === 50003) {
    return { status: 403, codigo: number, message };
  }
  if (number === 50001) {
    return { status: 422, codigo: number, message };
  }
  if (number === 50002 || number === 50004 || number === 50005) {
    return { status: 409, codigo: number, message };
  }

  if (
    /ECONNREFUSED|ETIMEDOUT|ENOTFOUND|ConnectionError|Login failed/i.test(message) ||
    number === 'ESOCKET' || number === 'ETIMEOUT'
  ) {
    return { status: 503, codigo: null, message: 'No se pudo conectar a la base de datos' };
  }

  return { status: 500, codigo: null, message: 'Error interno del servidor' };
}
