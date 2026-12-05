import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

export async function listarProveedores({ texto, pagina, tamano, incluirDeshabilitados, user }) {
  const recordsets = await callProc('usp_Proveedor_Listar', {
    solo_habilitados: [sql.Bit, incluirDeshabilitados === '1' ? 0 : 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
    texto: [sql.NVarChar(120), texto || null],
    pagina: [sql.Int, pagina],
    tamano: [sql.Int, tamano],
  }, { user });
  const filas = firstRecordset(recordsets);
  const total = filas.length > 0 ? Number(filas[0].total_filas) || 0 : 0;
  return { items: filas, total, pagina, tamano };
}

export async function registrarProveedor({ nombre, nit, contacto, telefono, correo, direccion, dias_credito, user }) {
  const recordsets = await callProc('usp_Proveedor_Registrar', {
    nombre: [sql.NVarChar(120), nombre],
    nit: [sql.NVarChar(20), nit],
    id_usuario: [sql.Int, user.id_usuario],
    contacto: [sql.NVarChar(100), contacto ?? null],
    telefono: [sql.NVarChar(30), telefono ?? null],
    correo: [sql.NVarChar(100), correo ?? null],
    direccion: [sql.NVarChar(200), direccion ?? null],
    dias_credito: [sql.Int, dias_credito ?? null],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarProveedor({ id, nombre, nit, contacto, telefono, correo, direccion, dias_credito, user }) {
  await callProc('usp_Proveedor_Modificar', {
    id_proveedor: [sql.Int, id],
    nombre: [sql.NVarChar(120), nombre],
    nit: [sql.NVarChar(20), nit],
    id_usuario: [sql.Int, user.id_usuario],
    contacto: [sql.NVarChar(100), contacto],
    telefono: [sql.NVarChar(30), telefono],
    correo: [sql.NVarChar(100), correo],
    direccion: [sql.NVarChar(200), direccion],
    dias_credito: [sql.Int, dias_credito],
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
    pagina: [sql.Int, pagina],
    tamano: [sql.Int, tamano],
  }, { user });
  const filas = firstRecordset(recordsets);
  const total = filas.length > 0 ? Number(filas[0].total_filas) || 0 : 0;
  return { items: filas, total, pagina, tamano };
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
  const recordsets = await callProc('usp_Cliente_Registrar', {
    nombre: [sql.NVarChar(120), nombre],
    documento: [sql.NVarChar(20), documento],
    limite_credito: [sql.Decimal(12, 2), limite_credito ?? 0],
    id_usuario: [sql.Int, user.id_usuario],
    tipo_documento: [sql.NVarChar(12), tipo_documento ?? null],
    complemento: [sql.NVarChar(5), complemento ?? null],
    razon_social: [sql.NVarChar(150), razon_social ?? null],
    telefono: [sql.NVarChar(30), telefono ?? null],
    direccion: [sql.NVarChar(200), direccion ?? null],
    correo: [sql.NVarChar(100), correo ?? null],
    dias_credito: [sql.Int, dias_credito ?? null],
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
