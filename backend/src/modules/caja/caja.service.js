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

export async function listarCuentasBancarias({ busqueda, user }) {

  const params = { id_usuario_consulta: [sql.Int, user.id_usuario] };
  if (busqueda !== undefined) params.busqueda = [sql.NVarChar(100), busqueda || null];
  const recordsets = await callProc('usp_CuentaBancaria_Listar', params, { user });

  return firstRecordset(recordsets);

}



export async function registrarCuentaBancaria({ banco, numero, moneda, idCuentaContable, saldoInicial = null, user }) {

  const recordsets = await callProc('usp_CuentaBancaria_Registrar', {

    banco: [sql.NVarChar(80), banco],

    numero: [sql.NVarChar(30), numero],

    moneda: [sql.NVarChar(3), moneda],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

    saldo_inicial: [sql.Decimal(14, 2), saldoInicial ?? 0],

  }, { user });

  return firstRecord(recordsets);

}



export async function modificarCuentaBancaria({ id, banco, numero, moneda, idCuentaContable, saldoInicial = null, user }) {

  await callProc('usp_CuentaBancaria_Modificar', {

    id_cuenta: [sql.Int, id],

    banco: [sql.NVarChar(80), banco],

    numero: [sql.NVarChar(30), numero],

    moneda: [sql.NVarChar(3), moneda],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

    saldo_inicial: [sql.Decimal(14, 2), saldoInicial ?? null],

  }, { user });

  return null;

}



export async function inactivarCuentaBancaria({ id, user }) {

  await callProc('usp_CuentaBancaria_Inactivar', {

    id_cuenta: [sql.Int, id],

    id_usuario: [sql.Int, user.id_usuario],

  }, { user });

  return null;

}



