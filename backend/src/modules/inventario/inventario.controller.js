import { HttpError } from '../../shared/HttpError.js';
import * as service from './inventario.service.js';

const INT_MAX = 2147483647;
const TIPOS_AJUSTE = new Set(['AjusteEntrada', 'AjusteSalida']);

const manejar = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

function error(campo, detalle) {
  return new HttpError(422, `El campo ${campo} ${detalle}.`, 'VALIDATION_ERROR');
}

function leerEntero(valor, campo, { min = 1, max = INT_MAX, requerido = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (requerido) throw error(campo, 'es obligatorio');
    return null;
  }
  const numero = typeof valor === 'number' ? valor : Number(String(valor).trim());
  if (!Number.isInteger(numero) || numero < min || numero > max) {
    throw error(campo, `debe ser un número entero entre ${min} y ${max}`);
  }
  return numero;
}

function leerFecha(valor, campo, { requerido = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (requerido) throw error(campo, 'es obligatorio');
    return null;
  }
  const texto = String(valor).trim();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(texto)) throw error(campo, 'debe tener el formato AAAA-MM-DD');
  const fecha = new Date(`${texto}T00:00:00Z`);
  if (Number.isNaN(fecha.getTime()) || fecha.toISOString().slice(0, 10) !== texto) {
    throw error(campo, 'no es una fecha válida');
  }
  return texto;
}

function leerTexto(valor, campo, max, { requerido = true } = {}) {
  if (valor === undefined || valor === null) {
    if (requerido) throw error(campo, 'es obligatorio');
    return null;
  }
  if (typeof valor !== 'string') throw error(campo, 'debe ser texto');
  const limpio = valor.trim();
  if (requerido && !limpio) throw error(campo, 'es obligatorio');
  if (limpio.length > max) throw error(campo, `no puede superar ${max} caracteres`);
  return limpio || null;
}

function leerOpcion(valor, campo, opciones) {
  const texto = leerTexto(valor, campo, 30);
  if (!opciones.has(texto)) throw error(campo, `debe ser uno de: ${[...opciones].join(', ')}`);
  return texto;
}

// --- Consultas -----------------------------------------------------------

export const getExistencias = manejar(async (req, res) => {
  const data = await service.listarExistencias({
    idProducto: leerEntero(req.query.id_producto, 'id_producto', { requerido: false }),
    idCategoria: leerEntero(req.query.id_categoria, 'id_categoria', { requerido: false }),
    soloBajoStock: req.query.solo_bajo_stock === '1',
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getProductos = manejar(async (req, res) => {
  const data = await service.listarProductos({
    texto: leerTexto(req.query.texto, 'texto', 150, { requerido: false }),
    idCategoria: leerEntero(req.query.id_categoria, 'id_categoria', { requerido: false }),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getCategorias = manejar(async (req, res) => {
  const data = await service.listarCategorias({ user: req.user });
  res.json({ ok: true, data });
});

export const getLotes = manejar(async (req, res) => {
  const data = await service.listarLotes({
    idProducto: leerEntero(req.params.idProducto, 'idProducto'),
    incluirAgotados: req.query.incluir_agotados === '1',
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getMovimientos = manejar(async (req, res) => {
  const data = await service.listarMovimientos({
    idProducto: leerEntero(req.query.id_producto, 'id_producto', { requerido: false }),
    idLote: leerEntero(req.query.id_lote, 'id_lote', { requerido: false }),
    desde: leerFecha(req.query.desde, 'desde', { requerido: false }),
    hasta: leerFecha(req.query.hasta, 'hasta', { requerido: false }),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getAlertas = manejar(async (req, res) => {
  const data = await service.listarAlertas({
    dias: leerEntero(req.query.dias, 'dias', { min: 1, max: 3650, requerido: false }),
    user: req.user,
  });
  res.json({ ok: true, data });
});

// --- Operaciones ---------------------------------------------------------

export const postAjuste = manejar(async (req, res) => {
  const body = req.body || {};
  await service.ajustar({
    idLote: leerEntero(body.id_lote, 'id_lote'),
    tipo: leerOpcion(body.tipo, 'tipo', TIPOS_AJUSTE),
    cantidad: leerEntero(body.cantidad, 'cantidad'),
    motivo: leerTexto(body.motivo, 'motivo', 200),
    idAprobador: leerEntero(body.id_aprobador, 'id_aprobador'),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: null });
});

export const postBloquear = manejar(async (req, res) => {
  await service.bloquearLote({
    idLote: leerEntero(req.params.id, 'id'),
    motivo: leerTexto(req.body?.motivo, 'motivo', 200),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

export const postDesbloquear = manejar(async (req, res) => {
  await service.desbloquearLote({
    idLote: leerEntero(req.params.id, 'id'),
    motivo: leerTexto(req.body?.motivo, 'motivo', 200),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

export const postCorregirVencimiento = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.corregirVencimiento({
    idLote: leerEntero(req.params.id, 'id'),
    nuevaFecha: leerFecha(body.nueva_fecha, 'nueva_fecha'),
    motivo: leerTexto(body.motivo, 'motivo', 200),
    user: req.user,
  });
  res.json({ ok: true, data });
});
