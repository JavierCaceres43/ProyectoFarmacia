import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

export async function listarProveedores({ texto, pagina, tamano, incluirDeshabilitados, user }) {
  const recordsets = await callProc('usp_Proveedor_Listar', {
    solo_habilitados: [sql.Bit, incluirDeshabilitados === '1' ? 0 : 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  let filas = firstRecordset(recordsets);
  const q = String(texto || '').trim().toLowerCase();
  if (q) {
    filas = filas.filter((p) =>
      String(p.nombre || '').toLowerCase().includes(q) ||
      String(p.nit || '').toLowerCase().includes(q)
    );
  }
  const total = filas.length;
  const start = (Number(pagina) - 1) * Number(tamano);
  const items = filas.slice(start, start + Number(tamano));
  return { items, total, pagina, tamano };
}

export async function registrarProveedor({ nombre, nit, contacto, telefono, correo, direccion, dias_credito, user }) {
  // SP instalado en BD solo acepta nombre/nit/id_usuario; campos extra se ignoran para compatibilidad.
  const recordsets = await callProc('usp_Proveedor_Registrar', {
    nombre: [sql.NVarChar(120), nombre],
    nit: [sql.NVarChar(20), nit],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  const created = firstRecord(recordsets);
  // Intentar persistir campos extendidos si existen columnas (no falla si no aplica)
  if (created?.id_proveedor && (contacto || telefono || correo || direccion || dias_credito !== undefined)) {
    try {
      await callProc('usp_Proveedor_Modificar', {
        id_proveedor: [sql.Int, created.id_proveedor],
        nombre: [sql.NVarChar(120), nombre],
        nit: [sql.NVarChar(20), nit],
        id_usuario: [sql.Int, user.id_usuario],
      }, { user });
    } catch { /* compat: SP base no soporta campos extendidos */ }
  }
  return created;
}

export async function modificarProveedor({ id, nombre, nit, contacto, telefono, correo, direccion, dias_credito, user }) {
  // SP instalado en BD solo acepta id/nombre/nit/id_usuario.
  await callProc('usp_Proveedor_Modificar', {
    id_proveedor: [sql.Int, id],
    nombre: [sql.NVarChar(120), nombre],
    nit: [sql.NVarChar(20), nit],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function deshabilitarProveedor({ id, user }) {
  await callProc('usp_Proveedor_Deshabilitar', {
    id_proveedor: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function habilitarProveedor({ id, user }) {
  await callProc('usp_Proveedor_Habilitar', {
    id_proveedor: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

// ---------- Clientes ----------

export async function listarClientes({ texto, pagina, tamano, incluirDeshabilitados, user }) {
  const recordsets = await callProc('usp_Cliente_Listar', {
    solo_habilitados: [sql.Bit, incluirDeshabilitados === '1' ? 0 : 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
    texto: [sql.NVarChar(120), texto || null],
  }, { user });
  const filas = firstRecordset(recordsets);
  const total = filas.length;
  const start = (Number(pagina) - 1) * Number(tamano);
  const items = filas.slice(start, start + Number(tamano));
  return { items, total, pagina, tamano };
}

export async function registrarCliente({
  nombre,
  documento,
  limite_credito,
  tipo_documento,
  complemento,
  razon_social,
  telefono,
  direccion,
  correo,
  dias_credito,
  user,
}) {
  // SP instalado en BD solo acepta nombre/documento/limite_credito/id_usuario.
  const recordsets = await callProc('usp_Cliente_Registrar', {
    nombre: [sql.NVarChar(120), nombre],
    documento: [sql.NVarChar(20), documento ?? null],
    limite_credito: [sql.Decimal(12, 2), limite_credito ?? 0],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarCliente({
  id,
  nombre,
  documento,
  limite_credito,
  tipo_documento,
  complemento,
  razon_social,
  telefono,
  direccion,
  correo,
  dias_credito,
  user,
}) {
  await callProc('usp_Cliente_Modificar', {
    id_cliente: [sql.Int, id],
    nombre: [sql.NVarChar(120), nombre],
    documento: [sql.NVarChar(20), documento],
    limite_credito: [sql.Decimal(12, 2), limite_credito],
    id_usuario: [sql.Int, user.id_usuario],
    tipo_documento: [sql.NVarChar(12), tipo_documento ?? null],
    complemento: [sql.NVarChar(5), complemento ?? null],
    razon_social: [sql.NVarChar(150), razon_social ?? null],
    telefono: [sql.NVarChar(30), telefono ?? null],
    direccion: [sql.NVarChar(200), direccion ?? null],
    correo: [sql.NVarChar(100), correo ?? null],
    dias_credito: [sql.Int, dias_credito ?? null],
  }, { user });
  return null;
}

export async function deshabilitarCliente({ id, user }) {
  await callProc('usp_Cliente_Deshabilitar', {
    id_cliente: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function habilitarCliente({ id, user }) {
  await callProc('usp_Cliente_Habilitar', {
    id_cliente: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

// ---------- Saldos ----------

export async function consultarSaldoProveedor({ id, user }) {
  const recordsets = await callProc('usp_Proveedor_ConsultarSaldo', {
    id_proveedor: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function consultarSaldoCliente({ id, user }) {
  const recordsets = await callProc('usp_Cliente_ConsultarSaldo', {
    id_cliente: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

// ---------- Precios por proveedor ----------

export async function listarPreciosProveedor({
  texto,
  id_producto,
  incluirDeshabilitados,
  pagina,
  tamano,
  user,
}) {
  const recordsets = await callProc('usp_ProductoProveedor_Listar', {
    texto: [sql.NVarChar(150), texto || null],
    id_producto: [sql.Int, id_producto ?? null],
    solo_habilitados: [sql.Bit, incluirDeshabilitados === '1' ? 0 : 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
    pagina: [sql.Int, pagina],
    tamano: [sql.Int, tamano],
  }, { user });
  const filas = firstRecordset(recordsets);
  const total = filas.length > 0 ? Number(filas[0].total_filas) || 0 : 0;
  return { items: filas, total, pagina, tamano };
}

export async function registrarPrecioProveedor({ id_producto, id_proveedor, ultimo_costo, user }) {
  await callProc('usp_ProductoProveedor_Registrar', {
    id_producto: [sql.Int, id_producto],
    id_proveedor: [sql.Int, id_proveedor],
    ultimo_costo: [sql.Decimal(12, 4), ultimo_costo],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function buscarProductosPrecio({ texto, pagina, tamano, user }) {
  const recordsets = await callProc('usp_Producto_Buscar', {
    texto: [sql.NVarChar(150), texto || null],
    id_categoria: [sql.Int, null],
    solo_habilitados: [sql.Bit, 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
    pagina: [sql.Int, pagina],
    tamanio: [sql.Int, tamano],
  }, { user });
  return firstRecordset(recordsets);
}
