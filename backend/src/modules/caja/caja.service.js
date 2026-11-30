import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

// mssql interpreta 'AAAA-MM-DD' como UTC y, con useUTC:false, SQL recibe el día anterior.
// Al mediodía local el día es estable en cualquier zona horaria.
function fechaSQL(valor) {
  return valor ? new Date(`${valor}T12:00:00`) : null;
}

export async function listarCajas({ soloActivas, user }) {
  const recordsets = await callProc('usp_Caja_Listar', {
    solo_activas: [sql.Bit, soloActivas ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCaja({ nombre, user }) {
  const recordsets = await callProc('usp_Caja_Registrar', {
    nombre: [sql.NVarChar(50), nombre],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function deshabilitarCaja({ id, user }) {
  await callProc('usp_Caja_Deshabilitar', {
    id_caja: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function habilitarCaja({ id, user }) {
  await callProc('usp_Caja_Habilitar', {
    id_caja: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function listarSesiones(filtros, user) {
  const recordsets = await callProc('usp_SesionCaja_Consultar', {
    id_caja: [sql.Int, filtros.idCaja],
    id_usuario: [sql.Int, filtros.idUsuario],
    desde: [sql.Date, fechaSQL(filtros.desde)],
    hasta: [sql.Date, fechaSQL(filtros.hasta)],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function abrirSesion({ idCaja, saldoInicial }, user) {
  const recordsets = await callProc('usp_SesionCaja_Abrir', {
    id_caja: [sql.Int, idCaja],
    saldo_inicial: [sql.Decimal(14, 2), saldoInicial],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function cerrarSesion({ idSesion, saldoContado, explicacion }, user) {
  const recordsets = await callProc('usp_SesionCaja_Cerrar', {
    id_sesion: [sql.Int, idSesion],
    saldo_contado: [sql.Decimal(14, 2), saldoContado],
    explicacion: [sql.NVarChar(200), explicacion],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function consultarMovimientos(idSesion, user) {
  const recordsets = await callProc('usp_MovimientoCaja_Consultar', {
    id_sesion: [sql.Int, idSesion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return {
    movimientos: firstRecordset([recordsets[0]]),
    cobros: firstRecordset([recordsets[1]]),
  };
}

export async function registrarMovimiento({ idSesion, tipo, monto, concepto }, user) {
  const recordsets = await callProc('usp_MovimientoCaja_Registrar', {
    id_sesion: [sql.Int, idSesion],
    tipo: [sql.NVarChar(10), tipo],
    monto: [sql.Decimal(14, 2), monto],
    concepto: [sql.NVarChar(200), concepto],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarMediosPago(soloHabilitados, user) {
  const recordsets = await callProc('usp_MedioPago_Listar', {
    solo_habilitados: [sql.Bit, soloHabilitados ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarMedioPago(datos, user) {
  const recordsets = await callProc('usp_MedioPago_Registrar', {
    nombre: [sql.NVarChar(50), datos.nombre],
    tipo: [sql.NVarChar(12), datos.tipo],
    exige_referencia: [sql.Bit, datos.exigeReferencia ? 1 : 0],
    id_cuenta_contable: [sql.Int, datos.idCuentaContable],
    id_cuenta_bancaria: [sql.Int, datos.idCuentaBancaria],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function habilitarMedioPago(id, habilitar, user) {
  await callProc('usp_MedioPago_Habilitar', {
    id_medio: [sql.Int, id],
    habilitar: [sql.Bit, habilitar ? 1 : 0],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function listarCuentasBancarias(user) {
  const recordsets = await callProc('usp_CuentaBancaria_Listar', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCuentaBancaria(datos, user) {
  const recordsets = await callProc('usp_CuentaBancaria_Registrar', {
    banco: [sql.NVarChar(80), datos.banco],
    numero: [sql.NVarChar(30), datos.numero],
    moneda: [sql.NVarChar(3), datos.moneda],
    id_cuenta_contable: [sql.Int, datos.idCuentaContable],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}
