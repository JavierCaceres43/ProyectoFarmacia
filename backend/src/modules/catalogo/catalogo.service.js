import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

export async function buscarProductos({ texto, idCategoria, soloHabilitados, user }) {
  const recordsets = await callProc('usp_Producto_Buscar', {
    texto: [sql.NVarChar(150), texto || null],
    id_categoria: [sql.Int, idCategoria || null],
    solo_habilitados: [sql.Bit, soloHabilitados === undefined ? 1 : (soloHabilitados ? 1 : 0)],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarCategorias({ todas, user }) {
  const recordsets = await callProc('usp_Categoria_Listar', {
    solo_habilitadas: [sql.Bit, todas ? 0 : 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCategoria({ nombre, user }) {
  const recordsets = await callProc('usp_Categoria_Registrar', {
    nombre: [sql.NVarChar(80), nombre],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarCategoria({ id, nombre, user }) {
  await callProc('usp_Categoria_Modificar', {
    id_categoria: [sql.Int, id],
    nombre: [sql.NVarChar(80), nombre],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function deshabilitarCategoria({ id, user }) {
  await callProc('usp_Categoria_Deshabilitar', {
    id_categoria: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function habilitarCategoria({ id, user }) {
  await callProc('usp_Categoria_Habilitar', {
    id_categoria: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}
