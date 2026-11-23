import { getPool, sql } from '../../config/db.js';

export async function health(req, res) {
  res.json({ ok: true, status: 'ok', timestamp: new Date().toISOString() });
}

export async function healthDatabase(req, res, next) {
  try {
    const pool = await getPool();
    const result = await pool.request().query('SELECT 1 AS ok');
    res.json({
      ok: true,
      database: 'connected',
      server: process.env.DB_SERVER,
      name: process.env.DB_NAME,
      result: result.recordset[0],
    });
  } catch (err) {
    next(err);
  }
}
