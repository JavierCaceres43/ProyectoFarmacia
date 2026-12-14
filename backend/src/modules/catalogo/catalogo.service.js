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

export async function obtenerProducto({ id, user }) {
  const recordsets = await callProc('usp_Producto_Obtener', {
    id_producto: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarProducto({ nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, id_categoria, precio_minimo_venta, es_fraccionable, unidad_base, tipo_dispensacion, principio_activo, concentracion, forma_farmaceutica, laboratorio, registro_sanitario, cadena_frio, es_medicamento, user }) {
  const recordsets = await callProc('usp_Producto_Registrar', {
    nombre: [sql.NVarChar(150), nombre],
    marca: [sql.NVarChar(100), marca],
    presentacion: [sql.NVarChar(100), presentacion],
    precio_costo: [sql.Decimal(12, 4), precio_costo ?? 0],
    precio_venta: [sql.Decimal(12, 2), precio_venta],
    controla_lote: [sql.Bit, controla_lote ? 1 : 0],
    stock_minimo: [sql.Int, stock_minimo ?? 0],
    id_categoria: [sql.Int, id_categoria],
    id_usuario: [sql.Int, user.id_usuario],
    precio_minimo_venta: [sql.Decimal(12, 2), precio_minimo_venta ?? null],
    es_fraccionable: [sql.Bit, es_fraccionable ?? 0],
    unidad_base: [sql.NVarChar(30), unidad_base ?? null],
    tipo_dispensacion: [sql.NVarChar(20), tipo_dispensacion ?? 'OTC'],
    principio_activo: [sql.NVarChar(120), principio_activo ?? null],
    concentracion: [sql.NVarChar(60), concentracion ?? null],
    forma_farmaceutica: [sql.NVarChar(60), forma_farmaceutica ?? null],
    laboratorio: [sql.NVarChar(100), laboratorio ?? null],
    registro_sanitario: [sql.NVarChar(40), registro_sanitario ?? null],
    cadena_frio: [sql.Bit, cadena_frio ?? 0],
    es_medicamento: [sql.Bit, es_medicamento ?? 1],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarProducto({ id, nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, id_categoria, precio_minimo_venta, es_fraccionable, unidad_base, tipo_dispensacion, principio_activo, concentracion, forma_farmaceutica, laboratorio, registro_sanitario, cadena_frio, es_medicamento, user }) {
  await callProc('usp_Producto_Modificar', {
    id_producto: [sql.Int, id],
    nombre: [sql.NVarChar(150), nombre],
    marca: [sql.NVarChar(100), marca],
    presentacion: [sql.NVarChar(100), presentacion],
    precio_costo: [sql.Decimal(12, 4), precio_costo ?? 0],
    precio_venta: [sql.Decimal(12, 2), precio_venta],
    controla_lote: [sql.Bit, controla_lote ? 1 : 0],
    stock_minimo: [sql.Int, stock_minimo ?? 0],
    id_categoria: [sql.Int, id_categoria],
    id_usuario: [sql.Int, user.id_usuario],
    precio_minimo_venta: [sql.Decimal(12, 2), precio_minimo_venta ?? null],
    es_fraccionable: [sql.Bit, es_fraccionable ?? null],
    unidad_base: [sql.NVarChar(30), unidad_base ?? null],
    tipo_dispensacion: [sql.NVarChar(20), tipo_dispensacion ?? null],
    principio_activo: [sql.NVarChar(120), principio_activo ?? null],
    concentracion: [sql.NVarChar(60), concentracion ?? null],
    forma_farmaceutica: [sql.NVarChar(60), forma_farmaceutica ?? null],
    laboratorio: [sql.NVarChar(100), laboratorio ?? null],
    registro_sanitario: [sql.NVarChar(40), registro_sanitario ?? null],
    cadena_frio: [sql.Bit, cadena_frio ?? null],
    es_medicamento: [sql.Bit, es_medicamento ?? null],
  }, { user });
  return null;
}

export async function deshabilitarProducto({ id, confirmar_con_stock, user }) {
  await callProc('usp_Producto_Deshabilitar', {
    id_producto: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
    confirmar_con_stock: [sql.Bit, confirmar_con_stock ? 1 : 0],
  }, { user });
  return null;
}

export async function habilitarProducto({ id, user }) {
  await callProc('usp_Producto_Habilitar', {
    id_producto: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function obtenerPorCodigo({ codigo, user }) {
  const recordsets = await callProc('usp_Producto_ObtenerPorCodigo', {
    codigo: [sql.NVarChar(60), codigo],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarCodigos({ id, user }) {
  const recordsets = await callProc('usp_CodigoProducto_Listar', {
    id_producto: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function asociarCodigo({ id, tipo, codigo, presentacion, user }) {
  const recordsets = await callProc('usp_CodigoProducto_Asociar', {
    id_producto: [sql.Int, id],
    tipo: [sql.NVarChar(20), tipo],
    codigo: [sql.NVarChar(60), codigo],
    presentacion: [sql.NVarChar(100), presentacion ?? null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function reemplazarCodigo({ id, nuevo_codigo, user }) {
  const recordsets = await callProc('usp_CodigoProducto_Reemplazar', {
    id_codigo: [sql.Int, id],
    nuevo_codigo: [sql.NVarChar(60), nuevo_codigo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function generarQR({ id, user }) {
  const recordsets = await callProc('usp_Producto_GenerarQRInterno', {
    id_producto: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function sugerirPrecios({ margen_porc, solo_problemas, user }) {
  const recordsets = await callProc('usp_Producto_SugerirPrecios', {
    margen_porc: [sql.Decimal(6, 2), margen_porc ?? null],
    solo_problemas: [sql.Bit, solo_problemas ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarPresentaciones({ id, soloHabilitadas, user }) {
  const recordsets = await callProc('usp_PresentacionCatalogo_Listar', {
    id_producto: [sql.Int, id],
    solo_habilitadas: [sql.Bit, soloHabilitadas === undefined ? 1 : (soloHabilitadas ? 1 : 0)],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarPresentacion({ id, nombre, factor, user }) {
  await callProc('usp_Presentacion_Registrar', {
    id_producto: [sql.Int, id],
    nombre: [sql.NVarChar(60), nombre],
    factor: [sql.Int, factor],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function modificarPresentacion({ id, nombre, factor, user }) {
  await callProc('usp_Presentacion_Modificar', {
    id_presentacion: [sql.Int, id],
    nombre: [sql.NVarChar(60), nombre],
    factor: [sql.Int, factor],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function deshabilitarPresentacion({ id, user }) {
  await callProc('usp_Presentacion_Deshabilitar', {
    id_presentacion: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function habilitarPresentacion({ id, user }) {
  await callProc('usp_Presentacion_Habilitar', {
    id_presentacion: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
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
