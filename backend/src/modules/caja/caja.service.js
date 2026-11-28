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



export async function registrarCuentaBancaria({ banco, numero, moneda, idCuentaContable, user }) {

  const recordsets = await callProc('usp_CuentaBancaria_Registrar', {

    banco: [sql.NVarChar(80), banco],

    numero: [sql.NVarChar(30), numero],

    moneda: [sql.NVarChar(3), moneda],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

  }, { user });

  return firstRecord(recordsets);

}



export async function modificarCuentaBancaria({ id, banco, numero, moneda, idCuentaContable, user }) {

  await callProc('usp_CuentaBancaria_Modificar', {

    id_cuenta: [sql.Int, id],

    banco: [sql.NVarChar(80), banco],

    numero: [sql.NVarChar(30), numero],

    moneda: [sql.NVarChar(3), moneda],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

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



export async function modificarMedioPago({ id, nombre, idCuentaContable, user }) {

  await callProc('usp_MedioPago_Modificar', {

    id_medio: [sql.Int, id],

    nombre: [sql.NVarChar(50), nombre],

    id_cuenta_contable: [sql.Int, idCuentaContable],

    id_usuario: [sql.Int, user.id_usuario],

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
