import bcrypt from 'bcryptjs';
import { sql } from '../../config/db.js';
import { callProc, firstRecord } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';
import { verifySession } from '../../shared/session.js';

const PLACEHOLDER = 'REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION';

function validarTexto(valor, nombre, maximo) {
  if (typeof valor !== 'string' || !valor.trim() || valor.length > maximo) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

export function validarNuevaContrasena(valor) {
  if (typeof valor !== 'string' || valor.length < 8 || valor.length > 128) {
    throw new HttpError(422, 'La contraseña debe tener entre 8 y 128 caracteres.', 'WEAK_PASSWORD');
  }
  return valor;
}

async function obtenerConfiguracionSesion(idUsuario) {
  const recordsets = await callProc('usp_Parametro_ObtenerSesion', {
    id_usuario_consulta: [sql.Int, idUsuario],
  });
  const fila = firstRecord(recordsets);
  return Number(fila?.minutos_inactividad || 15);
}

async function obtenerPermisos(idUsuario) {
  const recordsets = await callProc('usp_Usuario_ListarPermisos', {
    id_usuario_consulta: [sql.Int, idUsuario],
  });
  return (recordsets?.[0] || []).map((fila) => fila.permiso || fila.nombre).filter(Boolean);
}

function usuarioPublico(credencial) {
  return {
    id_usuario: credencial.id_usuario,
    nombre: credencial.nombre,
    usuario: credencial.usuario || credencial.id_usuario,
    estado: credencial.estado,
    id_rol: credencial.id_rol,
    rol: credencial.rol,
    debe_cambiar_clave: Boolean(credencial.debe_cambiar_clave),
  };
}

export async function login({ usuario, contrasena }) {
  const nombreUsuario = validarTexto(usuario, 'El usuario', 50);
  if (typeof contrasena !== 'string' || !contrasena || contrasena.length > 128) {
    throw new HttpError(422, 'La contraseña es obligatoria y debe tener hasta 128 caracteres.', 'VALIDATION_ERROR');
  }

  const recordsets = await callProc('usp_Usuario_ObtenerCredencial', {
    usuario: [sql.NVarChar(50), nombreUsuario],
  });
  const credencial = firstRecord(recordsets);

  if (!credencial || credencial.estado !== 'Habilitado') {
    throw new HttpError(401, 'Usuario o contraseña incorrectos.', 'INVALID_CREDENTIALS');
  }
  if (credencial.bloqueado) {
    throw new HttpError(423, 'La cuenta está bloqueada temporalmente.', 'ACCOUNT_LOCKED');
  }

  const coincide = await bcrypt.compare(contrasena, credencial.contrasena_cifrada);
  if (!coincide) {
    const [ingreso] = await callProc('usp_Usuario_RegistrarIngreso', {
      id_usuario: [sql.Int, credencial.id_usuario],
      exitoso: [sql.Bit, 0],
    });
    const resultado = firstRecord(ingreso);
    throw new HttpError(
      resultado?.bloqueado ? 423 : 401,
      resultado?.bloqueado ? 'La cuenta está bloqueada temporalmente.' : 'Usuario o contraseña incorrectos.',
      resultado?.bloqueado ? 'ACCOUNT_LOCKED' : 'INVALID_CREDENTIALS',
    );
  }

  await callProc('usp_Usuario_RegistrarIngreso', {
    id_usuario: [sql.Int, credencial.id_usuario],
    exitoso: [sql.Bit, 1],
  });

  const permisos = await obtenerPermisos(credencial.id_usuario);
  const minutos = await obtenerConfiguracionSesion(credencial.id_usuario);
  const usuarioSesion = { ...usuarioPublico(credencial), usuario: nombreUsuario };

  return { usuario: usuarioSesion, permisos, minutos_inactividad: minutos };
}

export async function obtenerSesion(user) {
  const recordsets = await callProc('usp_Usuario_ObtenerPerfil', {
    id_usuario_consulta: [sql.Int, user.id_usuario],
  });
  const perfil = firstRecord(recordsets);
  if (!perfil) throw new HttpError(401, 'La sesión ya no está autorizada.', 'SESSION_REVOKED');

  const minutos = await obtenerConfiguracionSesion(user.id_usuario);
  return {
    usuario: { ...perfil, usuario: user.usuario, debe_cambiar_clave: user.debe_cambiar_clave },
    permisos: user.permisos,
    minutos_inactividad: minutos,
  };
}

export async function cambiarContrasena(user, { actual, nueva }) {
  validarTexto(actual, 'La contraseña actual', 128);
  const nuevaContrasena = validarNuevaContrasena(nueva);

  const [credenciales] = await callProc('usp_Usuario_ObtenerCredencial', {
    usuario: [sql.NVarChar(50), user.usuario],
  });
  const credencial = firstRecord(credenciales);
  if (!credencial || !(await bcrypt.compare(actual, credencial.contrasena_cifrada))) {
    throw new HttpError(422, 'La contraseña actual no es correcta.', 'INVALID_CURRENT_PASSWORD');
  }

  const hash = await bcrypt.hash(nuevaContrasena, 12);
  await callProc('usp_Usuario_CambiarContrasena', {
    id_usuario: [sql.Int, user.id_usuario],
    nueva_hash: [sql.NVarChar(255), hash],
    id_usuario_actor: [sql.Int, user.id_usuario],
  });

  const minutos = await obtenerConfiguracionSesion(user.id_usuario);
  return {
    usuario: { ...user, debe_cambiar_clave: false },
    permisos: user.permisos,
    minutos_inactividad: minutos,
  };
}

export async function cerrarSesion(token) {
  if (!token) return;
  try {
    const sesion = verifySession(token);
    await callProc('usp_Usuario_CerrarSesion', {
      id_usuario: [sql.Int, Number(sesion.sub)],
    });
  } catch (err) {
    if (err?.name === 'JsonWebTokenError' || err?.name === 'TokenExpiredError') return;
    throw err;
  }
}

export { PLACEHOLDER };
