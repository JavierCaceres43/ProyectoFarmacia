import { sql } from '../../config/db.js';
import { callProc } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';

function fecha(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const fechaValida = new Date(valor);
  if (Number.isNaN(fechaValida.getTime())) {
    throw new HttpError(422, `${nombre} no es una fecha válida.`, 'VALIDATION_ERROR');
  }
  return fechaValida;
}

function resultados(recordsets, nombres) {
  return Object.fromEntries(nombres.map((nombre, indice) => [
    nombre,
    Array.isArray(recordsets?.[indice]) ? recordsets[indice] : [],
  ]));
}

export async function reporteVentas(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  const recordsets = await callProc('usp_Reporte_Ventas', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return resultados(recordsets, ['porDia', 'porProducto', 'porMedioPago']);
}

export async function reporteCompras(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  const recordsets = await callProc('usp_Reporte_Compras', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return resultados(recordsets, ['porProveedor', 'porProducto']);
}

export async function reporteInventario(user, filtros) {
  const diasVencimiento = filtros?.dias_vencimiento ? Number(filtros.dias_vencimiento) : null;
  const recordsets = await callProc('usp_Reporte_Inventario', {
    dias_vencimiento: [sql.Int, diasVencimiento],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return resultados(recordsets, ['valorizado', 'vencimientos']);
}