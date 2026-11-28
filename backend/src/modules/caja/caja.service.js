import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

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

export async function renombrarCaja({ id, nombre, user }) {
  await callProc('usp_Caja_Renombrar', {
    id_caja: [sql.Int, id],
    nombre: [sql.NVarChar(50), nombre],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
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

export async function eliminarCaja({ id, user }) {
  await callProc('usp_Caja_Eliminar', {
    id_caja: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function obtenerSesionActual({ user }) {
  const recordsets = await callProc('usp_SesionCaja_Actual', {
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function abrirSesion({ idCaja, saldoInicial, user }) {
  const recordsets = await callProc('usp_SesionCaja_Abrir', {
    id_caja: [sql.Int, idCaja],
    saldo_inicial: [sql.Decimal(14, 2), saldoInicial],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function cerrarSesion({ idSesion, saldoContado, explicacion, user }) {
  const recordsets = await callProc('usp_SesionCaja_Cerrar', {
    id_sesion: [sql.Int, idSesion],
    saldo_contado: [sql.Decimal(14, 2), saldoContado],
    explicacion: [sql.NVarChar(200), explicacion],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function cerrarSesionForzado({ idSesion, saldoContado, motivo, user }) {
  const recordsets = await callProc('usp_SesionCaja_CerrarForzado', {
    id_sesion: [sql.Int, idSesion],
    saldo_contado: [sql.Decimal(14, 2), saldoContado],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarMovimiento({ idSesion, tipo, monto, concepto, user }) {
  const recordsets = await callProc('usp_MovimientoCaja_Registrar', {
    id_sesion: [sql.Int, idSesion],
    tipo: [sql.NVarChar(10), tipo],
    monto: [sql.Decimal(14, 2), monto],
    concepto: [sql.NVarChar(200), concepto],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function consultarMovimientos({ idSesion, user }) {
  const recordsets = await callProc('usp_MovimientoCaja_Consultar', {
    id_sesion: [sql.Int, idSesion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return {
    movimientos: recordsets?.[0] || [],
    cobros: recordsets?.[1] || [],
  };
}

export async function actualizarMovimiento({ idMovimiento, monto, concepto, user }) {
  await callProc('usp_MovimientoCaja_Actualizar', {
    id_movimiento: [sql.Int, idMovimiento],
    monto: [sql.Decimal(14, 2), monto],
    concepto: [sql.NVarChar(200), concepto],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function anularMovimiento({ idMovimiento, motivo, user }) {
  await callProc('usp_MovimientoCaja_Anular', {
    id_movimiento: [sql.Int, idMovimiento],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}


export async function obtenerSaldoInicialSugerido({ idCaja, user }) {
  const recordsets = await callProc('usp_SesionCaja_SaldoInicialSugerido', {
    id_caja: [sql.Int, idCaja],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function obtenerResumenMedios({ idSesion, user }) {
  const recordsets = await callProc('usp_SesionCaja_ResumenMedios', {
    id_sesion: [sql.Int, idSesion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarAlertasSesionesAbiertas({ user }) {
  const recordsets = await callProc('usp_SesionCaja_AlertasAbiertas', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarSesionesCerradas({ top, user }) {
  const recordsets = await callProc('usp_SesionCaja_Cerradas', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
    top: [sql.Int, top ?? 20],
  }, { user });
  return firstRecordset(recordsets);
}

export async function obtenerComprobanteSesion({ idSesion, user }) {
  const recordsets = await callProc('usp_SesionCaja_Comprobante', {
    id_sesion: [sql.Int, idSesion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return { sesion: firstRecord(recordsets), medios: recordsets?.[1] || [] };
}
