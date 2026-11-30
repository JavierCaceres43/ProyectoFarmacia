import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

// mssql interpreta 'AAAA-MM-DD' como UTC y, con useUTC:false, SQL recibe el día anterior.
// Al mediodía local el día es estable en cualquier zona horaria.
function fechaSQL(valor) {
  return valor ? new Date(`${valor}T12:00:00`) : null;
}

function recordset(recordsets, indice) {
  const filas = recordsets?.[indice];
  return Array.isArray(filas) ? filas : [];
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

export async function registrarCuenta(datos, user) {
  const recordsets = await callProc('usp_CuentaContable_Registrar', {
    codigo: [sql.NVarChar(20), datos.codigo],
    nombre: [sql.NVarChar(100), datos.nombre],
    tipo: [sql.NVarChar(12), datos.tipo],
    naturaleza: [sql.NVarChar(10), datos.naturaleza],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function bloquearCuenta(id, user) {
  await callProc('usp_CuentaContable_Bloquear', {
    id_cuenta: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function listarModelos(tipoOperacion, user) {
  const recordsets = await callProc('usp_ModeloContable_Listar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function configurarModelo({ tipoOperacion, lineas }, user) {
  const recordsets = await callProc('usp_ModeloContable_Configurar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion],
    lineas: [sql.NVarChar(sql.MAX), JSON.stringify(lineas)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function activarModelo(id, user) {
  await callProc('usp_ModeloContable_Activar', {
    id_modelo: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function listarPeriodos(anio, user) {
  const recordsets = await callProc('usp_PeriodoContable_Listar', {
    anio: [sql.SmallInt, anio],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function cerrarPeriodo(anio, mes, user) {
  await callProc('usp_PeriodoContable_Cerrar', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function reabrirPeriodo(anio, mes, motivo, user) {
  await callProc('usp_PeriodoContable_Reabrir', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function consultarAsientos(filtros, user) {
  const recordsets = await callProc('usp_Asiento_Consultar', {
    id_asiento: [sql.Int, filtros.idAsiento],
    desde: [sql.Date, fechaSQL(filtros.desde)],
    hasta: [sql.Date, fechaSQL(filtros.hasta)],
    tipo_origen: [sql.NVarChar(20), filtros.tipoOrigen],
    id_cuenta: [sql.Int, filtros.idCuenta],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return {
    asientos: recordset(recordsets, 0),
    detalle: recordset(recordsets, 1),
  };
}

export async function generarAsientosPendientes(user) {
  const recordsets = await callProc('usp_Asiento_GenerarPendientes', {
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return {
    resumen: firstRecord(recordsets),
    errores: recordset(recordsets, 1),
  };
}

export async function revertirAsiento(id, motivo, user) {
  const recordsets = await callProc('usp_Asiento_Revertir', {
    id_asiento: [sql.Int, id],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarAjuste(datos, user) {
  const recordsets = await callProc('usp_Asiento_RegistrarAjuste', {
    fecha: [sql.Date, fechaSQL(datos.fecha)],
    glosa: [sql.NVarChar(200), datos.glosa],
    lineas: [sql.NVarChar(sql.MAX), JSON.stringify(datos.lineas)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}
