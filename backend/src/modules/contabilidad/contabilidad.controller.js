import { HttpError } from '../../shared/HttpError.js';
import * as service from './contabilidad.service.js';

const INT_MAX = 2147483647;
const manejador = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

const TIPOS_CUENTA = new Set(['Activo', 'Pasivo', 'Patrimonio', 'Ingreso', 'Gasto']);
const NATURALEZAS = new Set(['Deudora', 'Acreedora']);
const OPERACIONES_MODELO = new Set([
  'Venta', 'Compra', 'PagoProveedor', 'Gasto', 'CobroCredito',
  'Depreciacion', 'CostoTercero', 'CostoPropio',
]);
const OPERACIONES_GENERABLES = new Set([
  'Venta', 'Compra', 'PagoProveedor', 'Gasto', 'CobroCredito',
  'CostoTercero', 'CostoPropio',
]);
const BASES_MODELO = new Set([
  'TOTAL', 'COSTO', 'CREDITO', 'COBRADO', 'MERCADERIA', 'DURABLE',
  'OTROS', 'MONTO', 'IMPORTE', 'DEPRECIACION',
]);

function fallo(campo, detalle) {
  return new HttpError(422, `El campo ${campo} ${detalle}.`, 'VALIDATION_ERROR');
}

function texto(valor, campo, max, { requerido = true } = {}) {
  if (valor === undefined || valor === null) {
    if (requerido) throw fallo(campo, 'es obligatorio');
    return null;
  }
  if (typeof valor !== 'string') throw fallo(campo, 'debe ser texto');
  const limpio = valor.trim();
  if (requerido && !limpio) throw fallo(campo, 'es obligatorio');
  if (limpio.length > max) throw fallo(campo, `no puede superar ${max} caracteres`);
  return limpio || null;
}

function entero(valor, campo, { min = 1, max = INT_MAX, requerido = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (requerido) throw fallo(campo, 'es obligatorio');
    return null;
  }
  const numero = typeof valor === 'number' ? valor : Number(String(valor).trim());
  if (!Number.isInteger(numero) || numero < min || numero > max) {
    throw fallo(campo, `debe ser un entero entre ${min} y ${max}`);
  }
  return numero;
}

function fecha(valor, campo) {
  const cadena = texto(valor, campo, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(cadena)) throw fallo(campo, 'debe tener el formato AAAA-MM-DD');
  const prueba = new Date(`${cadena}T00:00:00Z`);
  if (Number.isNaN(prueba.getTime()) || prueba.toISOString().slice(0, 10) !== cadena) {
    throw fallo(campo, 'no es una fecha válida');
  }
  return cadena;
}

function fechaOpcional(valor, campo) {
  if (valor === undefined || valor === null || valor === '') return null;
  return fecha(valor, campo);
}

function rangoFechas(desde, hasta) {
  if (desde && hasta && desde > hasta) {
    throw new HttpError(422, 'La fecha "desde" no puede ser posterior a la fecha "hasta".', 'VALIDATION_ERROR');
  }
}

function decimal(valor, campo, { min = 0, requerido = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (requerido) throw fallo(campo, 'es obligatorio');
    return null;
  }
  const numero = typeof valor === 'number' ? valor : Number(String(valor).trim());
  if (!Number.isFinite(numero) || numero < min) throw fallo(campo, `debe ser un número mayor o igual a ${min}`);
  if (numero > 999999999999.99) throw fallo(campo, 'está fuera del rango permitido');
  return Math.round(numero * 100) / 100;
}

function booleano(valor, campo, porDefecto) {
  if (valor === undefined || valor === null || valor === '') return porDefecto;
  if (typeof valor === 'boolean') return valor;
  const normalizado = String(valor).trim().toLowerCase();
  if (['1', 'true', 'si', 'sí'].includes(normalizado)) return true;
  if (['0', 'false', 'no'].includes(normalizado)) return false;
  throw fallo(campo, 'debe ser verdadero o falso');
}

function opcion(valor, campo, opciones) {
  const limpio = texto(valor, campo, 30);
  if (!opciones.has(limpio)) {
    throw fallo(campo, `debe ser uno de: ${[...opciones].join(', ')}`);
  }
  return limpio;
}

