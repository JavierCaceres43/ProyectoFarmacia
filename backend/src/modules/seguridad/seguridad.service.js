import bcrypt from 'bcryptjs';
import { sql } from '../../config/db.js';
import { callProc, firstRecord, firstRecordset } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';
import { validarNuevaContrasena } from '../auth/auth.service.js';

function texto(valor, nombre, maximo) {
  if (typeof valor !== 'string' || !valor.trim() || valor.length > maximo) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

function entero(valor, nombre) {
  const numero = Number(valor);
  if (!Number.isInteger(numero) || numero <= 0 || numero > 2147483647) {
    throw new HttpError(422, `${nombre} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  return numero;
}

export async function obtenerPerfil(user) {
  const [recordsets] = await callProc('usp_Usuario_ObtenerPerfil', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function actualizarPerfil(user, nombre) {
  const nombreValido = texto(nombre, 'El nombre', 100);
  const [recordsets] = await callProc('usp_Usuario_ActualizarPerfil', {
    id_usuario: [sql.Int, user.id_usuario],
    nombre: [sql.NVarChar(100), nombreValido],
    id_usuario_actor: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarUsuarios(user, estado) {
  if (estado !== undefined && estado !== null && !['Habilitado', 'Deshabilitado'].includes(estado)) {
    throw new HttpError(422, 'El estado debe ser Habilitado o Deshabilitado.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Usuario_Listar', {
    estado: [sql.NVarChar(15), estado || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarUsuario(user, datos) {
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const usuario = texto(datos.usuario, 'El usuario', 50);
  const idRol = entero(datos.id_rol, 'El rol');
  const contrasena = validarNuevaContrasena(datos.contrasena);
  const hash = await bcrypt.hash(contrasena, 12);
  const [recordsets] = await callProc('usp_Usuario_Registrar', {
    nombre: [sql.NVarChar(100), nombre],
    usuario: [sql.NVarChar(50), usuario],
    contrasena_cifrada: [sql.NVarChar(255), hash],
    id_rol: [sql.Int, idRol],
    id_usuario_admin: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarUsuario(user, id, datos) {
  const idValido = entero(id, 'El usuario');
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const idRol = entero(datos.id_rol, 'El rol');
  const [recordsets] = await callProc('usp_Usuario_Modificar', {
    id_usuario: [sql.Int, idValido],
    nombre: [sql.NVarChar(100), nombre],
    id_rol: [sql.Int, idRol],
    id_usuario_admin: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function cambiarEstadoUsuario(user, id, habilitar) {
  const idValido = entero(id, 'El usuario');
  const procedimiento = habilitar ? 'usp_Usuario_Habilitar' : 'usp_Usuario_Deshabilitar';
  const [recordsets] = await callProc(procedimiento, {
    id_usuario: [sql.Int, idValido],
    id_usuario_admin: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function restablecerContrasena(user, id, datos) {
  const idValido = entero(id, 'El usuario');
  const contrasena = validarNuevaContrasena(datos.contrasena);
  const hash = await bcrypt.hash(contrasena, 12);
  const [recordsets] = await callProc('usp_Usuario_CambiarContrasena', {
    id_usuario: [sql.Int, idValido],
    nueva_hash: [sql.NVarChar(255), hash],
    id_usuario_actor: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarRoles(user) {
  const [recordsets] = await callProc('usp_Rol_Listar', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarRol(user, datos) {
  const nombre = texto(datos.nombre, 'El nombre del rol', 50);
  const [recordsets] = await callProc('usp_Rol_Registrar', {
    nombre: [sql.NVarChar(50), nombre],
    id_usuario_admin: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarPermisos(user) {
  const [recordsets] = await callProc('usp_Permiso_Listar', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function consultarPermisosRol(user, id) {
  const idValido = entero(id, 'El rol');
  const [recordsets] = await callProc('usp_Rol_ConsultarPermisos', {
    id_rol: [sql.Int, idValido],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function asignarPermisosRol(user, id, datos) {
  const idValido = entero(id, 'El rol');
  if (!Array.isArray(datos.ids_permisos)) {
    throw new HttpError(422, 'La lista de permisos es obligatoria.', 'VALIDATION_ERROR');
  }
  const ids = [...new Set(datos.ids_permisos.map((valor) => entero(valor, 'El permiso')))];
  const [recordsets] = await callProc('usp_Rol_AsignarPermisos', {
    id_rol: [sql.Int, idValido],
    ids_permisos: [sql.NVarChar(sql.MAX), ids.join(',')],
    id_usuario_admin: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}
