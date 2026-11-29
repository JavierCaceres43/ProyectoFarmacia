import {
  listarCajas, registrarCaja, renombrarCaja, deshabilitarCaja, habilitarCaja, eliminarCaja,
  obtenerSesionActual, abrirSesion, cerrarSesion, cerrarSesionForzado,
  registrarMovimiento, consultarMovimientos, actualizarMovimiento, anularMovimiento,
  obtenerSaldoInicialSugerido, obtenerResumenMedios, listarAlertasSesionesAbiertas, listarSesionesCerradas, obtenerComprobanteSesion,
  listarCuentasBancarias, registrarCuentaBancaria, modificarCuentaBancaria, inactivarCuentaBancaria, habilitarCuentaBancaria, eliminarCuentaBancaria,
  listarMediosPago, registrarMedioPago, modificarMedioPago, habilitarMedioPago, eliminarMedioPago,
  listarCuentasContables,
} from './caja.service.js';
import { HttpError } from '../../shared/HttpError.js';

const INT_MAX = 2147483647;

function validarNombre(nombre) {
  if (typeof nombre !== 'string') {
    throw new HttpError(422, 'El nombre es obligatorio.', 'VALIDATION_ERROR');
  }
  const limpio = nombre.trim();
  if (limpio.length < 1 || limpio.length > 50) {
    throw new HttpError(422, 'El nombre debe tener entre 1 y 50 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarId(id, etiqueta = 'id') {
  if (!/^\d+$/.test(String(id ?? ''))) {
    throw new HttpError(422, `El ${etiqueta} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, `El ${etiqueta} está fuera del rango permitido.`, 'VALIDATION_ERROR');
  }
  return numero;
}
function validarMonto(valor, etiqueta, { permitirCero = false } = {}) {
  const n = Number(valor);
  if (!Number.isFinite(n) || (permitirCero ? n < 0 : n <= 0)) {
    throw new HttpError(422, `${etiqueta} debe ser ${permitirCero ? 'mayor o igual a cero' : 'mayor que cero'}.`, 'VALIDATION_ERROR');
  }
  return Math.round(n * 100) / 100;
}

function validarTexto(valor, etiqueta, max, { obligatorio = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (obligatorio) throw new HttpError(422, `${etiqueta} es obligatorio.`, 'VALIDATION_ERROR');
    return null;
  }
  if (typeof valor !== 'string') throw new HttpError(422, `${etiqueta} no es válido.`, 'VALIDATION_ERROR');
  const limpio = valor.trim();
  if (obligatorio && !limpio) throw new HttpError(422, `${etiqueta} es obligatorio.`, 'VALIDATION_ERROR');
  if (limpio.length > max) throw new HttpError(422, `${etiqueta} no debe exceder ${max} caracteres.`, 'VALIDATION_ERROR');
  return limpio || null;
}

export async function getCajas(req, res, next) {
  try {
    const { todas } = req.query;
    if (todas !== undefined && !['true', 'false'].includes(todas)) {
      throw new HttpError(422, 'todas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await listarCajas({ soloActivas: todas !== 'true', user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function postCaja(req, res, next) {
  try {
    const nombre = validarNombre(req.body?.nombre);
    const data = await registrarCaja({ nombre, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function putCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    const nombre = validarNombre(req.body?.nombre);
    await renombrarCaja({ id, nombre, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postDeshabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await deshabilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postHabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await habilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function deleteCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await eliminarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function getSesionActual(req, res, next) {
  try {
    const data = await obtenerSesionActual({ user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postAbrirSesion(req, res, next) {
  try {
    const idCaja = validarId(req.body?.id_caja, 'id de caja');
    const saldoInicial = validarMonto(req.body?.saldo_inicial, 'El saldo inicial', { permitirCero: true });
    const data = await abrirSesion({ idCaja, saldoInicial, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postCerrarSesion(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const saldoContado = validarMonto(req.body?.saldo_contado, 'El saldo contado', { permitirCero: true });
    const explicacion = validarTexto(req.body?.explicacion, 'La explicación', 200, { obligatorio: false });
    const data = await cerrarSesion({ idSesion, saldoContado, explicacion, user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postCerrarSesionForzado(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const saldoContado = validarMonto(req.body?.saldo_contado, 'El saldo contado', { permitirCero: true });
    const motivo = validarTexto(req.body?.motivo, 'El motivo', 200);
    const data = await cerrarSesionForzado({ idSesion, saldoContado, motivo, user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postMovimiento(req, res, next) {
  try {
    const idSesion = validarId(req.body?.id_sesion, 'id de sesión');
    const tipo = validarTexto(req.body?.tipo, 'El tipo', 10);
    if (!['Ingreso', 'Egreso'].includes(tipo)) throw new HttpError(422, 'El tipo debe ser Ingreso o Egreso.', 'VALIDATION_ERROR');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const concepto = validarTexto(req.body?.concepto, 'El concepto', 200);
    const data = await registrarMovimiento({ idSesion, tipo, monto, concepto, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function getMovimientos(req, res, next) {
  try {
    const idSesion = validarId(req.params.idSesion, 'id de sesión');
    const data = await consultarMovimientos({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function putMovimiento(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const concepto = validarTexto(req.body?.concepto, 'El concepto', 200);
    await actualizarMovimiento({ idMovimiento, monto, concepto, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postAnularMovimiento(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento');
    const motivo = validarTexto(req.body?.motivo, 'El motivo', 200);
    await anularMovimiento({ idMovimiento, motivo, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}


export async function getSaldoSugerido(req, res, next) {
  try {
    const idCaja = validarId(req.query?.id_caja, 'id de caja');
    const data = await obtenerSaldoInicialSugerido({ idCaja, user: req.user });
    res.json({ ok: true, data: data || { saldo_sugerido: 0 } });
  } catch (err) { next(err); }
}

export async function getResumenMedios(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const data = await obtenerResumenMedios({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getAlertasSesionesAbiertas(req, res, next) {
  try {
    const data = await listarAlertasSesionesAbiertas({ user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getSesionesCerradas(req, res, next) {
  try {
    const topRaw = req.query?.top;
    const top = topRaw === undefined ? 20 : validarId(topRaw, 'top');
    const data = await listarSesionesCerradas({ top, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getComprobanteSesion(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const data = await obtenerComprobanteSesion({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getCuentasBancarias(req, res, next) {

  try {
    const busqueda = typeof req.query?.busqueda === 'string' ? req.query.busqueda.trim() : undefined;
    res.json({ ok: true, data: await listarCuentasBancarias({ busqueda, user: req.user }) });
  }

  catch (err) { next(err); }

}



export async function postCuentaBancaria(req, res, next) {

  try {

    const banco = validarTexto(req.body?.banco, 'El banco', 80);

    const numero = validarTexto(req.body?.numero, 'El n├║mero de cuenta', 30);

    const moneda = validarTexto(req.body?.moneda, 'La moneda', 3)?.toUpperCase();

    if (!['BOB', 'USD'].includes(moneda)) throw new HttpError(422, 'La moneda debe ser BOB o USD.', 'VALIDATION_ERROR');

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    const data = await registrarCuentaBancaria({ banco, numero, moneda, idCuentaContable, user: req.user });

    res.status(201).json({ ok: true, data: data || null });

  } catch (err) { next(err); }

}



export async function putCuentaBancaria(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de cuenta bancaria');

    const banco = validarTexto(req.body?.banco, 'El banco', 80);

    const numero = validarTexto(req.body?.numero, 'El n├║mero de cuenta', 30);

    const moneda = validarTexto(req.body?.moneda, 'La moneda', 3)?.toUpperCase();

    if (!['BOB', 'USD'].includes(moneda)) throw new HttpError(422, 'La moneda debe ser BOB o USD.', 'VALIDATION_ERROR');

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    await modificarCuentaBancaria({ id, banco, numero, moneda, idCuentaContable, user: req.user });

    res.json({ ok: true, data: null });

  } catch (err) { next(err); }

}



export async function postInactivarCuentaBancaria(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de cuenta bancaria');

    await inactivarCuentaBancaria({ id, user: req.user });

    res.json({ ok: true, data: null });

  } catch (err) { next(err); }

}



export async function getMediosPago(req, res, next) {

  try {

    const { todos, busqueda } = req.query;

    if (todos !== undefined && !['true', 'false'].includes(todos)) throw new HttpError(422, 'todos debe ser true o false.', 'VALIDATION_ERROR');

    const data = await listarMediosPago({ soloHabilitados: todos !== 'true', busqueda: typeof busqueda === 'string' ? busqueda.trim() : undefined, user: req.user });

    res.json({ ok: true, data });

  } catch (err) { next(err); }

}



export async function postMedioPago(req, res, next) {

  try {

    const nombre = validarTexto(req.body?.nombre, 'El nombre', 50);

    const tipo = validarTexto(req.body?.tipo, 'El tipo', 12);

    if (!['Efectivo', 'NoEfectivo'].includes(tipo)) throw new HttpError(422, 'El tipo debe ser Efectivo o NoEfectivo.', 'VALIDATION_ERROR');

    const exigeReferencia = req.body?.exige_referencia === true || req.body?.exige_referencia === 1 || req.body?.exige_referencia === '1';

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    const rawBanco = req.body?.id_cuenta_bancaria;

    const idCuentaBancaria = (rawBanco === null || rawBanco === undefined || rawBanco === '') ? null : validarId(rawBanco, 'id de cuenta bancaria');

    const data = await registrarMedioPago({ nombre, tipo, exigeReferencia, idCuentaContable, idCuentaBancaria, user: req.user });

    res.status(201).json({ ok: true, data: data || null });

  } catch (err) { next(err); }

}



export async function putMedioPago(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de medio de pago');

    const nombre = validarTexto(req.body?.nombre, 'El nombre', 50);

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    await modificarMedioPago({ id, nombre, idCuentaContable, user: req.user });

    res.json({ ok: true, data: null });

  } catch (err) { next(err); }

}



export async function postHabilitarMedioPago(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de medio de pago');

    await habilitarMedioPago({ id, habilitar: true, user: req.user });

    res.json({ ok: true, data: null });

  } catch (err) { next(err); }

}



export async function postDeshabilitarMedioPago(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de medio de pago');

    await habilitarMedioPago({ id, habilitar: false, user: req.user });

    res.json({ ok: true, data: null });

  } catch (err) { next(err); }

}





export async function getCuentasContables(req, res, next) {

  try {

    const { todas } = req.query;

    if (todas !== undefined && !['true','false'].includes(todas)) throw new HttpError(422, 'todas debe ser true o false.', 'VALIDATION_ERROR');

    const data = await listarCuentasContables({ soloActivas: todas !== 'true', user: req.user });

    res.json({ ok: true, data });

  } catch (err) { next(err); }

}


export async function postHabilitarCuentaBancaria(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de cuenta bancaria');
    await habilitarCuentaBancaria({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function deleteCuentaBancaria(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de cuenta bancaria');
    await eliminarCuentaBancaria({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function deleteMedioPago(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de medio de pago');
    await eliminarMedioPago({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}