function opcionOpcional(valor, campo, opciones) {
  if (valor === undefined || valor === null || valor === '') return null;
  return opcion(valor, campo, opciones);
}

function anioMes(params) {
  return {
    anio: entero(params.anio, 'anio', { min: 2000, max: 2100 }),
    mes: entero(params.mes, 'mes', { min: 1, max: 12 }),
  };
}

function lineasModelo(valor) {
  if (!Array.isArray(valor) || valor.length === 0) {
    throw fallo('lineas', 'debe ser una lista con al menos una línea');
  }
  return valor.map((linea, indice) => ({
    id_cuenta: entero(linea?.id_cuenta, `lineas[${indice}].id_cuenta`, { requerido: false }),
    lado: opcion(linea?.lado, `lineas[${indice}].lado`, new Set(['D', 'H'])),
    base: opcion(linea?.base, `lineas[${indice}].base`, BASES_MODELO),
  }));
}

function lineasAjuste(valor) {
  if (!Array.isArray(valor) || valor.length < 2) {
    throw fallo('lineas', 'debe ser una lista con al menos dos líneas (debe y haber)');
  }
  return valor.map((linea, indice) => ({
    id_cuenta: entero(linea?.id_cuenta, `lineas[${indice}].id_cuenta`),
    debe: decimal(linea?.debe, `lineas[${indice}].debe`, { requerido: false }) ?? 0,
    haber: decimal(linea?.haber, `lineas[${indice}].haber`, { requerido: false }) ?? 0,
  }));
}

// --- Plan de cuentas ------------------------------------------------------

