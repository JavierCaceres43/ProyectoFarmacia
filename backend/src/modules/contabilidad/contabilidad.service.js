import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

// mssql interpreta 'AAAA-MM-DD' como UTC y, con useUTC:false, SQL recibe el día anterior.
// Al mediodía local el día es estable en cualquier zona horaria.
function fechaSQL(valor) {
  return valor ? new Date(`${valor}T12:00:00`) : null;
}

export async function listarCuentas(soloActivas, user) {
  const recordsets = await callProc('usp_CuentaContable_Listar', {
    solo_activas: [sql.Bit, soloActivas ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function libroDiario(desde, hasta, user) {
  const recordsets = await callProc('usp_Reporte_LibroDiario', {
    desde: [sql.Date, fechaSQL(desde)],
    hasta: [sql.Date, fechaSQL(hasta)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function libroMayor(idCuenta, desde, hasta, user) {
  const recordsets = await callProc('usp_Reporte_Mayor', {
    id_cuenta: [sql.Int, idCuenta],
    desde: [sql.Date, fechaSQL(desde)],
    hasta: [sql.Date, fechaSQL(hasta)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function balanceComprobacion(desde, hasta, user) {
  const recordsets = await callProc('usp_Reporte_BalanceComprobacion', {
    desde: [sql.Date, fechaSQL(desde)],
    hasta: [sql.Date, fechaSQL(hasta)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarActivos(soloEnUso, user) {
  const recordsets = await callProc('usp_ActivoFijo_Listar', {
    solo_en_uso: [sql.Bit, soloEnUso ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarActivo(datos, user) {
  const recordsets = await callProc('usp_ActivoFijo_Registrar', {
    descripcion: [sql.NVarChar(150), datos.descripcion],
    costo: [sql.Decimal(14, 2), datos.costo],
    fecha_adquisicion: [sql.Date, fechaSQL(datos.fechaAdquisicion)],
    vida_util_meses: [sql.Int, datos.vidaUtilMeses],
    id_detalle_compra: [sql.Int, datos.idDetalleCompra],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function darDeBajaActivo(id, motivo, user) {
  await callProc('usp_ActivoFijo_DarDeBaja', {
    id_activo: [sql.Int, id],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function calcularDepreciacion(anio, mes, user) {
  await callProc('usp_ActivoFijo_CalcularDepreciacion', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}
