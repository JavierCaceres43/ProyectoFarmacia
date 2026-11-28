import app from './app.js';
import { env } from './config/env.js';
import { closePool } from './config/db.js';
import { asegurarAdminInicial } from './shared/callProc.js';

try {
  await asegurarAdminInicial();
} catch (err) {
  console.error('[auth] No se pudo configurar el admin inicial:', err?.message || err);
}

const server = app.listen(env.port, () => {
  console.log(`[server] Backend escuchando en http://localhost:${env.port}`);
});

const shutdown = async () => {
  console.log('[server] Cerrando...');
  server.close();
  await closePool();
  process.exit(0);
};

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
