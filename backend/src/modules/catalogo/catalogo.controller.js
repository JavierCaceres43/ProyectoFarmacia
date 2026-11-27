import { buscarProductos, listarCategorias, registrarCategoria, modificarCategoria, deshabilitarCategoria, habilitarCategoria } from './catalogo.service.js';
import { HttpError } from '../../shared/HttpError.js';

const INT_MAX = 2147483647;

function validarNombre(nombre) {
  if (typeof nombre !== 'string') {
    throw new HttpError(422, 'El nombre es obligatorio.', 'VALIDATION_ERROR');
  }
  const limpio = nombre.trim();
  if (limpio.length < 1 || limpio.length > 80) {
    throw new HttpError(422, 'El nombre debe tener entre 1 y 80 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarId(id) {
  if (!/^\d+$/.test(id)) {
    throw new HttpError(422, 'El id de la categoría debe ser un número entero positivo.', 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, 'El id de la categoría está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return numero;
}

export async function getProductos(req, res, next) {
  try {
    const { texto, id_categoria, solo_habilitados } = req.query;
    if (texto !== undefined && (typeof texto !== 'string' || texto.length > 150)) {
      throw new HttpError(422, 'El texto de búsqueda debe tener hasta 150 caracteres.', 'VALIDATION_ERROR');
    }
    if (id_categoria !== undefined && !/^\d+$/.test(id_categoria)) {
      throw new HttpError(422, 'La categoría debe ser un número entero positivo.', 'VALIDATION_ERROR');
    }
    const idCategoria = id_categoria === undefined ? null : Number(id_categoria);
    if (idCategoria !== null && (!Number.isSafeInteger(idCategoria) || idCategoria > INT_MAX)) {
      throw new HttpError(422, 'La categoría está fuera del rango permitido.', 'VALIDATION_ERROR');
    }
    if (solo_habilitados !== undefined && !['true', 'false'].includes(solo_habilitados)) {
      throw new HttpError(422, 'solo_habilitados debe ser true o false.', 'VALIDATION_ERROR');
    }

    const data = await buscarProductos({
      texto: texto || null,
      idCategoria,
      soloHabilitados: solo_habilitados === undefined ? true : solo_habilitados === 'true',
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function getCategorias(req, res, next) {
  try {
    const { todas } = req.query;
    if (todas !== undefined && !['true', 'false'].includes(todas)) {
      throw new HttpError(422, 'todas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await listarCategorias({
      todas: todas === 'true',
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postCategoria(req, res, next) {
  try {
    const nombre = validarNombre(req.body?.nombre);
    const data = await registrarCategoria({ nombre, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function putCategoria(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const nombre = validarNombre(req.body?.nombre);
    await modificarCategoria({ id, nombre, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarCategoria(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await deshabilitarCategoria({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarCategoria(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarCategoria({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}
