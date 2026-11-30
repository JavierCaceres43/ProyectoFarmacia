import { sql } from '../../config/db.js';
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

function texto(valor, nombre, maximo) {
  if (typeof valor !== 'string' || !valor.trim() || valor.length > maximo) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

export async function listarCuentas(user, soloActivas) {
  const [recordsets] = await callProc('usp_CuentaContable_Listar', {
    solo_activas: [sql.Bit, soloActivas !== false ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCuenta(user, datos) {
  const codigo = texto(datos.codigo, 'El código', 20);
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const tipo = texto(datos.tipo, 'El tipo', 12);
  const naturaleza = texto(datos.naturaleza, 'La naturaleza', 10);
  const [recordsets] = await callProc('usp_CuentaContable_Registrar', {
    codigo: [sql.NVarChar(20), codigo],
    nombre: [sql.NVarChar(100), nombre],
    tipo: [sql.NVarChar(12), tipo],
    naturaleza: [sql.NVarChar(10), naturaleza],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function bloquearCuenta(user, idCuenta) {
  const id = entero(idCuenta, 'La cuenta');
  if (!id) throw new HttpError(422, 'El id de cuenta es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_CuentaContable_Bloquear', {
    id_cuenta: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarModelos(user, tipoOperacion) {
  const [recordsets] = await callProc('usp_ModeloContable_Listar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function configurarModelo(user, datos) {
  const tipoOperacion = texto(datos.tipo_operacion, 'El tipo de operación', 20);
  const lineas = datos.lineas ? JSON.stringify(datos.lineas) : null;
  if (!lineas) throw new HttpError(422, 'Las líneas del modelo son obligatorias.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_ModeloContable_Configurar', {
    tipo_operacion: [sql.NVarChar(20), tipoOperacion],
    lineas: [sql.NVarChar(sql.MAX), lineas],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function activarModelo(user, idModelo) {
  const id = entero(idModelo, 'El modelo');
  if (!id) throw new HttpError(422, 'El id de modelo es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_ModeloContable_Activar', {
    id_modelo: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarPeriodos(user, anio) {
  const [recordsets] = await callProc('usp_PeriodoContable_Listar', {
    anio: [sql.SmallInt, anio || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function cerrarPeriodo(user, anio, mes) {
  const anioValido = entero(anio, 'El año');
  const mesValido = entero(mes, 'El mes');
  if (!anioValido || !mesValido) throw new HttpError(422, 'El año y mes son obligatorios.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_PeriodoContable_Cerrar', {
    anio: [sql.SmallInt, anioValido],
    mes: [sql.TinyInt, mesValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function reabrirPeriodo(user, anio, mes, motivo) {
  const anioValido = entero(anio, 'El año');
  const mesValido = entero(mes, 'El mes');
  if (!anioValido || !mesValido) throw new HttpError(422, 'El año y mes son obligatorios.', 'VALIDATION_ERROR');
  const motivoValido = texto(motivo, 'El motivo', 200);
  const [recordsets] = await callProc('usp_PeriodoContable_Reabrir', {
    anio: [sql.SmallInt, anioValido],
    mes: [sql.TinyInt, mesValido],
    motivo: [sql.NVarChar(200), motivoValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function consultarAsientos(user, filtros) {
  const [recordsets] = await callProc('usp_Asiento_Consultar', {
    id_asiento: [sql.Int, entero(filtros?.id_asiento, 'El asiento')],
    desde: [sql.Date, fecha(filtros?.desde, 'La fecha inicial')],
    hasta: [sql.Date, fecha(filtros?.hasta, 'La fecha final')],
    tipo_origen: [sql.NVarChar(20), filtros?.tipo_origen || null],
    id_cuenta: [sql.Int, entero(filtros?.id_cuenta, 'La cuenta')],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarAjuste(user, datos) {
  const fechaAjuste = fecha(datos.fecha, 'La fecha');
  if (!fechaAjuste) throw new HttpError(422, 'La fecha es obligatoria.', 'VALIDATION_ERROR');
  const glosa = texto(datos.glosa, 'La glosa', 200);
  if (!datos.lineas || !Array.isArray(datos.lineas) || datos.lineas.length === 0) {
    throw new HttpError(422, 'Las líneas del asiento son obligatorias.', 'VALIDATION_ERROR');
  }
  const lineasJson = JSON.stringify(datos.lineas);
  const [recordsets] = await callProc('usp_Asiento_RegistrarAjuste', {
    fecha: [sql.Date, fechaAjuste],
    glosa: [sql.NVarChar(200), glosa],
    lineas: [sql.NVarChar(sql.MAX), lineasJson],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function revertirAsiento(user, idAsiento, motivo) {
  const id = entero(idAsiento, 'El asiento');
  if (!id) throw new HttpError(422, 'El id de asiento es obligatorio.', 'VALIDATION_ERROR');
  const motivoValido = texto(motivo, 'El motivo', 200);
  const [recordsets] = await callProc('usp_Asiento_Revertir', {
    id_asiento: [sql.Int, id],
    motivo: [sql.NVarChar(200), motivoValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarActivos(user, soloEnUso) {
  const [recordsets] = await callProc('usp_ActivoFijo_Listar', {
    solo_en_uso: [sql.Bit, soloEnUso !== false ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function reporteLibroDiario(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) throw new HttpError(422, 'Las fechas son obligatorias.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Reporte_LibroDiario', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function reporteMayor(user, filtros) {
  const idCuenta = entero(filtros?.id_cuenta, 'La cuenta');
  if (!idCuenta) throw new HttpError(422, 'La cuenta es obligatoria.', 'VALIDATION_ERROR');
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) throw new HttpError(422, 'Las fechas son obligatorias.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Reporte_Mayor', {
    id_cuenta: [sql.Int, idCuenta],
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function reporteBalanceComprobacion(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) throw new HttpError(422, 'Las fechas son obligatorias.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Reporte_BalanceComprobacion', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}