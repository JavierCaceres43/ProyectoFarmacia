import { listarCajas, registrarCaja, deshabilitarCaja, habilitarCaja } from './caja.service.js';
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
