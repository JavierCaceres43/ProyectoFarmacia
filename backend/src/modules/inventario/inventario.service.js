import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';
import * as catalogo from '../catalogo/catalogo.service.js';

// Cada función envuelve UN procedimiento almacenado. La lógica de negocio
// vive en SQL; aquí solo se declaran tipos y se devuelven los recordsets.

export async function listarExistencias({ idProducto, idCategoria, soloBajoStock, user }) {
  const recordsets = await callProc('usp_Inventario_ConsultarExistencias', {
    id_producto: [sql.Int, idProducto ?? null],
    id_categoria: [sql.Int, idCategoria ?? null],
    solo_bajo_stock: [sql.Bit, soloBajoStock ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarLotes({ idProducto, incluirAgotados, user }) {
  const recordsets = await callProc('usp_Lote_Listar', {
    id_producto: [sql.Int, idProducto],
    incluir_agotados: [sql.Bit, incluirAgotados ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarMovimientos({ idProducto, idLote, desde, hasta, user }) {
  const recordsets = await callProc('usp_MovimientoInventario_Consultar', {
    id_producto: [sql.Int, idProducto ?? null],
    id_lote: [sql.Int, idLote ?? null],
    desde: [sql.Date, desde ?? null],
    hasta: [sql.Date, hasta ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarAlertas({ dias, user }) {
  const recordsets = await callProc('usp_Inventario_AlertasVencimiento', {
    dias: [sql.Int, dias ?? null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function ajustar({ idLote, tipo, cantidad, motivo, idAprobador, user }) {
  await callProc('usp_Inventario_Ajustar', {
    id_lote: [sql.Int, idLote],
    tipo: [sql.NVarChar(15), tipo],
    cantidad: [sql.Int, cantidad],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
    id_aprobador: [sql.Int, idAprobador],
  }, { user });
  return null;
}

export async function bloquearLote({ idLote, motivo, user }) {
  await callProc('usp_Lote_Bloquear', {
    id_lote: [sql.Int, idLote],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function desbloquearLote({ idLote, motivo, user }) {
  await callProc('usp_Lote_Desbloquear', {
    id_lote: [sql.Int, idLote],
    id_usuario: [sql.Int, user.id_usuario],
    motivo: [sql.NVarChar(200), motivo],
  }, { user });
  return null;
}

export async function corregirVencimiento({ idLote, nuevaFecha, motivo, user }) {
  const recordsets = await callProc('usp_Lote_CorregirVencimiento', {
    id_lote: [sql.Int, idLote],
    nueva_fecha: [sql.Date, nuevaFecha],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

// --- Auxiliares de catálogo (solo lectura) -------------------------------
// Los procedimientos de catálogo siguen validando PRODUCTOS_CONSULTAR;
// estas rutas solo evitan que el front tenga que conocer otros módulos.

export async function listarProductos({ texto, idCategoria, user }) {
  return catalogo.buscarProductos({
    texto,
    idCategoria,
    soloHabilitados: true,
    user,
  });
}

export async function listarCategorias({ user }) {
  return catalogo.listarCategorias({ todas: false, user });
}