export const getCuentas = manejador(async (req, res) => {
  const data = await service.listarCuentas({
    soloActivas: booleano(req.query.solo_activas, 'solo_activas', true),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postCuenta = manejador(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarCuenta({
    codigo: texto(body.codigo, 'codigo', 20),
    nombre: texto(body.nombre, 'nombre', 100),
    tipo: opcion(body.tipo, 'tipo', TIPOS_CUENTA),
    naturaleza: opcion(body.naturaleza, 'naturaleza', NATURALEZAS),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

export const postBloquearCuenta = manejador(async (req, res) => {
  await service.bloquearCuenta({
    idCuenta: entero(req.params.id, 'id de la cuenta'),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

// --- Modelos contables ----------------------------------------------------

export const getModelos = manejador(async (req, res) => {
  const data = await service.listarModelos({
    tipoOperacion: opcionOpcional(req.query.tipo_operacion, 'tipo_operacion', OPERACIONES_MODELO),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postModelo = manejador(async (req, res) => {
  const body = req.body || {};
  const data = await service.configurarModelo({
    tipoOperacion: opcion(body.tipo_operacion, 'tipo_operacion', OPERACIONES_MODELO),
    lineas: JSON.stringify(lineasModelo(body.lineas)),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

export const postActivarModelo = manejador(async (req, res) => {
  await service.activarModelo({
    idModelo: entero(req.params.id, 'id del modelo'),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

// --- Periodos -------------------------------------------------------------

export const getPeriodos = manejador(async (req, res) => {
  const data = await service.listarPeriodos({
    anio: entero(req.query.anio, 'anio', { min: 2000, max: 2100, requerido: false }),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postCerrarPeriodo = manejador(async (req, res) => {
  await service.cerrarPeriodo({ ...anioMes(req.params), user: req.user });
  res.json({ ok: true, data: null });
});

export const postReabrirPeriodo = manejador(async (req, res) => {
  await service.reabrirPeriodo({
    ...anioMes(req.params),
    motivo: texto(req.body?.motivo, 'motivo', 200),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

// --- Asientos -------------------------------------------------------------

export const getAsientos = manejador(async (req, res) => {
  const desde = fechaOpcional(req.query.desde, 'desde');
  const hasta = fechaOpcional(req.query.hasta, 'hasta');
  rangoFechas(desde, hasta);
  const data = await service.consultarAsientos({
    idAsiento: entero(req.query.id_asiento, 'id_asiento', { requerido: false }),
    desde,
    hasta,
    tipoOrigen: opcionOpcional(req.query.tipo_origen, 'tipo_origen', new Set([
      ...OPERACIONES_MODELO, 'Reversion', 'Ajuste',
    ])),
    idCuenta: entero(req.query.id_cuenta, 'id_cuenta', { requerido: false }),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postGenerarAsiento = manejador(async (req, res) => {
  const body = req.body || {};
  const data = await service.generarAsiento({
    tipoOrigen: opcion(body.tipo_origen, 'tipo_origen', OPERACIONES_GENERABLES),
    idOrigen: entero(body.id_origen, 'id_origen'),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

export const postGenerarPendientes = manejador(async (req, res) => {
  const data = await service.generarPendientes({ user: req.user });
  res.json({ ok: true, data });
});

export const postRevertirAsiento = manejador(async (req, res) => {
  const data = await service.revertirAsiento({
    idAsiento: entero(req.params.id, 'id del asiento'),
    motivo: texto(req.body?.motivo, 'motivo', 200),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

export const postRegistrarAjuste = manejador(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarAjuste({
    fecha: fecha(body.fecha, 'fecha'),
    glosa: texto(body.glosa, 'glosa', 200),
    lineas: JSON.stringify(lineasAjuste(body.lineas)),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

// --- Activos fijos --------------------------------------------------------

export const getActivos = manejador(async (req, res) => {
  const data = await service.listarActivos({
    soloEnUso: booleano(req.query.solo_en_uso, 'solo_en_uso', true),
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const postActivo = manejador(async (req, res) => {
  const body = req.body || {};
  const data = await service.registrarActivo({
    descripcion: texto(body.descripcion, 'descripcion', 150),
    costo: decimal(body.costo, 'costo', { min: 0.01 }),
    fechaAdquisicion: fecha(body.fecha_adquisicion, 'fecha_adquisicion'),
    vidaUtilMeses: entero(body.vida_util_meses, 'vida_util_meses'),
    idDetalleCompra: entero(body.id_detalle_compra, 'id_detalle_compra', { requerido: false }),
    user: req.user,
  });
  res.status(201).json({ ok: true, data: data || null });
});

export const postCalcularDepreciacion = manejador(async (req, res) => {
  const { anio, mes } = anioMes(req.body || {});
  await service.calcularDepreciacion({ anio, mes, user: req.user });
  // El procedimiento no devuelve recordsets: responder con un resultado explícito
  // evita un 201 con `data: null` que la interfaz no puede explicar al usuario.
  res.json({
    ok: true,
    data: { mensaje: `Depreciación de ${mes}/${anio} calculada y contabilizada.` },
  });
});

export const postBajaActivo = manejador(async (req, res) => {
  await service.darBajaActivo({
    idActivo: entero(req.params.id, 'id del activo'),
    motivo: texto(req.body?.motivo, 'motivo', 200),
    user: req.user,
  });
  res.json({ ok: true, data: null });
});

// --- Reportes -------------------------------------------------------------

export const getLibroDiario = manejador(async (req, res) => {
  const desde = fecha(req.query.desde, 'desde');
  const hasta = fecha(req.query.hasta, 'hasta');
  rangoFechas(desde, hasta);
  const data = await service.libroDiario({ desde, hasta, user: req.user });
  res.json({ ok: true, data });
});

export const getLibroMayor = manejador(async (req, res) => {
  const desde = fecha(req.query.desde, 'desde');
  const hasta = fecha(req.query.hasta, 'hasta');
  rangoFechas(desde, hasta);
  const data = await service.libroMayor({
    idCuenta: entero(req.query.id_cuenta, 'id_cuenta'),
    desde,
    hasta,
    user: req.user,
  });
  res.json({ ok: true, data });
});

export const getBalance = manejador(async (req, res) => {
  const desde = fecha(req.query.desde, 'desde');
  const hasta = fecha(req.query.hasta, 'hasta');
  rangoFechas(desde, hasta);
  const data = await service.balanceComprobacion({ desde, hasta, user: req.user });
  res.json({ ok: true, data });
});
