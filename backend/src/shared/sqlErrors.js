// Traduce errores de SQL Server (THROW 5000x) a respuestas HTTP.
export function translateSqlError(err) {
  const number = err?.number ?? err?.code;
  const message = err?.message || 'Error de base de datos';

  // Errores de negocio lanzados con THROW 50001..50005
  if (number === 50003) {
    return { status: 403, message }; // sin permiso
  }
  if (number === 50001 || number === 50002 || number === 50004 || number === 50005) {
    return { status: 400, message }; // validacion de negocio
  }

  // Errores de conexion / timeout
  if (
    /ECONNREFUSED|ETIMEDOUT|ENOTFOUND|ConnectionError|Login failed/i.test(message) ||
    number === 'ESOCKET' || number === 'ETIMEOUT'
  ) {
    return { status: 503, message: 'No se pudo conectar a la base de datos' };
  }

  return { status: 500, message: 'Error interno del servidor' };
}
