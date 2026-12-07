import {
  deshabilitarCliente,
  deshabilitarProveedor,
  habilitarCliente,
  habilitarProveedor,
  consultarSaldoCliente,
  consultarSaldoProveedor,
  listarClientes,
  listarPreciosProveedor,
  listarProveedores,
  modificarCliente,
  modificarProveedor,
  registrarCliente,
  registrarPrecioProveedor,
  registrarProveedor,
  buscarProductosPrecio,
} from './proveedores-clientes.service.js';
import { HttpError } from '../../shared/HttpError.js';

const INT_MAX = 2147483647;

function validarId(id) {
  if (!/^\d+$/.test(id)) {
    throw new HttpError(400, 'El id debe ser un número entero positivo.', 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(400, 'El id está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return numero;
}

function textoOpcional(valor, maximo, nombre) {
  if (valor === undefined || valor === null) return null;
  if (typeof valor !== 'string') {
    throw new HttpError(400, `${nombre} debe ser texto.`, 'VALIDATION_ERROR');
  }
  if (valor.length > maximo) {
    throw new HttpError(400, `${nombre} no puede superar ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor;
}

function textoObligatorio(valor, maximo, nombre) {
  if (typeof valor !== 'string') {
    throw new HttpError(400, `${nombre} es obligatorio.`, 'VALIDATION_ERROR');
  }
  const limpio = valor.trim();
  if (limpio.length < 1 || limpio.length > maximo) {
    throw new HttpError(400, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor;
}

function correoValido(valor) {
  if (valor === null || valor === undefined || valor === '') return true;
  if (typeof valor !== 'string') return false;
  if (valor.length > 100) return false;
  if (/\s/.test(valor)) return false;
  const at = valor.indexOf('@');
  if (at <= 0) return false;
  const punto = valor.indexOf('.', at);
  if (punto <= at + 1 || punto === valor.length - 1) return false;
  return true;
}

function validarDiasCredito(valor) {
  if (valor === undefined || valor === null || valor === '') return null;
  if (typeof valor === 'boolean') {
    throw new HttpError(400, 'dias_credito debe ser un número entero.', 'VALIDATION_ERROR');
  }
  if (typeof valor === 'string' && !/^-?\d+$/.test(valor.trim())) {
    throw new HttpError(400, 'dias_credito debe ser un número entero.', 'VALIDATION_ERROR');
  }
  const numero = Number(valor);
  if (!Number.isInteger(numero)) {
    throw new HttpError(400, 'dias_credito debe ser un número entero.', 'VALIDATION_ERROR');
  }
  if (numero < 0 || numero > 365) {
    throw new HttpError(400, 'dias_credito debe estar entre 0 y 365.', 'VALIDATION_ERROR');
  }
  return numero;
}

function validarLimiteCredito(valor) {
  if (valor === undefined || valor === null || valor === '') return 0;
  const numero = Number(valor);
  if (!Number.isFinite(numero)) {
    throw new HttpError(400, 'límite de crédito debe ser un número.', 'VALIDATION_ERROR');
  }
  if (numero < 0) {
    throw new HttpError(400, 'límite de crédito no puede ser negativo.', 'VALIDATION_ERROR');
  }
  return numero;
}

const TIPOS_DOCUMENTO = ['CI', 'NIT', 'CEX', 'PAS', 'OTRO'];

function validarTipoDocumento(valor) {
  if (valor === undefined || valor === null) return null;
  if (typeof valor !== 'string') {
    throw new HttpError(400, 'tipo_documento debe ser texto.', 'VALIDATION_ERROR');
  }
  const limpio = valor.trim().toUpperCase();
  if (limpio === '') return '';
  if (!TIPOS_DOCUMENTO.includes(limpio)) {
    throw new HttpError(
      400,
      'tipo_documento debe ser CI, NIT, CEX, PAS u OTRO.',
      'VALIDATION_ERROR',
    );
  }
  return limpio;
}

function validarEnteroPositivo(valor, nombre) {
  if (!/^\d+$/.test(String(valor))) {
    throw new HttpError(400, `${nombre} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  const numero = Number(valor);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(400, `${nombre} está fuera del rango permitido.`, 'VALIDATION_ERROR');
  }
  return numero;
}

function validarCosto(valor) {
  if (valor === undefined || valor === null || valor === '') {
    throw new HttpError(400, 'El costo es obligatorio.', 'VALIDATION_ERROR');
  }
  const numero = Number(valor);
  if (!Number.isFinite(numero)) {
    throw new HttpError(400, 'El costo debe ser un número.', 'VALIDATION_ERROR');
  }
  if (numero < 0) {
    throw new HttpError(400, 'El costo no puede ser negativo.', 'VALIDATION_ERROR');
  }
  if (numero > 99999999.9999) {
    throw new HttpError(400, 'El costo está fuera del rango permitido.', 'VALIDATION_ERROR');
  }
  return numero;
}

function leerPaginacion(pagina, tamano, tamanoDefecto) {
  let paginaNum = 1;
  if (pagina !== undefined) {
    if (!/^\d+$/.test(String(pagina))) {
      throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
    }
    paginaNum = Number(pagina);
    if (paginaNum < 1) {
      throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
    }
  }

  let tamanoNum = tamanoDefecto;
  if (tamano !== undefined) {
    if (!/^\d+$/.test(String(tamano))) {
      throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
    }
    tamanoNum = Number(tamano);
    if (tamanoNum < 1 || tamanoNum > 100) {
      throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
    }
  }

  return { pagina: paginaNum, tamano: tamanoNum };
}

// ============ Proveedores ============

export async function getProveedores(req, res, next) {
  try {
    const { texto, pagina, tamano, incluirDeshabilitados } = req.query;

    if (texto !== undefined && (typeof texto !== 'string' || texto.length > 150)) {
      throw new HttpError(400, 'El texto de búsqueda debe tener hasta 150 caracteres.', 'VALIDATION_ERROR');
    }

    let paginaNum = 1;
    if (pagina !== undefined) {
      if (!/^\d+$/.test(String(pagina))) {
        throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
      }
      paginaNum = Number(pagina);
      if (paginaNum < 1) {
        throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
      }
    }

    let tamanoNum = 20;
    if (tamano !== undefined) {
      if (!/^\d+$/.test(String(tamano))) {
        throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
      }
      tamanoNum = Number(tamano);
      if (tamanoNum < 1 || tamanoNum > 100) {
        throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
      }
    }

    if (incluirDeshabilitados !== undefined && !['0', '1'].includes(String(incluirDeshabilitados))) {
      throw new HttpError(400, 'incluirDeshabilitados debe ser 0 o 1.', 'VALIDATION_ERROR');
    }

    const data = await listarProveedores({
      texto: texto || null,
      pagina: paginaNum,
      tamano: tamanoNum,
      incluirDeshabilitados: incluirDeshabilitados === undefined ? '0' : String(incluirDeshabilitados),
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postProveedor(req, res, next) {
  try {
    const body = req.body || {};
    const nombre = textoObligatorio(body.nombre, 120, 'nombre');
    const nit = textoObligatorio(body.nit, 20, 'nit');

    const contacto = body.contacto === undefined ? null : textoOpcional(body.contacto, 100, 'contacto');
    const telefono = body.telefono === undefined ? null : textoOpcional(body.telefono, 30, 'telefono');
    const correoRaw = body.correo === undefined ? null : textoOpcional(body.correo, 100, 'correo');
    if (!correoValido(correoRaw)) {
      throw new HttpError(400, 'El correo electrónico no tiene un formato válido.', 'VALIDATION_ERROR');
    }
    const direccion = body.direccion === undefined ? null : textoOpcional(body.direccion, 200, 'direccion');
    const dias_credito = validarDiasCredito(body.dias_credito);

    const data = await registrarProveedor({
      nombre: nombre.trim(),
      nit: nit.trim(),
      contacto: contacto === null ? null : contacto.trim() || null,
      telefono: telefono === null ? null : telefono.trim() || null,
      correo: correoRaw === null ? null : correoRaw.trim() || null,
      direccion: direccion === null ? null : direccion.trim() || null,
      dias_credito,
      user: req.user,
    });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function putProveedor(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};

    if (!Object.prototype.hasOwnProperty.call(body, 'nombre')) {
      throw new HttpError(400, 'nombre es obligatorio.', 'VALIDATION_ERROR');
    }
    if (!Object.prototype.hasOwnProperty.call(body, 'nit')) {
      throw new HttpError(400, 'nit es obligatorio.', 'VALIDATION_ERROR');
    }
    const nombre = textoObligatorio(body.nombre, 120, 'nombre');
    const nit = textoObligatorio(body.nit, 20, 'nit');

    const contacto = Object.prototype.hasOwnProperty.call(body, 'contacto')
      ? textoOpcional(body.contacto, 100, 'contacto')
      : null;
    const telefono = Object.prototype.hasOwnProperty.call(body, 'telefono')
      ? textoOpcional(body.telefono, 30, 'telefono')
      : null;
    let correo = null;
    if (Object.prototype.hasOwnProperty.call(body, 'correo')) {
      correo = textoOpcional(body.correo, 100, 'correo');
      if (!correoValido(correo)) {
        throw new HttpError(400, 'El correo electrónico no tiene un formato válido.', 'VALIDATION_ERROR');
      }
    }
    const direccion = Object.prototype.hasOwnProperty.call(body, 'direccion')
      ? textoOpcional(body.direccion, 200, 'direccion')
      : null;
    const dias_credito = Object.prototype.hasOwnProperty.call(body, 'dias_credito')
      ? validarDiasCredito(body.dias_credito)
      : null;

    await modificarProveedor({
      id,
      nombre: nombre.trim(),
      nit: nit.trim(),
      contacto,
      telefono,
      correo,
      direccion,
      dias_credito,
      user: req.user,
    });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarProveedor(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await deshabilitarProveedor({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarProveedor(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarProveedor({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

// ============ Clientes ============

export async function getClientes(req, res, next) {
  try {
    const { texto, pagina, tamano, incluirDeshabilitados } = req.query;

    if (texto !== undefined && (typeof texto !== 'string' || texto.length > 120)) {
      throw new HttpError(400, 'El texto de búsqueda debe tener hasta 120 caracteres.', 'VALIDATION_ERROR');
    }

    let paginaNum = 1;
    if (pagina !== undefined) {
      if (!/^\d+$/.test(String(pagina))) {
        throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
      }
      paginaNum = Number(pagina);
      if (paginaNum < 1) {
        throw new HttpError(400, 'pagina debe ser un número entero mayor o igual a 1.', 'VALIDATION_ERROR');
      }
    }

    let tamanoNum = 20;
    if (tamano !== undefined) {
      if (!/^\d+$/.test(String(tamano))) {
        throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
      }
      tamanoNum = Number(tamano);
      if (tamanoNum < 1 || tamanoNum > 100) {
        throw new HttpError(400, 'tamano debe ser un número entero entre 1 y 100.', 'VALIDATION_ERROR');
      }
    }

    if (incluirDeshabilitados !== undefined && !['0', '1'].includes(String(incluirDeshabilitados))) {
      throw new HttpError(400, 'incluirDeshabilitados debe ser 0 o 1.', 'VALIDATION_ERROR');
    }

    const data = await listarClientes({
      texto: texto || null,
      pagina: paginaNum,
      tamano: tamanoNum,
      incluirDeshabilitados: incluirDeshabilitados === undefined ? '0' : String(incluirDeshabilitados),
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postCliente(req, res, next) {
  try {
    const body = req.body || {};
    const nombre = textoObligatorio(body.nombre, 120, 'nombre');
    // PRC-04: el documento es opcional; NULL, '' o solo espacios quedan como NULL.
    const documentoTexto = textoOpcional(body.documento, 20, 'documento');
    const documento = documentoTexto === null ? null : documentoTexto.trim() || null;
    const limite_credito = validarLimiteCredito(body.limite_credito);
    const tipo_documento = validarTipoDocumento(body.tipo_documento);
    const complemento = body.complemento === undefined ? null : textoOpcional(body.complemento, 5, 'complemento');
    const razon_social =
      body.razon_social === undefined ? null : textoOpcional(body.razon_social, 150, 'razon_social');
    const telefono = body.telefono === undefined ? null : textoOpcional(body.telefono, 30, 'telefono');
    const direccion = body.direccion === undefined ? null : textoOpcional(body.direccion, 200, 'direccion');
    const correo = body.correo === undefined ? null : textoOpcional(body.correo, 100, 'correo');
    if (!correoValido(correo)) {
      throw new HttpError(400, 'El correo electrónico no tiene un formato válido.', 'VALIDATION_ERROR');
    }
    const dias_credito = validarDiasCredito(body.dias_credito);

    const data = await registrarCliente({
      nombre: nombre.trim(),
      documento,
      limite_credito,
      tipo_documento,
      complemento,
      razon_social,
      telefono,
      direccion,
      correo,
      dias_credito,
      user: req.user,
    });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) {
    next(err);
  }
}

export async function putCliente(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const body = req.body || {};
    const tiene = (campo) => Object.prototype.hasOwnProperty.call(body, campo);

    if (!tiene('nombre')) {
      throw new HttpError(400, 'nombre es obligatorio.', 'VALIDATION_ERROR');
    }
    const nombre = textoObligatorio(body.nombre, 120, 'nombre');
    // PRC-04: el documento es opcional; ausente o '' lo borra (NULL).
    const documentoTexto = tiene('documento') ? textoOpcional(body.documento, 20, 'documento') : null;
    const documento = documentoTexto === null ? null : documentoTexto.trim() || null;
    const limite_credito = validarLimiteCredito(body.limite_credito);

    // Campo ausente = null (el SP conserva); '' = borrar.
    const tipo_documento = tiene('tipo_documento') ? validarTipoDocumento(body.tipo_documento) : null;
    const complemento = tiene('complemento') ? textoOpcional(body.complemento, 5, 'complemento') : null;
    const razon_social = tiene('razon_social') ? textoOpcional(body.razon_social, 150, 'razon_social') : null;
    const telefono = tiene('telefono') ? textoOpcional(body.telefono, 30, 'telefono') : null;
    const direccion = tiene('direccion') ? textoOpcional(body.direccion, 200, 'direccion') : null;
    const correo = tiene('correo') ? textoOpcional(body.correo, 100, 'correo') : null;
    if (!correoValido(correo)) {
      throw new HttpError(400, 'El correo electrónico no tiene un formato válido.', 'VALIDATION_ERROR');
    }
    const dias_credito = tiene('dias_credito') ? validarDiasCredito(body.dias_credito) : null;

    await modificarCliente({
      id,
      nombre: nombre.trim(),
      documento,
      limite_credito,
      tipo_documento,
      complemento,
      razon_social,
      telefono,
      direccion,
      correo,
      dias_credito,
      user: req.user,
    });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postDeshabilitarCliente(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await deshabilitarCliente({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function postHabilitarCliente(req, res, next) {
  try {
    const id = validarId(req.params.id);
    await habilitarCliente({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

// ============ Precios por proveedor ============

export async function getPreciosProveedor(req, res, next) {
  try {
    const { texto, id_producto, incluirDeshabilitados, pagina, tamano } = req.query;

    if (texto !== undefined && (typeof texto !== 'string' || texto.length > 150)) {
      throw new HttpError(400, 'El texto de búsqueda debe tener hasta 150 caracteres.', 'VALIDATION_ERROR');
    }

    let idProductoNum = null;
    if (id_producto !== undefined && id_producto !== '') {
      idProductoNum = validarEnteroPositivo(id_producto, 'id_producto');
    }

    const paginacion = leerPaginacion(pagina, tamano, 20);

    if (incluirDeshabilitados !== undefined && !['0', '1'].includes(String(incluirDeshabilitados))) {
      throw new HttpError(400, 'incluirDeshabilitados debe ser 0 o 1.', 'VALIDATION_ERROR');
    }

    const data = await listarPreciosProveedor({
      texto: texto || null,
      id_producto: idProductoNum,
      incluirDeshabilitados: incluirDeshabilitados === undefined ? '0' : String(incluirDeshabilitados),
      pagina: paginacion.pagina,
      tamano: paginacion.tamano,
      user: req.user,
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function postPrecioProveedor(req, res, next) {
  try {
    const body = req.body || {};
    const id_producto = validarEnteroPositivo(body.id_producto, 'id_producto');
    const id_proveedor = validarEnteroPositivo(body.id_proveedor, 'id_proveedor');
    const ultimo_costo = validarCosto(body.ultimo_costo);

    await registrarPrecioProveedor({ id_producto, id_proveedor, ultimo_costo, user: req.user });
    res.status(201).json({ ok: true, data: null });
  } catch (err) {
    next(err);
  }
}

export async function getProductosPrecio(req, res, next) {
  try {
    const { texto, pagina, tamano } = req.query;

    if (texto !== undefined && (typeof texto !== 'string' || texto.length > 150)) {
      throw new HttpError(400, 'El texto de búsqueda debe tener hasta 150 caracteres.', 'VALIDATION_ERROR');
    }

    const paginacion = leerPaginacion(pagina, tamano, 50);
    const items = await buscarProductosPrecio({
      texto: texto || null,
      pagina: paginacion.pagina,
      tamano: paginacion.tamano,
      user: req.user,
    });
    res.json({ ok: true, data: { items } });
  } catch (err) {
    next(err);
  }
}

// ============ Saldos ============

export async function getSaldoProveedor(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const data = await consultarSaldoProveedor({ id, user: req.user });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}

export async function getSaldoCliente(req, res, next) {
  try {
    const id = validarId(req.params.id);
    const data = await consultarSaldoCliente({ id, user: req.user });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}
