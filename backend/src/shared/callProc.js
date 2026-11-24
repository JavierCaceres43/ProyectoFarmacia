import { getPool, sql } from '../config/db.js';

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
