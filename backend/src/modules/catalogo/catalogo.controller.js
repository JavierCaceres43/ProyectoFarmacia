import { buscarProductos } from './catalogo.service.js';
import { HttpError } from '../../shared/HttpError.js';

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
    if (idCategoria !== null && (!Number.isSafeInteger(idCategoria) || idCategoria > 2147483647)) {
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
