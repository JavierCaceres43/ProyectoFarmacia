import bcrypt from 'bcryptjs';
import { getPool, sql } from '../config/db.js';
import { env } from '../config/env.js';

const PLACEHOLDER = 'REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION';

// Configura la contraseña inicial del admin de desarrollo despues de un rebuild.
// Idempotente: si el admin ya tiene un hash real, no hace nada.
export async function asegurarAdminInicial() {
  if (!env.adminPassword) return;

  const credenciales = await callProc('usp_Usuario_ObtenerCredencial', {
    usuario: [sql.NVarChar(50), 'admin'],
  });
  const admin = firstRecord(credenciales);

  if (!admin || admin.estado !== 'Habilitado') return;
  if (admin.contrasena_cifrada !== PLACEHOLDER) return;

  const hash = await bcrypt.hash(env.adminPassword, 12);
  await callProc('usp_Usuario_CambiarContrasena', {
    id_usuario: [sql.Int, admin.id_usuario],
    nueva_hash: [sql.NVarChar(255), hash],
    id_usuario_actor: [sql.Int, admin.id_usuario],
    forzar_cambio: [sql.Bit, 0],
  });
  console.log('[auth] Contraseña inicial del admin de desarrollo configurada.');
}

export async function callProc(nombre, parametros = {}, opciones = {}) {
  const pool = opciones.pool || (await getPool());
  const request = pool.request();

  for (const [clave, definicion] of Object.entries(parametros)) {
    const [tipo, valorOriginal] = definicion;
    const valor = opciones.user && /^id_usuario_(admin|actor|consulta)$/.test(clave)
      ? opciones.user.id_usuario
      : valorOriginal;
    request.input(clave, tipo, valor);
  }

  const procedimiento = nombre.startsWith('dbo.') ? nombre : `dbo.${nombre}`;
  const resultado = await request.execute(procedimiento);
  return resultado.recordsets;
}

export function firstRecordset(recordsets) {
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : recordsets || [];
}

export function firstRecord(recordsets) {
  return firstRecordset(recordsets)[0] || null;
}

export { sql };
