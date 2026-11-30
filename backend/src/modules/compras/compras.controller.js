import { HttpError } from '../../shared/HttpError.js';
import * as service from './compras.service.js';

const INT_MAX = 2147483647;
const DESTINOS = new Set(['Mercaderia', 'Suministro', 'Gasto', 'BienDurable']);
const COMPENSACIONES = new Set(['Reembolso', 'NotaCredito', 'Reposicion']);
const COBRADOS_POR = new Set(['Proveedor', 'Tercero', 'Propio']);
const TIPOS_GASTO = new Set(['Operativo', 'CompraInterna']);
const CRITERIOS = new Set(['Valor', 'Cantidad']);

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

function leerDecimal(valor, campo, { min = 0, max = 999999999999.99, requerido = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (requerido) throw error(campo, 'es obligatorio');
    return null;
  }
  const numero = typeof valor === 'number' ? valor : Number(String(valor).trim());
  if (!Number.isFinite(numero) || numero < min || numero > max) {
    throw error(campo, `debe ser un número entre ${min} y ${max}`);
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

function leerTexto(valor, campo, max, { requerido = false } = {}) {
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

function leerOpcion(valor, campo, opciones, defecto = null) {
  const texto = leerTexto(valor, campo, 30);
  if (texto === null) {
    if (defecto !== null) return defecto;
    throw error(campo, 'es obligatorio');
  }
  if (!opciones.has(texto)) throw error(campo, `debe ser uno de: ${[...opciones].join(', ')}`);
  return texto;
}

function leerDetalleCompra(detalle) {
  if (!Array.isArray(detalle) || detalle.length === 0) {
    throw new HttpError(422, 'La compra debe tener al menos un producto.', 'VALIDATION_ERROR');
  }
  const vistos = new Set();
  return detalle.map((linea, indice) => {
    const prefijo = `detalle[${indice}]`;
    const idProducto = leerEntero(linea?.id_producto, `${prefijo}.id_producto`);
    const cantidad = leerEntero(linea?.cantidad, `${prefijo}.cantidad`);
    const costo = leerDecimal(linea?.costo_unitario, `${prefijo}.costo_unitario`, { min: 0 });
    const destino = leerOpcion(linea?.destino ?? 'Mercaderia', `${prefijo}.destino`, DESTINOS);
    if (vistos.has(idProducto)) {
      throw new HttpError(422, 'Un producto no puede repetirse en la misma compra.', 'VALIDATION_ERROR');
    }
    vistos.add(idProducto);
    return { id_producto: idProducto, cantidad, costo_unitario: costo, destino };
  });
}

function leerDetalleRecepcion(detalle) {
  if (!Array.isArray(detalle) || detalle.length === 0) {
    throw new HttpError(422, 'La recepción debe tener al menos una línea.', 'VALIDATION_ERROR');
  }
  return detalle.map((linea, indice) => {
    const prefijo = `detalle[${indice}]`;
    const idDetalle = leerEntero(linea?.id_detalle_compra, `${prefijo}.id_detalle_compra`);
    const cantRecibida = leerEntero(linea?.cant_recibida, `${prefijo}.cant_recibida`, { min: 0 });
    const cantDanada = leerEntero(linea?.cant_danada ?? 0, `${prefijo}.cant_danada`, { min: 0 });
    if (cantDanada > cantRecibida) throw error(`${prefijo}.cant_danada`, 'no puede superar la cantidad recibida');
    return {
      id_detalle_compra: idDetalle,
      cant_recibida: cantRecibida,
      cant_danada: cantDanada,
      numero_lote: leerTexto(linea?.numero_lote, `${prefijo}.numero_lote`, 50),
      fecha_vencimiento: leerFecha(linea?.fecha_vencimiento, `${prefijo}.fecha_vencimiento`, { requerido: false }),
    };
  });
}

function leerDetalleDevolucion(detalle) {
  if (!Array.isArray(detalle) || detalle.length === 0) {
    throw new HttpError(422, 'La devolución debe tener al menos un lote.', 'VALIDATION_ERROR');
  }
  return detalle.map((linea, indice) => {
    const prefijo = `detalle[${indice}]`;
    return {
      id_lote: leerEntero(linea?.id_lote, `${prefijo}.id_lote`),
      cantidad: leerEntero(linea?.cantidad, `${prefijo}.cantidad`),
    };
  });
}

// --- Compras ---------------------------------------------------------------

export const getCompras = manejar(async (req, res) => {
  const idProveedor = leerEntero(req.query.id_proveedor, 'id_proveedor', { requerido: false });
  const desde = leerFecha(req.query.desde, 'desde', { requerido: false });
  const hasta = leerFecha(req.query.hasta, 'hasta', { requerido: false });
  const estado = leerTexto(req.query.estado, 'estado', 20);
  const data = await service.listarCompras({ idProveedor, desde, hasta, estado, user: req.user });
  res.json({ ok: true, data });
});

export const getCompra = manejar(async (req, res) => {
  const id = leerEntero(req.params.id, 'id');
  const data = await service.obtenerCompra({ id, user: req.user });
  res.json({ ok: true, data });
});

export const postCompra = manejar(async (req, res) => {
  const body = req.body || {};
  const condicionPago = leerOpcion(body.condicion_pago, 'condicion_pago', new Set(['Contado', 'Credito']));
  const idMedioPago = leerEntero(body.id_medio_pago, 'id_medio_pago', { requerido: condicionPago === 'Contado' });
  if (condicionPago === 'Credito' && idMedioPago !== null) {
    throw error('id_medio_pago', 'debe omitirse en una compra a crédito');
  }
  const data = await service.registrarCompra({
    idProveedor: leerEntero(body.id_proveedor, 'id_proveedor'),
    fecha: leerFecha(body.fecha, 'fecha'),
    documentoRef: leerTexto(body.documento_ref, 'documento_ref', 50, { requerido: true }),
    condicionPago,
    detalle: leerDetalleCompra(body.detalle),
    idMedioPago,
    referenciaPago: leerTexto(body.referencia_pago, 'referencia_pago', 60),
    idSesion: leerEntero(body.id_sesion, 'id_sesion', { requerido: false }),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

export const postDestino = manejar(async (req, res) => {
  leerEntero(req.params.id, 'id');
  const destino = leerOpcion(req.body?.destino, 'destino', DESTINOS);
  const data = await service.clasificarDestino({
    idDetalle: leerEntero(req.params.idDetalle, 'idDetalle'),
    destino,
    user: req.user,
  });
  res.json({ ok: true, data });
});

// --- Costos adicionales ----------------------------------------------------

export const postCosto = manejar(async (req, res) => {
  const body = req.body || {};
  const cobradoPor = leerOpcion(body.cobrado_por ?? 'Proveedor', 'cobrado_por', COBRADOS_POR);
  const idProveedor = leerEntero(body.id_proveedor, 'id_proveedor', { requerido: cobradoPor === 'Tercero' });
  const idMedio = leerEntero(body.id_medio, 'id_medio', { requerido: cobradoPor === 'Propio' });
  if (cobradoPor !== 'Tercero' && idProveedor !== null) {
    throw error('id_proveedor', 'solo se indica cuando el costo lo cobra un tercero');
  }
  if (cobradoPor !== 'Propio' && idMedio !== null) {
    throw error('id_medio', 'solo se indica cuando el costo lo paga la propia farmacia');
  }
  const data = await service.registrarCosto({
    idCompra: leerEntero(req.params.id, 'id'),
    tipo: leerTexto(body.tipo, 'tipo', 50, { requerido: true }),
    importe: leerDecimal(body.importe, 'importe', { min: 0.01 }),
    fecha: leerFecha(body.fecha, 'fecha'),
    cobradoPor,
    idProveedor,
    idMedio,
    idSesion: leerEntero(body.id_sesion, 'id_sesion', { requerido: false }),
    respaldo: leerTexto(body.respaldo, 'respaldo', 100),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

export const postDistribucion = manejar(async (req, res) => {
  const criterio = leerOpcion(req.body?.criterio, 'criterio', CRITERIOS);
  const data = await service.distribuirCosto({
    idCosto: leerEntero(req.params.id, 'id'),
    criterio,
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postPagoCosto = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.pagarCosto({
    idCosto: leerEntero(req.params.id, 'id'),
    monto: leerDecimal(body.monto, 'monto', { min: 0.01 }),
    fecha: leerFecha(body.fecha, 'fecha'),
    idMedio: leerEntero(body.id_medio, 'id_medio'),
    referencia: leerTexto(body.referencia, 'referencia', 60),
    idSesion: leerEntero(body.id_sesion, 'id_sesion', { requerido: false }),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

// --- Recepción -------------------------------------------------------------

export const postRecepcion = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarRecepcion({
    idCompra: leerEntero(req.params.id, 'id'),
    fecha: leerFecha(body.fecha, 'fecha'),
    detalle: leerDetalleRecepcion(body.detalle),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

export const postConfirmarRecepcion = manejar(async (req, res) => {
  const data = await service.confirmarRecepcion({
    idRecepcion: leerEntero(req.params.id, 'id'),
    user: req.user,
  });
  res.json({ ok: true, data });
});

// --- Pagos, devoluciones y gastos ------------------------------------------

export const postPago = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarPago({
    idCompra: leerEntero(req.params.id, 'id'),
    monto: leerDecimal(body.monto, 'monto', { min: 0.01 }),
    fecha: leerFecha(body.fecha, 'fecha'),
    idMedio: leerEntero(body.id_medio, 'id_medio'),
    referencia: leerTexto(body.referencia, 'referencia', 60),
    idSesion: leerEntero(body.id_sesion, 'id_sesion', { requerido: false }),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

export const postDevolucion = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarDevolucion({
    idCompra: leerEntero(req.params.id, 'id'),
    fecha: leerFecha(body.fecha, 'fecha'),
    motivo: leerTexto(body.motivo, 'motivo', 200, { requerido: true }),
    compensacion: leerOpcion(body.compensacion, 'compensacion', COMPENSACIONES),
    detalle: leerDetalleDevolucion(body.detalle),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

export const postGasto = manejar(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarGasto({
    tipo: leerOpcion(body.tipo, 'tipo', TIPOS_GASTO),
    clasificacion: leerTexto(body.clasificacion, 'clasificacion', 80, { requerido: true }),
    importe: leerDecimal(body.importe, 'importe', { min: 0.01 }),
    fecha: leerFecha(body.fecha, 'fecha'),
    respaldo: leerTexto(body.respaldo, 'respaldo', 100, { requerido: true }),
    idProveedor: leerEntero(body.id_proveedor, 'id_proveedor', { requerido: false }),
    idMedio: leerEntero(body.id_medio, 'id_medio'),
    idSesion: leerEntero(body.id_sesion, 'id_sesion', { requerido: false }),
    user: req.user,
  });
  res.status(201).json({ ok: true, data });
});

// --- Auxiliares (solo lectura) --------------------------------------------

export const getMediosPago = manejar(async (req, res) => {
  const data = await service.listarMediosPago({ user: req.user });
  res.json({ ok: true, data });
});

export const getCajaAbierta = manejar(async (req, res) => {
  const data = await service.obtenerCajaAbierta({ user: req.user });
  res.json({ ok: true, data });
});

export const getProducto = manejar(async (req, res) => {
  const data = await service.obtenerProducto({
    id: leerEntero(req.params.id, 'id'),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getLotes = manejar(async (req, res) => {
  const data = await service.listarLotesProducto({
    idProducto: leerEntero(req.params.idProducto, 'idProducto'),
    incluirAgotados: req.query.incluir_agotados === '1',
    user: req.user,
  });
  res.json({ ok: true, data });
});
