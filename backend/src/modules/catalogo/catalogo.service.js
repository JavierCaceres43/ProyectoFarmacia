import { sql } from '../../config/db.js';
import { callProc, firstRecordset } from '../../shared/callProc.js';

export async function buscarProductos({ texto, idCategoria, soloHabilitados, user }) {
  const [recordsets] = await callProc('usp_Producto_Buscar', {
    texto: [sql.NVarChar(150), texto || null],
    id_categoria: [sql.Int, idCategoria || null],
    solo_habilitados: [sql.Bit, soloHabilitados === undefined ? 1 : (soloHabilitados ? 1 : 0)],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}
