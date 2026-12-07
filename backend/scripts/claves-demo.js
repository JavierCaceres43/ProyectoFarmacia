// Asigna una contraseña a los usuarios de los datos de demostración
// (database/demo/datos_demo.sql): demo, demo.cajera, demo.cajero,
// demo.contadora y demo.farmaceutico.
// La contraseña se toma de DEMO_PASSWORD; nunca se guarda en el repositorio.
// Solo toca usuarios que aún no tienen contraseña (hash de marcador).
import bcrypt from 'bcryptjs';
import { sql, closePool } from '../src/config/db.js';
import { callProc, firstRecord } from '../src/shared/callProc.js';
import { validarNuevaContrasena } from '../src/modules/auth/auth.service.js';

const PLACEHOLDER = 'REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION';
const USUARIOS_DEMO = ['demo', 'demo.cajera', 'demo.cajero', 'demo.contadora', 'demo.farmaceutico'];
const contrasena = process.env.DEMO_PASSWORD;

if (!contrasena) {
  console.error('Defina DEMO_PASSWORD en el entorno. La contraseña no se guarda en el repositorio.');
  process.exit(1);
}

try {
  validarNuevaContrasena(contrasena);
  const hash = await bcrypt.hash(contrasena, 12);
  let configurados = 0;
  for (const usuario of USUARIOS_DEMO) {
    const credencial = firstRecord(await callProc('usp_Usuario_ObtenerCredencial', {
      usuario: [sql.NVarChar(50), usuario],
    }));
    if (!credencial) {
      console.log(`- ${usuario}: no existe (¿se cargaron los datos de demostración?).`);
      continue;
    }
    if (credencial.contrasena_cifrada !== PLACEHOLDER) {
      console.log(`- ${usuario}: ya tiene contraseña; no se sobrescribió.`);
      continue;
    }
    // el propio usuario como actor y sin forzar el cambio: es una cuenta de demostración
    await callProc('usp_Usuario_CambiarContrasena', {
      id_usuario: [sql.Int, credencial.id_usuario],
      nueva_hash: [sql.NVarChar(255), hash],
      id_usuario_actor: [sql.Int, credencial.id_usuario],
      forzar_cambio: [sql.Bit, 0],
    });
    configurados += 1;
    console.log(`- ${usuario}: contraseña configurada.`);
  }
  console.log(`Listo: ${configurados} usuario(s) de demostración con contraseña.`);
} catch (err) {
  console.error('No se pudieron configurar las contraseñas de demostración:', err?.message || err);
  process.exitCode = 1;
} finally {
  await closePool();
}
