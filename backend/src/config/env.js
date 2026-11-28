import dotenv from 'dotenv';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

export const env = {
  port: Number(process.env.PORT || 3000),
  nodeEnv: process.env.NODE_ENV || 'development',
  db: {
    server: process.env.DB_SERVER || 'localhost',
    port: Number(process.env.DB_PORT || 1433),
    instance: process.env.DB_INSTANCE || '',
    database: process.env.DB_NAME || 'FarmaciaMaman',
    user: process.env.DB_USER || '',
    password: process.env.DB_PASSWORD || '',
    encrypt: process.env.DB_ENCRYPT === 'true',
    trustServerCertificate: process.env.DB_TRUST_SERVER_CERTIFICATE === 'true',
  },
  sessionSecret: process.env.SESSION_SECRET || null,
  sessionCookieName: process.env.SESSION_COOKIE_NAME || 'farmacia_session',
  corsOrigin: process.env.CORS_ORIGIN || 'http://localhost:5173',
  processDb: {
    user: process.env.DB_PROCESS_USER || '',
    password: process.env.DB_PROCESS_PASSWORD || '',
  },
  adminPassword: process.env.ADMIN_PASSWORD || '',
};

export function validateEnv() {
  if (!env.db.server) throw new Error('DB_SERVER es obligatorio');
  if (!env.db.database) throw new Error('DB_NAME es obligatorio');
  if (env.nodeEnv === 'production' && !env.sessionSecret) {
    throw new Error('SESSION_SECRET es obligatorio en producción');
  }
}
