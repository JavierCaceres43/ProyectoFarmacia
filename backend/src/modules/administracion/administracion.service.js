import { getProcessPool, sql } from '../../config/db.js';
import { callProc, firstRecord, firstRecordset } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';

function entero(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const numero = Number(valor);
  if (!Number.isInteger(numero) || numero <= 0 || numero > 2147483647) {
    throw new HttpError(422, `${nombre} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  return numero;
}

function fecha(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const fechaValida = new Date(valor);
  if (Number.isNaN(fechaValida.getTime())) {
    throw new HttpError(422, `${nombre} no es una fecha válida.`, 'VALIDATION_ERROR');
  }
  return fechaValida;
}

export async function consultarHistorial(user, filtros) {
  const desde = fecha(filtros.desde, 'La fecha inicial');
  const hasta = fecha(filtros.hasta, 'La fecha final');
  if (desde && hasta && hasta <= desde) {
    throw new HttpError(422, 'La fecha final debe ser posterior a la fecha inicial.', 'VALIDATION_ERROR');
  }
  const modulo = filtros.modulo || null;
  if (modulo !== null && (typeof modulo !== 'string' || modulo.length > 40)) {
    throw new HttpError(422, 'El módulo debe tener hasta 40 caracteres.', 'VALIDATION_ERROR');
  }

  const [recordsets] = await callProc('usp_Historial_Consultar', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
    desde: [sql.DateTime2, desde],
    hasta: [sql.DateTime2, hasta],
    id_usuario: [sql.Int, entero(filtros.id_usuario, 'El usuario')],
    modulo: [sql.NVarChar(40), modulo],
  }, { user });
  return firstRecordset(recordsets);
}

export async function consultarFiltrosHistorial(user) {
  const [recordsets] = await callProc('usp_Historial_ConsultarFiltros', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarParametros(user) {
  const [recordsets] = await callProc('usp_Parametro_Listar', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function modificarParametro(user, clave, valor) {
  if (typeof clave !== 'string' || !clave.trim() || clave.length > 50) {
    throw new HttpError(422, 'La clave del parámetro no es válida.', 'VALIDATION_ERROR');
  }
  if (typeof valor !== 'string' || !valor.trim() || valor.length > 200) {
    throw new HttpError(422, 'El valor es obligatorio y debe tener hasta 200 caracteres.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Parametro_Modificar', {
    clave: [sql.NVarChar(50), clave],
    valor: [sql.NVarChar(200), valor],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function obtenerConfiguracionRespaldo(user) {
  const [recordsets] = await callProc('usp_Respaldo_ObtenerConfiguracion', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function generarRespaldo(user) {
  const configuracion = await obtenerConfiguracionRespaldo(user);
  const pool = await getProcessPool();
  const [recordsets] = await callProc('usp_Respaldo_Generar', {
    carpeta: [sql.NVarChar(260), configuracion.carpeta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { pool, user });
  return firstRecord(recordsets);
}
