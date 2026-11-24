import sql from 'mssql';
import { env } from './env.js';

let poolPromise = null;
let processPoolPromise = null;

function createConfig(user = env.db.user, password = env.db.password) {
  const config = {
    server: env.db.server,
    port: env.db.port,
    database: env.db.database,
    user,
    password,
    options: {
      encrypt: env.db.encrypt,
      trustServerCertificate: env.db.trustServerCertificate,
      useUTC: false, // SQL Server almacena fecha y hora local sin offset.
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

  return config;
}

function connect(config, label) {
  return new sql.ConnectionPool(config)
    .connect()
    .then((pool) => {
      console.log(`[db] Pool de SQL Server conectado (${label})`);
      return pool;
    })
    .catch((err) => {
      console.error(`[db] Error al conectar a SQL Server (${label}):`, err?.message || err);
      throw err;
    });
}

export function getPool() {
  if (!poolPromise) {
    poolPromise = connect(createConfig(), 'aplicación').catch((err) => {
      poolPromise = null;
      throw err;
    });
  }
  return poolPromise;
}

export function getProcessPool() {
  if (!env.processDb.user || !env.processDb.password) return getPool();
  if (!processPoolPromise) {
    processPoolPromise = connect(
      createConfig(env.processDb.user, env.processDb.password),
      'procesos',
    ).catch((err) => {
      processPoolPromise = null;
      throw err;
    });
  }
  return processPoolPromise;
}

export async function closePool() {
  if (poolPromise) {
    const pool = await poolPromise;
    await pool.close();
    poolPromise = null;
    console.log('[db] Pool de SQL Server cerrado');
  }
  if (processPoolPromise) {
    const pool = await processPoolPromise;
    await pool.close();
    processPoolPromise = null;
    console.log('[db] Pool de procesos cerrado');
  }
}

export { sql };
