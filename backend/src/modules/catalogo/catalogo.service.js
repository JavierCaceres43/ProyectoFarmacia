import { getPool, sql } from '../../config/db.js';
import { env } from '../../config/env.js';

export async function buscarProductos({ texto, idCategoria, soloHabilitados }) {
  const pool = await getPool();
  const request = pool.request();
  request.input('texto', sql.NVarChar(150), texto || null);
  request.input('id_categoria', sql.Int, idCategoria || null);
  request.input('solo_habilitados', sql.Bit, soloHabilitados === undefined ? 1 : (soloHabilitados ? 1 : 0));
  request.input('id_usuario_consulta', sql.Int, env.defaultConsultaUserId);

  const result = await request.execute('dbo.usp_Producto_Buscar');
  return result.recordset;
}
