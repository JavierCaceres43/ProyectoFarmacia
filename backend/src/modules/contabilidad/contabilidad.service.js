import { sql } from '../../config/db.js';
import { callProc, firstRecord, firstRecordset } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';

const NVARCHAR_MAX = sql.NVarChar(sql.MAX);

// Cada función envuelve UN procedimiento almacenado existente.
// La lógica contable vive en SQL; aquí solo se declaran tipos, se traducen
// conflictos de unicidad y se devuelven recordsets.

function recordset(recordsets, indice = 0) {
  return Array.isArray(recordsets?.[indice]) ? recordsets[indice] : [];
}

const llamarProcedimiento = callProc;

function numerosSql(err, vista = new Set()) {
  if (!err || typeof err !== 'object' || vista.has(err)) return [];
  vista.add(err);
  return [
    err.number,
    ...(err.precedingErrors || []).flatMap((item) => numerosSql(item, vista)),
    ...numerosSql(err.originalError, vista),
  ].filter(Number.isInteger);
}

async function ejecutar(nombre, parametros, user) {
  try {
    return await llamarProcedimiento(nombre, parametros, { user });
  } catch (err) {
    const numeros = numerosSql(err);
    if (numeros.includes(2627) || numeros.includes(2601)) {
      throw new HttpError(
        409,
        'El registro ya existe o fue modificado por otra operación simultánea. Revise los datos y reintente.',
        'CONFLICTO_DUPLICADO',
      );
    }
    throw err;
  }
}

export async function listarCuentas({ soloActivas, user }) {
  const recordsets = await ejecutar('usp_CuentaContable_Listar', {
    solo_activas: [sql.Bit, soloActivas ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function registrarCuenta({ codigo, nombre, tipo, naturaleza, user }) {
  const recordsets = await ejecutar('usp_CuentaContable_Registrar', {
    codigo: [sql.NVarChar(20), codigo],
    nombre: [sql.NVarChar(100), nombre],
    tipo: [sql.NVarChar(12), tipo],
    naturaleza: [sql.NVarChar(10), naturaleza],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function bloquearCuenta({ idCuenta, user }) {
  await ejecutar('usp_CuentaContable_Bloquear', {
    id_cuenta: [sql.Int, idCuenta],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return null;
}

export async function listarModelos({ tipoOperacion, user }) {
  const recordsets = await ejecutar('usp_ModeloContable_Listar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function configurarModelo({ tipoOperacion, lineas, user }) {
  const recordsets = await ejecutar('usp_ModeloContable_Configurar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion],
    lineas: [NVARCHAR_MAX, lineas],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function activarModelo({ idModelo, user }) {
  await ejecutar('usp_ModeloContable_Activar', {
    id_modelo: [sql.Int, idModelo],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return null;
}

export async function listarPeriodos({ anio, user }) {
  const recordsets = await ejecutar('usp_PeriodoContable_Listar', {
    anio: [sql.SmallInt, anio ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function cerrarPeriodo({ anio, mes, user }) {
  await ejecutar('usp_PeriodoContable_Cerrar', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return null;
}

export async function reabrirPeriodo({ anio, mes, motivo, user }) {
  await ejecutar('usp_PeriodoContable_Reabrir', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return null;
}

export async function consultarAsientos({ idAsiento, desde, hasta, tipoOrigen, idCuenta, user }) {
  const recordsets = await ejecutar('usp_Asiento_Consultar', {
    id_asiento: [sql.Int, idAsiento ?? null],
    desde: [sql.Date, desde ?? null],
    hasta: [sql.Date, hasta ?? null],
    tipo_origen: [sql.NVarChar(20), tipoOrigen ?? null],
    id_cuenta: [sql.Int, idCuenta ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, user);
  return {
    asientos: recordset(recordsets, 0),
    detalle: recordset(recordsets, 1),
  };
}

export async function generarAsiento({ tipoOrigen, idOrigen, user }) {
  const recordsets = await ejecutar('usp_Asiento_Generar', {
    tipo_origen: [sql.NVarChar(20), tipoOrigen],
    id_origen: [sql.Int, idOrigen],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function generarPendientes({ user }) {
  const recordsets = await ejecutar('usp_Asiento_GenerarPendientes', {
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return {
    resumen: firstRecord(recordsets) || { asientos_generados: 0, con_error: 0 },
    errores: recordset(recordsets, 1),
  };
}

export async function revertirAsiento({ idAsiento, motivo, user }) {
  const recordsets = await ejecutar('usp_Asiento_Revertir', {
    id_asiento: [sql.Int, idAsiento],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function registrarAjuste({ fecha, glosa, lineas, user }) {
  const recordsets = await ejecutar('usp_Asiento_RegistrarAjuste', {
    fecha: [sql.Date, fecha],
    glosa: [sql.NVarChar(200), glosa],
    lineas: [NVARCHAR_MAX, lineas],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function listarActivos({ soloEnUso, user }) {
  const recordsets = await ejecutar('usp_ActivoFijo_Listar', {
    solo_en_uso: [sql.Bit, soloEnUso ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function registrarActivo({ descripcion, costo, fechaAdquisicion, vidaUtilMeses, idDetalleCompra, user }) {
  const recordsets = await ejecutar('usp_ActivoFijo_Registrar', {
    descripcion: [sql.NVarChar(150), descripcion],
    costo: [sql.Decimal(14, 2), costo],
    fecha_adquisicion: [sql.Date, fechaAdquisicion],
    vida_util_meses: [sql.Int, vidaUtilMeses],
    id_detalle_compra: [sql.Int, idDetalleCompra ?? null],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function calcularDepreciacion({ anio, mes, user }) {
  const recordsets = await ejecutar('usp_ActivoFijo_CalcularDepreciacion', {
    anio: [sql.SmallInt, anio],
    mes: [sql.TinyInt, mes],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecord(recordsets);
}

export async function darBajaActivo({ idActivo, motivo, user }) {
  await ejecutar('usp_ActivoFijo_DarDeBaja', {
    id_activo: [sql.Int, idActivo],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return null;
}

export async function libroDiario({ desde, hasta, user }) {
  const recordsets = await ejecutar('usp_Reporte_LibroDiario', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function libroMayor({ idCuenta, desde, hasta, user }) {
  const recordsets = await ejecutar('usp_Reporte_Mayor', {
    id_cuenta: [sql.Int, idCuenta],
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}

export async function balanceComprobacion({ desde, hasta, user }) {
  const recordsets = await ejecutar('usp_Reporte_BalanceComprobacion', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, user);
  return firstRecordset(recordsets);
}
