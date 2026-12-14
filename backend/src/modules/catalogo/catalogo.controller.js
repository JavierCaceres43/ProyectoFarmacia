import { buscarProductos, obtenerProducto, registrarProducto, modificarProducto, deshabilitarProducto, habilitarProducto, obtenerPorCodigo, listarCodigos, asociarCodigo, reemplazarCodigo, generarQR, sugerirPrecios, listarPresentaciones, registrarPresentacion, modificarPresentacion, deshabilitarPresentacion, habilitarPresentacion, listarCategorias, registrarCategoria, modificarCategoria, deshabilitarCategoria, habilitarCategoria } from './catalogo.service.js';
import { HttpError } from '../../shared/HttpError.js';

const INT_MAX = 2147483647;

function validarNombre(nombre) {
  if (typeof nombre !== 'string') {
    throw new HttpError(422, 'El nombre es obligatorio.', 'VALIDATION_ERROR');
  }
  const limpio = nombre.trim();
  if (limpio.length < 1 || limpio.length > 150) {
    throw new HttpError(422, 'El nombre debe tener entre 1 y 150 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarMarca(marca) {
  if (typeof marca !== 'string') {
    throw new HttpError(422, 'La marca es obligatoria.', 'VALIDATION_ERROR');
  }
  const limpio = marca.trim();
  if (limpio.length < 1 || limpio.length > 100) {
    throw new HttpError(422, 'La marca debe tener entre 1 y 100 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarPresentacion(presentacion) {
  if (typeof presentacion !== 'string') {
    throw new HttpError(422, 'La presentación es obligatoria.', 'VALIDATION_ERROR');
  }
  const limpio = presentacion.trim();
  if (limpio.length < 1 || limpio.length > 100) {
    throw new HttpError(422, 'La presentación debe tener entre 1 y 100 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarId(id) {
  if (!/^\d+$/.test(id)) {
    throw new HttpError(422, 'El id debe ser un número entero positivo.', 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, 'El id está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return numero;
}

function validarDecimalPositivo(valor, nombre, maxDecimales) {
  if (valor === undefined || valor === null) return null;
  const num = Number(valor);
  if (!Number.isFinite(num) || num < 0) {
    throw new HttpError(422, `${nombre} debe ser un número mayor o igual a cero.`, 'VALIDATION_ERROR');
  }
  return num;
}

function validarDecimalMayorCero(valor, nombre) {
  if (valor === undefined || valor === null) {
    throw new HttpError(422, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  }
  const num = Number(valor);
  if (!Number.isFinite(num) || num <= 0) {
    throw new HttpError(422, `${nombre} debe ser mayor que cero.`, 'VALIDATION_ERROR');
  }
  return num;
}

function validarEnteroNoNegativo(valor, nombre) {
  if (valor === undefined || valor === null) return 0;
  if (!/^-?\d+$/.test(String(valor))) {
    throw new HttpError(422, `${nombre} debe ser un número entero.`, 'VALIDATION_ERROR');
  }
  const num = Number(valor);
  if (!Number.isSafeInteger(num) || num < 0) {
    throw new HttpError(422, `${nombre} debe ser mayor o igual a cero.`, 'VALIDATION_ERROR');
  }
  return num;
}

function validarBooleano(valor, nombre) {
  if (valor === undefined || valor === null) return undefined;
  if (valor === true || valor === 'true' || valor === 1 || valor === '1') return true;
  if (valor === false || valor === 'false' || valor === 0 || valor === '0') return false;
  throw new HttpError(422, `${nombre} debe ser true o false.`, 'VALIDATION_ERROR');
}

function validarTextoOpcional(valor, nombre, max) {
  if (valor === undefined || valor === null) return null;
  if (typeof valor !== 'string') {
    throw new HttpError(422, `${nombre} debe ser texto.`, 'VALIDATION_ERROR');
  }
  const limpio = valor.trim();
  if (limpio.length === 0) return null;
  if (limpio.length > max) {
    throw new HttpError(422, `${nombre} debe tener hasta ${max} caracteres.`, 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarIdCategoria(valor) {
  if (!/^\d+$/.test(String(valor))) {
    throw new HttpError(422, 'La categoría debe ser un número entero positivo.', 'VALIDATION_ERROR');
  }
  const num = Number(valor);
  if (!Number.isSafeInteger(num) || num < 1 || num > INT_MAX) {
    throw new HttpError(422, 'La categoría está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return num;
}

// === Productos ===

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

export async function getProducto(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const data = await obtenerProducto({ id, user: req.user });
    if (!data) {
      throw new HttpError(404, 'El producto no existe.', 'NOT_FOUND');
    }
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postProducto(req, res, next) {
  try {
    const body = req.body || {};
    const nombre = validarNombre(body.nombre);
    const marca = validarMarca(body.marca);
    const presentacion = validarPresentacion(body.presentacion);
    const precio_costo = validarDecimalPositivo(body.precio_costo, 'El precio de costo', 4);
    const precio_venta = validarDecimalMayorCero(body.precio_venta, 'El precio de venta');
    const controla_lote = validarBooleano(body.controla_lote, 'controla_lote');
    if (controla_lote === undefined) {
      throw new HttpError(422, 'controla_lote es obligatorio.', 'VALIDATION_ERROR');
    }
    const stock_minimo = validarEnteroNoNegativo(body.stock_minimo, 'stock_minimo');
    const id_categoria = validarIdCategoria(body.id_categoria);

    const precio_minimo_venta = validarDecimalPositivo(body.precio_minimo_venta, 'El precio mínimo de venta', 2);
    const es_fraccionable = validarBooleano(body.es_fraccionable, 'es_fraccionable');
    const unidad_base = validarTextoOpcional(body.unidad_base, 'unidad_base', 30);
    const tipo_dispensacion = validarTextoOpcional(body.tipo_dispensacion, 'tipo_dispensacion', 20);
    const principio_activo = validarTextoOpcional(body.principio_activo, 'principio_activo', 120);
    const concentracion = validarTextoOpcional(body.concentracion, 'concentracion', 60);
    const forma_farmaceutica = validarTextoOpcional(body.forma_farmaceutica, 'forma_farmaceutica', 60);
    const laboratorio = validarTextoOpcional(body.laboratorio, 'laboratorio', 100);
    const registro_sanitario = validarTextoOpcional(body.registro_sanitario, 'registro_sanitario', 40);
    const cadena_frio = validarBooleano(body.cadena_frio, 'cadena_frio');
    const es_medicamento = validarBooleano(body.es_medicamento, 'es_medicamento');

    const data = await registrarProducto({
      nombre, marca, presentacion,
      precio_costo: precio_costo ?? 0,
      precio_venta,
      controla_lote,
      stock_minimo,
      id_categoria,
      precio_minimo_venta,
      es_fraccionable,
      unidad_base,
      tipo_dispensacion,
      principio_activo,
      concentracion,
      forma_farmaceutica,
      laboratorio,
      registro_sanitario,
      cadena_frio,
      es_medicamento,
      user: req.user,
    });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function putProducto(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};
    const nombre = validarNombre(body.nombre);
    const marca = validarMarca(body.marca);
    const presentacion = validarPresentacion(body.presentacion);
    const precio_costo = validarDecimalPositivo(body.precio_costo, 'El precio de costo', 4);
    const precio_venta = validarDecimalMayorCero(body.precio_venta, 'El precio de venta');
    const controla_lote = validarBooleano(body.controla_lote, 'controla_lote');
    if (controla_lote === undefined) {
      throw new HttpError(422, 'controla_lote es obligatorio.', 'VALIDATION_ERROR');
    }
    const stock_minimo = validarEnteroNoNegativo(body.stock_minimo, 'stock_minimo');
    const id_categoria = validarIdCategoria(body.id_categoria);

    const precio_minimo_venta = validarDecimalPositivo(body.precio_minimo_venta, 'El precio mínimo de venta', 2);
    const es_fraccionable = validarBooleano(body.es_fraccionable, 'es_fraccionable');
    const unidad_base = validarTextoOpcional(body.unidad_base, 'unidad_base', 30);
    const tipo_dispensacion = validarTextoOpcional(body.tipo_dispensacion, 'tipo_dispensacion', 20);
    const principio_activo = validarTextoOpcional(body.principio_activo, 'principio_activo', 120);
    const concentracion = validarTextoOpcional(body.concentracion, 'concentracion', 60);
    const forma_farmaceutica = validarTextoOpcional(body.forma_farmaceutica, 'forma_farmaceutica', 60);
    const laboratorio = validarTextoOpcional(body.laboratorio, 'laboratorio', 100);
    const registro_sanitario = validarTextoOpcional(body.registro_sanitario, 'registro_sanitario', 40);
    const cadena_frio = validarBooleano(body.cadena_frio, 'cadena_frio');
    const es_medicamento = validarBooleano(body.es_medicamento, 'es_medicamento');

    await modificarProducto({
      id, nombre, marca, presentacion,
      precio_costo: precio_costo ?? 0,
      precio_venta,
      controla_lote,
      stock_minimo,
      id_categoria,
      precio_minimo_venta,
      es_fraccionable,
      unidad_base,
      tipo_dispensacion,
      principio_activo,
      concentracion,
      forma_farmaceutica,
      laboratorio,
      registro_sanitario,
      cadena_frio,
      es_medicamento,
      user: req.user,
    });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarProducto(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};
    const confirmar = validarBooleano(body.confirmar_con_stock, 'confirmar_con_stock');
    await deshabilitarProducto({
      id,
      confirmar_con_stock: confirmar === true,
      user: req.user,
    });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarProducto(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarProducto({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function getProductoPorCodigo(req, res, next) {
  try {
    const codigo = req.params.codigo;
    if (typeof codigo !== 'string' || codigo.trim().length === 0 || codigo.length > 60) {
      throw new HttpError(422, 'El código debe tener entre 1 y 60 caracteres.', 'VALIDATION_ERROR');
    }
    const data = await obtenerPorCodigo({ codigo: codigo.trim(), user: req.user });
    if (!data) {
      throw new HttpError(404, 'No se encontró un producto con ese código.', 'NOT_FOUND');
    }
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

// === Códigos de barras/QR ===

export async function getCodigos(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const data = await listarCodigos({ id, user: req.user });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postCodigo(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};
    if (typeof body.tipo !== 'string' || body.tipo.trim().length === 0 || body.tipo.trim().length > 20) {
      throw new HttpError(422, 'El tipo debe tener entre 1 y 20 caracteres.', 'VALIDATION_ERROR');
    }
    if (typeof body.codigo !== 'string' || body.codigo.trim().length === 0 || body.codigo.trim().length > 60) {
      throw new HttpError(422, 'El código debe tener entre 1 y 60 caracteres.', 'VALIDATION_ERROR');
    }
    const presentacion = body.presentacion !== undefined ? validarTextoOpcional(body.presentacion, 'presentacion', 100) : null;
    const data = await asociarCodigo({
      id,
      tipo: body.tipo.trim(),
      codigo: body.codigo.trim(),
      presentacion,
      user: req.user,
    });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function putCodigo(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};
    if (typeof body.nuevo_codigo !== 'string' || body.nuevo_codigo.trim().length === 0 || body.nuevo_codigo.trim().length > 60) {
      throw new HttpError(422, 'El nuevo código debe tener entre 1 y 60 caracteres.', 'VALIDATION_ERROR');
    }
    const data = await reemplazarCodigo({
      id,
      nuevo_codigo: body.nuevo_codigo.trim(),
      user: req.user,
    });
    res.json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function postQR(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const data = await generarQR({ id, user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function getSugerenciaPrecios(req, res, next) {
  try {
    const { margen_porc, solo_problemas } = req.query;
    let margen = null;
    if (margen_porc !== undefined) {
      const num = Number(margen_porc);
      if (!Number.isFinite(num) || num < 0 || num > 1000) {
        throw new HttpError(422, 'margen_porc debe ser un número entre 0 y 1000.', 'VALIDATION_ERROR');
      }
      margen = num;
    }
    if (solo_problemas !== undefined && !['true', 'false'].includes(solo_problemas)) {
      throw new HttpError(422, 'solo_problemas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await sugerirPrecios({
      margen_porc: margen,
      solo_problemas: solo_problemas === 'true',
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

// === Presentaciones ===

function validarNombrePresentacion(nombre) {
  if (typeof nombre !== 'string') {
    throw new HttpError(422, 'El nombre de la presentación es obligatorio.', 'VALIDATION_ERROR');
  }
  const limpio = nombre.trim();
  if (limpio.length < 1 || limpio.length > 60) {
    throw new HttpError(422, 'El nombre debe tener entre 1 y 60 caracteres.', 'VALIDATION_ERROR');
  }
  return limpio;
}

function validarFactor(valor) {
  if (!/^\d+$/.test(String(valor))) {
    throw new HttpError(422, 'El factor debe ser un número entero.', 'VALIDATION_ERROR');
  }
  const num = Number(valor);
  if (!Number.isSafeInteger(num) || num < 1 || num > INT_MAX) {
    throw new HttpError(422, 'El factor está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return num;
}

export async function getPresentaciones(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const { solo_habilitadas } = req.query;
    if (solo_habilitadas !== undefined && !['true', 'false'].includes(solo_habilitadas)) {
      throw new HttpError(422, 'solo_habilitadas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await listarPresentaciones({
      id,
      soloHabilitadas: solo_habilitadas === undefined ? true : solo_habilitadas === 'true',
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postPresentacion(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const nombre = validarNombrePresentacion(req.body?.nombre);
    const factor = validarFactor(req.body?.factor);
    await registrarPresentacion({ id, nombre, factor, user: req.user });
    res.status(201).json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function putPresentacion(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const nombre = validarNombrePresentacion(req.body?.nombre);
    const factor = validarFactor(req.body?.factor);
    await modificarPresentacion({ id, nombre, factor, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarPresentacion(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await deshabilitarPresentacion({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarPresentacion(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarPresentacion({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

// === Categorías ===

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
    // Reuse categoria name validation (max 80)
    if (nombre.length > 80) {
      throw new HttpError(422, 'El nombre debe tener hasta 80 caracteres.', 'VALIDATION_ERROR');
    }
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
    if (nombre.length > 80) {
      throw new HttpError(422, 'El nombre debe tener hasta 80 caracteres.', 'VALIDATION_ERROR');
    }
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
