import bcrypt from 'bcryptjs';
import { sql } from '../src/config/db.js';
import { callProc, firstRecord } from '../src/shared/callProc.js';
import { closePool } from '../src/config/db.js';
import { PLACEHOLDER, validarNuevaContrasena } from '../src/modules/auth/auth.service.js';

const usuario = process.env.ADMIN_USER || 'admin';
const contrasena = process.env.ADMIN_PASSWORD;

if (!contrasena) {
  console.error('Defina ADMIN_PASSWORD en el entorno. La contraseña no se guarda en el repositorio.');
  process.exit(1);
}

try {
  validarNuevaContrasena(contrasena);
  const recordsets = await callProc('usp_Usuario_ObtenerCredencial', {
    usuario: [sql.NVarChar(50), usuario],
  });
  const admin = firstRecord(recordsets);

  if (!admin) throw new Error(`No existe el usuario ${usuario}. Ejecute primero la instalación SQL.`);
  if (admin.contrasena_cifrada !== PLACEHOLDER) {
    console.log(`El usuario ${usuario} ya tiene una contraseña configurada; no se sobrescribió.`);
  } else {
    const hash = await bcrypt.hash(contrasena, 12);
    await callProc('usp_Usuario_CambiarContrasena', {
      id_usuario: [sql.Int, admin.id_usuario],
      nueva_hash: [sql.NVarChar(255), hash],
      id_usuario_actor: [sql.Int, admin.id_usuario],
      forzar_cambio: [sql.Bit, 1],
    });
    console.log(`Contraseña inicial de ${usuario} configurada. Deberá cambiarla al ingresar.`);
  }
} catch (err) {
  console.error('No se pudo configurar la administración inicial:', err?.message || err);
  process.exitCode = 1;
} finally {
  await closePool();
}
