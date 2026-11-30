import {
  listarCajas,
  registrarCaja,
  deshabilitarCaja,
  habilitarCaja,
  listarSesiones,
  abrirSesion,
  cerrarSesion,
  consultarMovimientos,
  registrarMovimiento,
  listarMediosPago,
  registrarMedioPago,
  habilitarMedioPago,
  listarCuentasBancarias,
  registrarCuentaBancaria,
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

function validarId(id) {
  if (!/^\d+$/.test(id)) {
    throw new HttpError(422, 'El id de la caja debe ser un número entero positivo.', 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, 'El id de la caja está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return numero;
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

function validarOpcional(valor, nombre, max, permitido = null) {
  if (valor === undefined || valor === null || valor === '') return null;
  const texto = String(valor).trim();
  if (texto.length > max) {
    throw new HttpError(422, `${nombre} debe tener hasta ${max} caracteres.`, 'VALIDATION_ERROR');
  }
  if (permitido && !permitido.includes(texto)) {
    throw new HttpError(422, `${nombre} no es válido.`, 'VALIDATION_ERROR');
  }
  return typeof valor === 'string' ? texto : valor;
}

function validarTexto(valor, nombre, max) {
  const limpio = validarOpcional(valor, nombre, max);
  if (!limpio) {
    throw new HttpError(422, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarImporte(valor, nombre, permitirCero = false) {
  const numero = Number(valor);
  if (valor === undefined || valor === null || valor === '' || !Number.isFinite(numero)) {
    throw new HttpError(422, `${nombre} debe ser un número.`, 'VALIDATION_ERROR');
  }
  if (numero < 0 || (!permitirCero && numero === 0) || numero > 999999999999.99) {
    throw new HttpError(422, `${nombre} está fuera del rango permitido.`, 'VALIDATION_ERROR');
  }
  return Math.round(numero * 100) / 100;
}

function validarFecha(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  if (typeof valor !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(valor)) {
    throw new HttpError(422, `${nombre} debe tener formato AAAA-MM-DD.`, 'VALIDATION_ERROR');
  }
  const fecha = new Date(`${valor}T00:00:00Z`);
  if (Number.isNaN(fecha.getTime()) || fecha.toISOString().slice(0, 10) !== valor) {
    throw new HttpError(422, `${nombre} no es una fecha válida.`, 'VALIDATION_ERROR');
  }
  return valor;
}

function validarBandera(valor, nombre, defecto = false) {
  if (valor === undefined || valor === null || valor === '') return defecto;
  if (typeof valor === 'boolean') return valor;
  if (valor === 'true' || valor === 1 || valor === '1') return true;
  if (valor === 'false' || valor === 0 || valor === '0') return false;
  throw new HttpError(422, `${nombre} debe ser true o false.`, 'VALIDATION_ERROR');
}

export async function getSesiones(req, res, next) {
  try {
    const desde = validarFecha(req.query.desde, 'La fecha inicial');
    const hasta = validarFecha(req.query.hasta, 'La fecha final');
    if (desde && hasta && hasta < desde) {
      throw new HttpError(422, 'La fecha final no puede ser anterior a la inicial.', 'VALIDATION_ERROR');
    }
    const data = await listarSesiones({
      idCaja: validarOpcional(req.query.id_caja, 'El id de la caja', 10) === null
        ? null : validarId(String(req.query.id_caja)),
      idUsuario: validarOpcional(req.query.id_usuario, 'El id del usuario', 10) === null
        ? null : validarId(String(req.query.id_usuario)),
      desde,
      hasta,
    }, req.user);
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postSesion(req, res, next) {
  try {
    const data = await abrirSesion({
      idCaja: validarId(req.body?.id_caja),
      saldoInicial: validarImporte(req.body?.saldo_inicial, 'El saldo inicial', true),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postCerrarSesion(req, res, next) {
  try {
    const data = await cerrarSesion({
      idSesion: validarId(req.params.id),
      saldoContado: validarImporte(req.body?.saldo_contado, 'El saldo contado', true),
      explicacion: validarOpcional(req.body?.explicacion, 'La explicación', 200),
    }, req.user);
    res.json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function getMovimientos(req, res, next) {
  try {
    const data = await consultarMovimientos(validarId(req.params.id), req.user);
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postMovimiento(req, res, next) {
  try {
    const data = await registrarMovimiento({
      idSesion: validarId(req.params.id),
      tipo: validarTexto(req.body?.tipo, 'El tipo', 10),
      monto: validarImporte(req.body?.monto, 'El monto'),
      concepto: validarTexto(req.body?.concepto, 'El concepto', 200),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function getMediosPago(req, res, next) {
  try {
    const data = await listarMediosPago(
      validarBandera(req.query.solo_habilitados, 'solo_habilitados', true),
      req.user,
    );
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postMedioPago(req, res, next) {
  try {
    const tipo = validarTexto(req.body?.tipo, 'El tipo', 12);
    if (!['Efectivo', 'NoEfectivo'].includes(tipo)) {
      throw new HttpError(422, 'El tipo debe ser Efectivo o NoEfectivo.', 'VALIDATION_ERROR');
    }
    const data = await registrarMedioPago({
      nombre: validarTexto(req.body?.nombre, 'El nombre', 50),
      tipo,
      exigeReferencia: validarBandera(req.body?.exige_referencia, 'exige_referencia'),
      idCuentaContable: validarId(req.body?.id_cuenta_contable),
      idCuentaBancaria: validarOpcional(req.body?.id_cuenta_bancaria, 'La cuenta bancaria', 10) === null
        ? null : validarId(String(req.body.id_cuenta_bancaria)),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarMedioPago(req, res, next) {
  try {
    const habilitar = validarBandera(req.body?.habilitar, 'habilitar');
    await habilitarMedioPago(validarId(req.params.id), habilitar, req.user);
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function getCuentasBancarias(req, res, next) {
  try {
    res.json({ ok: true, data: await listarCuentasBancarias(req.user) });
  } catch (err) {
    next(err);
  }
}

export async function postCuentaBancaria(req, res, next) {
  try {
    const moneda = validarTexto(req.body?.moneda, 'La moneda', 3);
    if (!['BOB', 'USD'].includes(moneda)) {
      throw new HttpError(422, 'La moneda debe ser BOB o USD.', 'VALIDATION_ERROR');
    }
    const data = await registrarCuentaBancaria({
      banco: validarTexto(req.body?.banco, 'El banco', 80),
      numero: validarTexto(req.body?.numero, 'El número de cuenta', 30),
      moneda,
      idCuentaContable: validarId(req.body?.id_cuenta_contable),
    }, req.user);
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}
