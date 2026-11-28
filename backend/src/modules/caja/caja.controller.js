import { listarCajas, registrarCaja, deshabilitarCaja, habilitarCaja, listarCuentasBancarias, registrarCuentaBancaria, modificarCuentaBancaria, inactivarCuentaBancaria, habilitarCuentaBancaria, eliminarCuentaBancaria, listarMediosPago, registrarMedioPago, modificarMedioPago, habilitarMedioPago, eliminarMedioPago, listarCuentasContables } from './caja.service.js';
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

function validarId(id, label='id') {
  if (!/^\d+$/.test(id)) {
    throw new HttpError(422, `El ${label} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, `El ${label} está fuera del rango permitido.`, 'VALIDATION_ERROR');
  }
  return numero;
}
function validarTexto(valor, nombre, max) {
  if (typeof valor !== 'string' || !valor.trim()) throw new HttpError(422, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  const v = valor.trim();
  if (v.length > max) throw new HttpError(422, `${nombre} supera el máximo de ${max} caracteres.`, 'VALIDATION_ERROR');
  return v;
}

export async function getCajas(req, res, next) {
  try {
    const { todas } = req.query;
    if (todas !== undefined && !['true', 'false'].includes(todas)) {
      throw new HttpError(422, 'todas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await listarCajas({
      soloActivas: todas !== 'true',
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postCaja(req, res, next) {
  try {
    const nombre = validarNombre(req.body?.nombre);
    const data = await registrarCaja({ nombre, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await deshabilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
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
