import sql from 'mssql';
import { env } from './env.js';

let poolPromise = null;

export function getPool() {
  if (poolPromise) return poolPromise;

  const config = {
    server: env.db.server,
    port: env.db.port,
    database: env.db.database,
    user: env.db.user,
    password: env.db.password,
    options: {
      encrypt: env.db.encrypt,
      trustServerCertificate: env.db.trustServerCertificate,
    },
    pool: {
      max: 10,
      min: 0,
      idleTimeoutMillis: 30000,
    },
  };

  if (env.db.instance) {
    config.options.instanceName = env.db.instance;
  }

  poolPromise = new sql.ConnectionPool(config)
    .connect()
    .then((pool) => {
      console.log('[db] Pool de SQL Server conectado');
      return pool;
    })
    .catch((err) => {
      poolPromise = null;
      console.error('[db] Error al conectar a SQL Server:', err?.message || err);
      throw err;
    });

  return poolPromise;
}

export async function closePool() {
  if (poolPromise) {
    const pool = await poolPromise;
    await pool.close();
    poolPromise = null;
    console.log('[db] Pool de SQL Server cerrado');
  }
}

export { sql };