export async function listarMediosPago({ soloHabilitados, busqueda, user }) {

  const params = {
    solo_habilitados: [sql.Bit, soloHabilitados ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  };
  if (busqueda !== undefined) params.busqueda = [sql.NVarChar(100), busqueda || null];
  const recordsets = await callProc('usp_MedioPago_Listar', params, { user });

  return firstRecordset(recordsets);

}



export async function registrarMedioPago({ nombre, tipo, exigeReferencia, idCuentaContable, idCuentaBancaria, user }) {

  const recordsets = await callProc('usp_MedioPago_Registrar', {

    nombre: [sql.NVarChar(50), nombre],

    tipo: [sql.NVarChar(12), tipo],

    exige_referencia: [sql.Bit, exigeReferencia ? 1 : 0],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_cuenta_bancaria: [sql.Int, idCuentaBancaria],

    id_usuario: [sql.Int, user.id_usuario],

  }, { user });

  return firstRecord(recordsets);

}



export async function modificarMedioPago({ id, nombre, idCuentaContable, idCuentaBancaria = null, user }) {

  await callProc('usp_MedioPago_Modificar', {

    id_medio: [sql.Int, id],

    nombre: [sql.NVarChar(50), nombre],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

    id_cuenta_bancaria: [sql.Int, idCuentaBancaria],

  }, { user });

  return null;

}



export async function habilitarMedioPago({ id, habilitar, user }) {

  await callProc('usp_MedioPago_Habilitar', {

    id_medio: [sql.Int, id],

    habilitar: [sql.Bit, habilitar ? 1 : 0],

    id_usuario: [sql.Int, user.id_usuario],

  }, { user });

  return null;

}





export async function listarCuentasContables({ soloActivas = true, user }) {

  const recordsets = await callProc('usp_CuentaContable_Listar', {

    solo_activas: [sql.Bit, soloActivas ? 1 : 0],

    id_usuario_consulta: [sql.Int, user.id_usuario],

  }, { user });

  return firstRecordset(recordsets);

}



export async function habilitarCuentaBancaria({ id, user }) {
  await callProc('usp_CuentaBancaria_Habilitar', {
    id_cuenta: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function eliminarCuentaBancaria({ id, user }) {
  await callProc('usp_CuentaBancaria_Eliminar', {
    id_cuenta: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function eliminarMedioPago({ id, user }) {
  await callProc('usp_MedioPago_Eliminar', {
    id_medio: [sql.Int, id],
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

// ================= TES-02: Reportes de caja =================
export async function reporteCajaDiario({ desde, hasta, idCaja, user }) {
  const recordsets = await callProc('usp_Reporte_CajaDiario', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_caja: [sql.Int, idCaja ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return { resumen: recordsets?.[0] || [], medios: recordsets?.[1] || [] };
}

export async function reporteDiferenciasCaja({ desde, hasta, idUsuario, user }) {
  const recordsets = await callProc('usp_Reporte_DiferenciasCaja', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, idUsuario ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function reporteResumenMediosPago({ desde, hasta, user }) {
  const recordsets = await callProc('usp_Reporte_ResumenMediosPago', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

// ================= TES-02: Movimientos bancarios =================
export async function listarMovimientosBancarios({ idCuenta, desde, hasta, tipo, estado, conciliado, user }) {
  const recordsets = await callProc('usp_MovimientoBancario_Listar', {
    id_cuenta: [sql.Int, idCuenta ?? null],
    desde: [sql.Date, desde ?? null],
    hasta: [sql.Date, hasta ?? null],
    tipo: [sql.NVarChar(15), tipo ?? null],
    estado: [sql.NVarChar(10), estado ?? null],
    conciliado: [sql.Bit, conciliado === undefined || conciliado === null ? null : (conciliado ? 1 : 0)],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarMovimientoBancario({ idCuenta, tipo, monto, referencia, fecha, user }) {
  const recordsets = await callProc('usp_MovimientoBancario_Registrar', {
    id_cuenta: [sql.Int, idCuenta],
    tipo: [sql.NVarChar(15), tipo],
    monto: [sql.Decimal(14, 2), monto],
    referencia: [sql.NVarChar(60), referencia ?? null],
    fecha: [sql.DateTime2(0), fecha ?? null],
    id_sesion: [sql.Int, null],
    id_movimiento_caja: [sql.Int, null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function depositarDesdeCaja({ idCuenta, idSesion, monto, referencia, claveIdempotencia, user }) {
  const recordsets = await callProc('usp_MovimientoBancario_DepositoDesdeCaja', {
    id_cuenta: [sql.Int, idCuenta],
    id_sesion: [sql.Int, idSesion],
    monto: [sql.Decimal(14, 2), monto],
    referencia: [sql.NVarChar(60), referencia ?? null],
    id_usuario: [sql.Int, user.id_usuario],
    clave_idempotencia: [sql.NVarChar(100), claveIdempotencia ?? null],
  }, { user });
  return firstRecord(recordsets);
}

export async function anularMovimientoBancario({ idMovimiento, motivo, user }) {
  await callProc('usp_MovimientoBancario_Anular', {
    id_movimiento: [sql.Int, idMovimiento],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function conciliarMovimientoBancario({ idMovimiento, conciliar, user }) {
  await callProc('usp_MovimientoBancario_Conciliar', {
    id_movimiento: [sql.Int, idMovimiento],
    conciliar: [sql.Bit, conciliar ? 1 : 0],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function saldoMovimientoBancario({ idCuenta, user }) {
  const recordsets = await callProc('usp_MovimientoBancario_Saldo', {
    id_cuenta: [sql.Int, idCuenta],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function transferirMovimientoBancario({ idCuentaOrigen, idCuentaDestino, monto, referencia, fecha, claveIdempotencia, user }) {
  const recordsets = await callProc('usp_MovimientoBancario_Transferencia', {
    id_cuenta_origen: [sql.Int, idCuentaOrigen],
    id_cuenta_destino: [sql.Int, idCuentaDestino],
    monto: [sql.Decimal(14, 2), monto],
    id_usuario: [sql.Int, user.id_usuario],
    referencia: [sql.NVarChar(60), referencia ?? null],
    fecha: [sql.DateTime2(0), fecha ?? null],
    clave_idempotencia: [sql.NVarChar(100), claveIdempotencia ?? null],
  }, { user });
  return firstRecord(recordsets);
}

export async function resumenFinanciero({ user }) {
  const recordsets = await callProc('usp_ResumenFinanciero', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  const rows = firstRecordset(recordsets);
  return {
    cuentas: rows.filter((r) => r.tipo_registro === 'Cuenta'),
    cajas: rows.filter((r) => r.tipo_registro === 'Caja'),
  };
}
