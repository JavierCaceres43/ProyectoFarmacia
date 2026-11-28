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
