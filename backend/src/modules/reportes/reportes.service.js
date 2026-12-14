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

function rangoFechas(filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  if (desde.getTime() > hasta.getTime()) {
    throw new HttpError(422, 'La fecha inicial no puede ser posterior a la fecha final.', 'VALIDATION_ERROR');
  }
  return { desde, hasta };
}

function diasVencimiento(valor) {
  if (valor === undefined || valor === null || valor === ''
    || (typeof valor === 'string' && valor.trim() === '')) return null;
  const dias = Number(valor);
  if (!Number.isInteger(dias) || dias < 0) {
    throw new HttpError(
      422,
      'Los días de vencimiento deben ser un número entero mayor o igual a 0.',
      'VALIDATION_ERROR',
    );
  }
  return dias;
}

function resultados(recordsets, nombres) {
  return Object.fromEntries(nombres.map((nombre, indice) => [
    nombre,
    Array.isArray(recordsets?.[indice]) ? recordsets[indice] : [],
  ]));
}

export async function reporteVentas(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_Ventas', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return resultados(recordsets, ['porDia', 'porProducto', 'porMedioPago']);
}

export async function reporteCompras(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_Compras', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
    fecha_base: [sql.NVarChar(10), filtros?.fecha_base || 'Factura'],
    estado: [sql.NVarChar(20), filtros?.estado || null],
  }, { user });
  return resultados(recordsets, ['porProveedor', 'porProducto']);
}

export async function reporteInventario(user, filtros) {
  const dias = diasVencimiento(filtros?.dias_vencimiento);
  const recordsets = await callProc('usp_Reporte_Inventario', {
    dias_vencimiento: [sql.Int, dias],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return resultados(recordsets, ['valorizado', 'vencimientos']);
}

export async function antiguedadCobrar(user, filtros) {
  const fechaCorte = fecha(filtros?.fecha_corte, 'La fecha de corte');
  const recordsets = await callProc('usp_Reporte_AntiguedadCobrar', {
    id_usuario: [sql.Int, user.id_usuario],
    fecha_corte: [sql.Date, fechaCorte],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function utilidadProducto(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_UtilidadProducto', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function ventasCliente(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_VentasCliente', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function gastosPeriodo(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_GastosPeriodo', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function cierresCaja(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_CierresCaja', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function ventasCategoria(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_VentasCategoria', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

export async function ventasVendedor(user, filtros) {
  const { desde, hasta } = rangoFechas(filtros);
  const recordsets = await callProc('usp_Reporte_VentasVendedor', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}

// Últimos movimientos de todos los módulos (sin fechas: el más reciente)
export async function ultimosMovimientos(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  if (desde && hasta && desde.getTime() > hasta.getTime()) {
    throw new HttpError(422, 'La fecha inicial no puede ser posterior a la fecha final.', 'VALIDATION_ERROR');
  }
  const recordsets = await callProc('usp_Reporte_UltimosMovimientos', {
    id_usuario: [sql.Int, user.id_usuario],
    desde: [sql.Date, desde || null],
    hasta: [sql.Date, hasta || null],
  }, { user });
  return resultados(recordsets, ['ultimoPorModulo', 'recientes']);
}

export async function comparativoVentas(user, filtros) {
  const periodo1 = rangoFechas({ desde: filtros?.desde1, hasta: filtros?.hasta1 });
  const periodo2 = rangoFechas({ desde: filtros?.desde2, hasta: filtros?.hasta2 });
  const recordsets = await callProc('usp_Reporte_ComparativoVentas', {
    desde1: [sql.Date, periodo1.desde],
    hasta1: [sql.Date, periodo1.hasta],
    desde2: [sql.Date, periodo2.desde],
    hasta2: [sql.Date, periodo2.hasta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return Array.isArray(recordsets?.[0]) ? recordsets[0] : [];
}