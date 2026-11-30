import {
  listarCuentas,
  registrarCuenta,
  bloquearCuenta,
  listarModelos,
  configurarModelo,
  activarModelo,
  listarPeriodos,
  cerrarPeriodo,
  reabrirPeriodo,
  consultarAsientos,
  generarAsientosPendientes,
  revertirAsiento,
  registrarAjuste,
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

const TIPOS_CUENTA = ['Activo', 'Pasivo', 'Patrimonio', 'Ingreso', 'Gasto'];
const NATURALEZAS = ['Deudora', 'Acreedora'];
const TIPOS_OPERACION = [
  'Venta', 'Compra', 'PagoProveedor', 'Gasto', 'CobroCredito',
  'Depreciacion', 'CostoTercero', 'CostoPropio',
];
const BASES_MODELO = [
  'COBRADO', 'CREDITO', 'TOTAL', 'COSTO', 'MERCADERIA', 'DURABLE',
  'OTROS', 'MONTO', 'IMPORTE', 'DEPRECIACION',
];
const TIPOS_ASIENTO = [...TIPOS_OPERACION, 'Reversion', 'Ajuste'];

function opcion(valor, nombre, permitidos) {
  const textoValor = valor === undefined || valor === null ? '' : String(valor).trim();
  if (!textoValor) {
    throw new HttpError(422, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  }
  if (!permitidos.includes(textoValor)) {
    throw new HttpError(422, `${nombre} no es válido.`, 'VALIDATION_ERROR');
  }
  return textoValor;
}

function opcionOpcional(valor, nombre, permitidos) {
  if (valor === undefined || valor === null || valor === '') return null;
  return opcion(valor, nombre, permitidos);
}

function anio(valor, nombre) {
  return entero(valor, nombre, 1900, 2100);
}

function anioOpcional(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  return anio(valor, nombre);
}

function fechaOpcional(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  return fecha(valor, nombre);
}

function importeCero(valor, nombre) {
  const numero = Number(valor);
  if (valor === undefined || valor === null || valor === '' || !Number.isFinite(numero)
      || numero < 0 || numero > 999999999999.99) {
    throw new HttpError(422, `${nombre} debe ser un importe válido.`, 'VALIDATION_ERROR');
  }
  return Math.round(numero * 100) / 100;
}

function lineasModelo(valor) {
  if (!Array.isArray(valor) || valor.length === 0) {
    throw new HttpError(422, 'El modelo necesita al menos una línea.', 'VALIDATION_ERROR');
  }
  const lineas = valor.map((linea, indice) => {
    if (!linea || typeof linea !== 'object' || Array.isArray(linea)) {
      throw new HttpError(422, `La línea ${indice + 1} del modelo no es válida.`, 'VALIDATION_ERROR');
    }
    const idCuenta = linea.id_cuenta === undefined || linea.id_cuenta === null || linea.id_cuenta === ''
      ? null : entero(linea.id_cuenta, `La cuenta de la línea ${indice + 1}`);
    return {
      id_cuenta: idCuenta,
      lado: opcion(linea.lado, `El lado de la línea ${indice + 1}`, ['D', 'H']),
      base: opcion(linea.base, `La base de la línea ${indice + 1}`, BASES_MODELO),
    };
  });
  if (!lineas.some((linea) => linea.lado === 'D') || !lineas.some((linea) => linea.lado === 'H')) {
    throw new HttpError(422, 'El modelo debe tener al menos una línea al debe y una al haber.', 'VALIDATION_ERROR');
  }
  return lineas;
}

function lineasAjuste(valor) {
  if (!Array.isArray(valor) || valor.length < 2) {
    throw new HttpError(422, 'Un ajuste necesita al menos dos líneas.', 'VALIDATION_ERROR');
  }
  return valor.map((linea, indice) => {
    if (!linea || typeof linea !== 'object' || Array.isArray(linea)) {
      throw new HttpError(422, `La línea ${indice + 1} del ajuste no es válida.`, 'VALIDATION_ERROR');
    }
    const debe = importeCero(linea.debe, `El debe de la línea ${indice + 1}`);
    const haber = importeCero(linea.haber, `El haber de la línea ${indice + 1}`);
    if ((debe > 0) === (haber > 0)) {
      throw new HttpError(422, `La línea ${indice + 1} debe llevar importe solo en el debe o solo en el haber.`, 'VALIDATION_ERROR');
    }
    return {
      id_cuenta: entero(linea.id_cuenta, `La cuenta de la línea ${indice + 1}`),
      debe,
      haber,
    };
  });
}

export async function postCuenta(req, res, next) {
  try {
    const data = await registrarCuenta({
      codigo: texto(req.body?.codigo, 'El código', 20),
      nombre: texto(req.body?.nombre, 'El nombre', 100),
      tipo: opcion(req.body?.tipo, 'El tipo', TIPOS_CUENTA),
      naturaleza: opcion(req.body?.naturaleza, 'La naturaleza', NATURALEZAS),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postBloquearCuenta(req, res, next) {
  try {
    await bloquearCuenta(entero(req.params.id, 'La cuenta'), req.user);
    responder(res, null);
  } catch (err) {
    next(err);
  }
}

export async function getModelos(req, res, next) {
  try {
    responder(res, await listarModelos(
      opcionOpcional(req.query.tipo_operacion, 'El tipo de operación', TIPOS_OPERACION),
      req.user,
    ));
  } catch (err) {
    next(err);
  }
}

export async function postModelo(req, res, next) {
  try {
    const data = await configurarModelo({
      tipoOperacion: opcion(req.body?.tipo_operacion, 'El tipo de operación', TIPOS_OPERACION),
      lineas: lineasModelo(req.body?.lineas),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postActivarModelo(req, res, next) {
  try {
    await activarModelo(entero(req.params.id, 'El modelo'), req.user);
    responder(res, null);
  } catch (err) {
    next(err);
  }
}

export async function getPeriodos(req, res, next) {
  try {
    responder(res, await listarPeriodos(anioOpcional(req.query.anio, 'El año'), req.user));
  } catch (err) {
    next(err);
  }
}

export async function postCerrarPeriodo(req, res, next) {
  try {
    await cerrarPeriodo(anio(req.params.anio, 'El año'), entero(req.params.mes, 'El mes', 1, 12), req.user);
    responder(res, null);
  } catch (err) {
    next(err);
  }
}

export async function postReabrirPeriodo(req, res, next) {
  try {
    await reabrirPeriodo(
      anio(req.params.anio, 'El año'),
      entero(req.params.mes, 'El mes', 1, 12),
      texto(req.body?.motivo, 'El motivo', 200),
      req.user,
    );
    responder(res, null);
  } catch (err) {
    next(err);
  }
}

export async function getAsientos(req, res, next) {
  try {
    const desde = fechaOpcional(req.query.desde, 'La fecha inicial');
    const hasta = fechaOpcional(req.query.hasta, 'La fecha final');
    if (desde && hasta && hasta < desde) {
      throw new HttpError(422, 'La fecha final no puede ser anterior a la inicial.', 'VALIDATION_ERROR');
    }
    responder(res, await consultarAsientos({
      idAsiento: enteroOpcional(req.query.id_asiento, 'El asiento'),
      desde,
      hasta,
      tipoOrigen: opcionOpcional(req.query.tipo_origen, 'El tipo de origen', TIPOS_ASIENTO),
      idCuenta: enteroOpcional(req.query.id_cuenta, 'La cuenta contable'),
    }, req.user));
  } catch (err) {
    next(err);
  }
}

export async function postGenerarPendientes(req, res, next) {
  try {
    responder(res, await generarAsientosPendientes(req.user));
  } catch (err) {
    next(err);
  }
}

export async function postRevertirAsiento(req, res, next) {
  try {
    const data = await revertirAsiento(
      entero(req.params.id, 'El asiento'),
      texto(req.body?.motivo, 'El motivo', 200),
      req.user,
    );
    responder(res, data || null);
  } catch (err) {
    next(err);
  }
}

export async function postAjuste(req, res, next) {
  try {
    const data = await registrarAjuste({
      fecha: fecha(req.body?.fecha, 'La fecha'),
      glosa: texto(req.body?.glosa, 'La glosa', 200),
      lineas: lineasAjuste(req.body?.lineas),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}
