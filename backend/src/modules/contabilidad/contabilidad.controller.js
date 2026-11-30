import {
  listarCuentas,
  libroDiario,
  libroMayor,
  balanceComprobacion,
  listarActivos,
  registrarActivo,
  darDeBajaActivo,
  calcularDepreciacion,
} from './contabilidad.service.js';
import { HttpError } from '../../shared/HttpError.js';

function responder(res, data) {
  res.json({ ok: true, data });
}

function entero(valor, nombre, minimo = 1, maximo = 2147483647) {
  if (valor === undefined || valor === null || valor === '') {
    throw new HttpError(422, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  }
  const numero = Number(valor);
  if (!Number.isInteger(numero) || numero < minimo || numero > maximo) {
    throw new HttpError(422, `${nombre} debe ser un número entero válido.`, 'VALIDATION_ERROR');
  }
  return numero;
}

function enteroOpcional(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  return entero(valor, nombre);
}

function texto(valor, nombre, max) {
  if (typeof valor !== 'string' || !valor.trim() || valor.trim().length > max) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${max} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

function importe(valor, nombre) {
  const numero = Number(valor);
  if (valor === undefined || valor === null || valor === '' || !Number.isFinite(numero)
      || numero <= 0 || numero > 999999999999.99) {
    throw new HttpError(422, `${nombre} debe ser un importe mayor que cero.`, 'VALIDATION_ERROR');
  }
  return Math.round(numero * 100) / 100;
}

function fecha(valor, nombre) {
  if (typeof valor !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(valor)) {
    throw new HttpError(422, `${nombre} debe tener formato AAAA-MM-DD.`, 'VALIDATION_ERROR');
  }
  const fechaValida = new Date(`${valor}T00:00:00Z`);
  if (Number.isNaN(fechaValida.getTime()) || fechaValida.toISOString().slice(0, 10) !== valor) {
    throw new HttpError(422, `${nombre} no es una fecha válida.`, 'VALIDATION_ERROR');
  }
  return valor;
}

function bandera(valor, defecto) {
  if (valor === undefined || valor === null || valor === '') return defecto;
  if (typeof valor === 'boolean') return valor;
  if (valor === 'true' || valor === 1 || valor === '1') return true;
  if (valor === 'false' || valor === 0 || valor === '0') return false;
  throw new HttpError(422, 'La bandera debe ser true o false.', 'VALIDATION_ERROR');
}

function rangoFechas(query) {
  const desde = fecha(query.desde, 'La fecha inicial');
  const hasta = fecha(query.hasta, 'La fecha final');
  if (hasta < desde) {
    throw new HttpError(422, 'La fecha final no puede ser anterior a la inicial.', 'VALIDATION_ERROR');
  }
  return { desde, hasta };
}

export async function getCuentas(req, res, next) {
  try {
    responder(res, await listarCuentas(bandera(req.query.solo_activas, true), req.user));
  } catch (err) {
    next(err);
  }
}

export async function getLibroDiario(req, res, next) {
  try {
    const { desde, hasta } = rangoFechas(req.query);
    responder(res, await libroDiario(desde, hasta, req.user));
  } catch (err) {
    next(err);
  }
}

export async function getLibroMayor(req, res, next) {
  try {
    const { desde, hasta } = rangoFechas(req.query);
    const idCuenta = entero(req.query.id_cuenta, 'La cuenta contable');
    responder(res, await libroMayor(idCuenta, desde, hasta, req.user));
  } catch (err) {
    next(err);
  }
}

export async function getBalance(req, res, next) {
  try {
    const { desde, hasta } = rangoFechas(req.query);
    responder(res, await balanceComprobacion(desde, hasta, req.user));
  } catch (err) {
    next(err);
  }
}

export async function getActivos(req, res, next) {
  try {
    responder(res, await listarActivos(bandera(req.query.solo_en_uso, true), req.user));
  } catch (err) {
    next(err);
  }
}

export async function postActivo(req, res, next) {
  try {
    const data = await registrarActivo({
      descripcion: texto(req.body?.descripcion, 'La descripción', 150),
      costo: importe(req.body?.costo, 'El costo'),
      fechaAdquisicion: fecha(req.body?.fecha_adquisicion, 'La fecha de adquisición'),
      vidaUtilMeses: entero(req.body?.vida_util_meses, 'La vida útil', 1, 1200),
      idDetalleCompra: enteroOpcional(req.body?.id_detalle_compra, 'La línea de compra'),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postBajaActivo(req, res, next) {
  try {
    await darDeBajaActivo(
      entero(req.params.id, 'El activo'),
      texto(req.body?.motivo, 'El motivo', 200),
      req.user,
    );
    responder(res, null);
  } catch (err) {
    next(err);
  }
}

export async function postDepreciacion(req, res, next) {
  try {
    const anio = entero(req.body?.anio, 'El año', 1900, 2100);
    const mes = entero(req.body?.mes, 'El mes', 1, 12);
    await calcularDepreciacion(anio, mes, req.user);
    responder(res, null);
  } catch (err) {
    next(err);
  }
}
