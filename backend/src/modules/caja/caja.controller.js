import {
  listarCajas, registrarCaja, renombrarCaja, deshabilitarCaja, habilitarCaja, eliminarCaja,
  obtenerSesionActual, abrirSesion, cerrarSesion, cerrarSesionForzado,
  registrarMovimiento, consultarMovimientos, actualizarMovimiento, anularMovimiento,
  obtenerSaldoInicialSugerido, obtenerResumenMedios, listarAlertasSesionesAbiertas, listarSesionesCerradas, obtenerComprobanteSesion,
  listarCuentasBancarias, registrarCuentaBancaria, modificarCuentaBancaria, inactivarCuentaBancaria, habilitarCuentaBancaria, eliminarCuentaBancaria,
  listarMediosPago, registrarMedioPago, modificarMedioPago, habilitarMedioPago, eliminarMedioPago,
  listarCuentasContables,
  reporteCajaDiario, reporteDiferenciasCaja, reporteResumenMediosPago,
  listarMovimientosBancarios, registrarMovimientoBancario, depositarDesdeCaja,
  anularMovimientoBancario, conciliarMovimientoBancario, saldoMovimientoBancario,
  transferirMovimientoBancario, resumenFinanciero,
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

function validarId(id, etiqueta = 'id') {
  if (!/^\d+$/.test(String(id ?? ''))) {
    throw new HttpError(422, `El ${etiqueta} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  const numero = Number(id);
  if (!Number.isSafeInteger(numero) || numero < 1 || numero > INT_MAX) {
    throw new HttpError(422, `El ${etiqueta} está fuera del rango permitido.`, 'VALIDATION_ERROR');
  }
  return numero;
}
function validarMonto(valor, etiqueta, { permitirCero = false } = {}) {
  const n = Number(valor);
  if (!Number.isFinite(n) || (permitirCero ? n < 0 : n <= 0)) {
    throw new HttpError(422, `${etiqueta} debe ser ${permitirCero ? 'mayor o igual a cero' : 'mayor que cero'}.`, 'VALIDATION_ERROR');
  }
  return Math.round(n * 100) / 100;
}

function validarTexto(valor, etiqueta, max, { obligatorio = true } = {}) {
  if (valor === undefined || valor === null || valor === '') {
    if (obligatorio) throw new HttpError(422, `${etiqueta} es obligatorio.`, 'VALIDATION_ERROR');
    return null;
  }
  if (typeof valor !== 'string') throw new HttpError(422, `${etiqueta} no es válido.`, 'VALIDATION_ERROR');
  const limpio = valor.trim();
  if (obligatorio && !limpio) throw new HttpError(422, `${etiqueta} es obligatorio.`, 'VALIDATION_ERROR');
  if (limpio.length > max) throw new HttpError(422, `${etiqueta} no debe exceder ${max} caracteres.`, 'VALIDATION_ERROR');
  return limpio || null;
}

function validarSaldoInicialOpt(valor) {
  if (valor === undefined || valor === null || valor === '') return 0;
  return validarMonto(valor, 'El saldo inicial', { permitirCero: true });
}

function validarBusqueda(valor, etiqueta, max) {
  if (valor === undefined || valor === null || typeof valor !== 'string') return undefined;
  const limpio = valor.trim();
  if (limpio.length > max) throw new HttpError(422, `${etiqueta} no debe exceder ${max} caracteres.`, 'VALIDATION_ERROR');
  return limpio || undefined;
}

function validarClaveIdempotencia(valor) {
  if (valor === undefined || valor === null) return undefined;
  if (typeof valor !== 'string') throw new HttpError(422, 'La clave de idempotencia no es válida.', 'VALIDATION_ERROR');
  const clave = valor.trim();
  if (!/^[A-Za-z0-9._:-]{1,100}$/.test(clave)) {
    throw new HttpError(422, 'La clave de idempotencia debe tener entre 1 y 100 caracteres y usar solo letras, números, punto, guion, guion bajo o dos puntos.', 'VALIDATION_ERROR');
  }
  return clave;
}

function leerClaveIdempotencia(req) {
  const cabecera = req.get?.('Idempotency-Key');
  return validarClaveIdempotencia(
    cabecera === undefined || cabecera === null ? req.body?.clave_idempotencia : cabecera,
  );
}

export async function getCajas(req, res, next) {
  try {
    const { todas } = req.query;
    if (todas !== undefined && !['true', 'false'].includes(todas)) {
      throw new HttpError(422, 'todas debe ser true o false.', 'VALIDATION_ERROR');
    }
    const data = await listarCajas({ soloActivas: todas !== 'true', user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function postCaja(req, res, next) {
  try {
    const nombre = validarNombre(req.body?.nombre);
    const data = await registrarCaja({ nombre, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function putCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    const nombre = validarNombre(req.body?.nombre);
    await renombrarCaja({ id, nombre, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postDeshabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await deshabilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postHabilitarCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await habilitarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function deleteCaja(req, res, next) {
  try {
    const id = validarId(req.params.id, 'id de la caja');
    await eliminarCaja({ id, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function getSesionActual(req, res, next) {
  try {
    const data = await obtenerSesionActual({ user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postAbrirSesion(req, res, next) {
  try {
    const idCaja = validarId(req.body?.id_caja, 'id de caja');
    const saldoInicial = validarMonto(req.body?.saldo_inicial, 'El saldo inicial', { permitirCero: true });
    const data = await abrirSesion({ idCaja, saldoInicial, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postCerrarSesion(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const saldoContado = validarMonto(req.body?.saldo_contado, 'El saldo contado', { permitirCero: true });
    const explicacion = validarTexto(req.body?.explicacion, 'La explicación', 200, { obligatorio: false });
    const data = await cerrarSesion({ idSesion, saldoContado, explicacion, user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postCerrarSesionForzado(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const saldoContado = validarMonto(req.body?.saldo_contado, 'El saldo contado', { permitirCero: true });
    const motivo = validarTexto(req.body?.motivo, 'El motivo', 200);
    const data = await cerrarSesionForzado({ idSesion, saldoContado, motivo, user: req.user });
    res.json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postMovimiento(req, res, next) {
  try {
    const idSesion = validarId(req.body?.id_sesion, 'id de sesión');
    const tipo = validarTexto(req.body?.tipo, 'El tipo', 10);
    if (!['Ingreso', 'Egreso'].includes(tipo)) throw new HttpError(422, 'El tipo debe ser Ingreso o Egreso.', 'VALIDATION_ERROR');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const concepto = validarTexto(req.body?.concepto, 'El concepto', 200);
    const data = await registrarMovimiento({ idSesion, tipo, monto, concepto, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function getMovimientos(req, res, next) {
  try {
    const idSesion = validarId(req.params.idSesion, 'id de sesión');
    const data = await consultarMovimientos({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function putMovimiento(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const concepto = validarTexto(req.body?.concepto, 'El concepto', 200);
    await actualizarMovimiento({ idMovimiento, monto, concepto, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postAnularMovimiento(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento');
    const motivo = validarTexto(req.body?.motivo, 'El motivo', 200);
    await anularMovimiento({ idMovimiento, motivo, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}


export async function getSaldoSugerido(req, res, next) {
  try {
    const idCaja = validarId(req.query?.id_caja, 'id de caja');
    const data = await obtenerSaldoInicialSugerido({ idCaja, user: req.user });
    res.json({ ok: true, data: data || { saldo_sugerido: 0 } });
  } catch (err) { next(err); }
}

export async function getResumenMedios(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const data = await obtenerResumenMedios({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getAlertasSesionesAbiertas(req, res, next) {
  try {
    const data = await listarAlertasSesionesAbiertas({ user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getSesionesCerradas(req, res, next) {
  try {
    const topRaw = req.query?.top;
    const top = topRaw === undefined ? 20 : validarId(topRaw, 'top');
    const data = await listarSesionesCerradas({ top, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getComprobanteSesion(req, res, next) {
  try {
    const idSesion = validarId(req.params.id, 'id de sesión');
    const data = await obtenerComprobanteSesion({ idSesion, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getCuentasBancarias(req, res, next) {

  try {
    const busqueda = validarBusqueda(req.query?.busqueda, 'La búsqueda', 80);
    res.json({ ok: true, data: await listarCuentasBancarias({ busqueda, user: req.user }) });
  }

  catch (err) { next(err); }

}



export async function postCuentaBancaria(req, res, next) {

  try {

    const banco = validarTexto(req.body?.banco, 'El banco', 80);

    const numero = validarTexto(req.body?.numero, 'El número de cuenta', 30);

    const moneda = validarTexto(req.body?.moneda, 'La moneda', 3)?.toUpperCase();

    if (!['BOB', 'USD'].includes(moneda)) throw new HttpError(422, 'La moneda debe ser BOB o USD.', 'VALIDATION_ERROR');

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    const saldoInicial = validarSaldoInicialOpt(req.body?.saldo_inicial);

    const data = await registrarCuentaBancaria({ banco, numero, moneda, idCuentaContable, saldoInicial, user: req.user });

    res.status(201).json({ ok: true, data: data || null });

  } catch (err) { next(err); }

}



export async function putCuentaBancaria(req, res, next) {

  try {

    const id = validarId(req.params.id, 'id de cuenta bancaria');

    const banco = validarTexto(req.body?.banco, 'El banco', 80);

    const numero = validarTexto(req.body?.numero, 'El número de cuenta', 30);

    const moneda = validarTexto(req.body?.moneda, 'La moneda', 3)?.toUpperCase();

    if (!['BOB', 'USD'].includes(moneda)) throw new HttpError(422, 'La moneda debe ser BOB o USD.', 'VALIDATION_ERROR');

    const idCuentaContable = validarId(req.body?.id_cuenta_contable, 'id de cuenta contable');

    const saldoInicial = req.body?.saldo_inicial === undefined || req.body?.saldo_inicial === null || req.body?.saldo_inicial === ''
      ? null
      : validarSaldoInicialOpt(req.body.saldo_inicial);

    await modificarCuentaBancaria({ id, banco, numero, moneda, idCuentaContable, saldoInicial, user: req.user });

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

    const busquedaValidada = validarBusqueda(busqueda, 'La búsqueda', 50);
    const data = await listarMediosPago({ soloHabilitados: todos !== 'true', busqueda: busquedaValidada, user: req.user });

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

    const rawBanco = req.body?.id_cuenta_bancaria;
    const idCuentaBancaria = (rawBanco === null || rawBanco === undefined || rawBanco === '')
      ? null : validarId(rawBanco, 'id de cuenta bancaria');

    await modificarMedioPago({ id, nombre, idCuentaContable, idCuentaBancaria, user: req.user });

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

// ================= TES-02: Reportes =================
function validarFecha(v, etiqueta) {
  if (typeof v !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(v)) throw new HttpError(422, `${etiqueta} debe tener formato AAAA-MM-DD.`, 'VALIDATION_ERROR');
  const [y, m, d] = v.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== m - 1 || dt.getUTCDate() !== d) throw new HttpError(422, `${etiqueta} no es una fecha válida.`, 'VALIDATION_ERROR');
  return v;
}
function validarRango(desde, hasta) {
  const d = validarFecha(desde, 'La fecha desde');
  const h = validarFecha(hasta, 'La fecha hasta');
  if (d > h) throw new HttpError(422, 'La fecha desde no puede ser mayor que hasta.', 'VALIDATION_ERROR');
  return { desde: d, hasta: h };
}
function validarIdOpt(v, etiqueta) {
  if (v === undefined || v === null || v === '') return null;
  return validarId(v, etiqueta);
}

export async function getReporteCajaDiario(req, res, next) {
  try {
    const { desde, hasta } = validarRango(req.query?.desde, req.query?.hasta);
    const idCaja = validarIdOpt(req.query?.id_caja, 'id de caja');
    const data = await reporteCajaDiario({ desde, hasta, idCaja, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getReporteDiferenciasCaja(req, res, next) {
  try {
    const { desde, hasta } = validarRango(req.query?.desde, req.query?.hasta);
    const idUsuario = validarIdOpt(req.query?.id_usuario, 'id de usuario');
    const data = await reporteDiferenciasCaja({ desde, hasta, idUsuario, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function getReporteResumenMediosPago(req, res, next) {
  try {
    const { desde, hasta } = validarRango(req.query?.desde, req.query?.hasta);
    const data = await reporteResumenMediosPago({ desde, hasta, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

// ================= TES-02: Movimientos bancarios =================
const TIPOS_MOV_BANCARIO = ['Depósito', 'Retiro', 'Comisión', 'Transferencia', 'Ajuste'];
const TIPOS_MOV_BANCARIO_REGISTRABLE = TIPOS_MOV_BANCARIO.filter((t) => t !== 'Transferencia');
function validarFechaOpt(v, etiqueta) { if (v === undefined || v === null || v === '') return null; return validarFecha(v, etiqueta); }

export async function getMovimientosBancarios(req, res, next) {
  try {
    const idCuenta = validarIdOpt(req.query?.id_cuenta, 'id de cuenta');
    const desde = validarFechaOpt(req.query?.desde, 'La fecha desde');
    const hasta = validarFechaOpt(req.query?.hasta, 'La fecha hasta');
    if (desde && hasta && desde > hasta) throw new HttpError(422, 'La fecha desde no puede ser mayor que hasta.', 'VALIDATION_ERROR');
    const tipo = req.query?.tipo ? validarTexto(req.query.tipo, 'El tipo', 15) : null;
    if (tipo && !TIPOS_MOV_BANCARIO.includes(tipo)) throw new HttpError(422, 'El tipo de movimiento bancario no es válido.', 'VALIDATION_ERROR');
    const estado = req.query?.estado ? validarTexto(req.query.estado, 'El estado', 10) : null;
    if (estado && !['Activo', 'Anulado'].includes(estado)) throw new HttpError(422, 'El estado no es válido.', 'VALIDATION_ERROR');
    let conciliado = null;
    if (req.query?.conciliado !== undefined && req.query?.conciliado !== '') {
      if (!['true', 'false', '1', '0'].includes(String(req.query.conciliado))) throw new HttpError(422, 'conciliado debe ser true o false.', 'VALIDATION_ERROR');
      conciliado = ['true', '1'].includes(String(req.query.conciliado));
    }
    const data = await listarMovimientosBancarios({ idCuenta, desde, hasta, tipo, estado, conciliado, user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}

export async function postMovimientoBancario(req, res, next) {
  try {
    const idCuenta = validarId(req.body?.id_cuenta, 'id de cuenta');
    const tipo = validarTexto(req.body?.tipo, 'El tipo', 15);
    if (!TIPOS_MOV_BANCARIO_REGISTRABLE.includes(tipo)) throw new HttpError(422, 'Use el endpoint de transferencias para registrar transferencias entre cuentas propias.', 'VALIDATION_ERROR');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const referencia = validarTexto(req.body?.referencia, 'La referencia', 60, { obligatorio: false });
    const fecha = validarFechaOpt(req.body?.fecha, 'La fecha');
    const data = await registrarMovimientoBancario({ idCuenta, tipo, monto, referencia, fecha: fecha ? `${fecha}T00:00:00` : null, user: req.user });
    res.status(201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postDepositoDesdeCaja(req, res, next) {
  try {
    const idCuenta = validarId(req.body?.id_cuenta, 'id de cuenta');
    const idSesion = validarId(req.body?.id_sesion, 'id de sesión');
    const monto = validarMonto(req.body?.monto, 'El monto');
    const referencia = validarTexto(req.body?.referencia, 'La referencia', 60, { obligatorio: false });
    const claveIdempotencia = leerClaveIdempotencia(req);
    const data = await depositarDesdeCaja({ idCuenta, idSesion, monto, referencia, claveIdempotencia, user: req.user });
    res.status(data?.reutilizado === true ? 200 : 201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function postAnularMovimientoBancario(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento bancario');
    const motivo = validarTexto(req.body?.motivo, 'El motivo', 200);
    await anularMovimientoBancario({ idMovimiento, motivo, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function postConciliarMovimientoBancario(req, res, next) {
  try {
    const idMovimiento = validarId(req.params.id, 'id de movimiento bancario');
    const conciliar = req.body?.conciliar;
    if (typeof conciliar !== 'boolean') throw new HttpError(422, 'conciliar debe ser true o false.', 'VALIDATION_ERROR');
    await conciliarMovimientoBancario({ idMovimiento, conciliar, user: req.user });
    res.json({ ok: true, data: null });
  } catch (err) { next(err); }
}

export async function getSaldoMovimientoBancario(req, res, next) {
  try {
    const idCuenta = validarId(req.params.idCuenta, 'id de cuenta');
    const data = await saldoMovimientoBancario({ idCuenta, user: req.user });
    res.json({ ok: true, data: data || { saldo: 0 } });
  } catch (err) { next(err); }
}

// ================= 023: transferencias y resumen financiero =================
export async function postTransferenciaBancaria(req, res, next) {
  try {
    const idCuentaOrigen = validarId(req.body?.id_cuenta_origen, 'id de cuenta de origen');
    const idCuentaDestino = validarId(req.body?.id_cuenta_destino, 'id de cuenta de destino');
    if (idCuentaOrigen === idCuentaDestino) {
      throw new HttpError(422, 'La transferencia requiere dos cuentas propias distintas.', 'VALIDATION_ERROR');
    }
    const monto = validarMonto(req.body?.monto, 'El monto');
    const referencia = validarTexto(req.body?.referencia, 'La referencia', 60, { obligatorio: false });
    const fecha = validarFechaOpt(req.body?.fecha, 'La fecha');
    const claveIdempotencia = leerClaveIdempotencia(req);
    const data = await transferirMovimientoBancario({
      idCuentaOrigen,
      idCuentaDestino,
      monto,
      referencia,
      fecha: fecha ? `${fecha}T00:00:00` : null,
      claveIdempotencia,
      user: req.user,
    });
    res.status(data?.reutilizado === true ? 200 : 201).json({ ok: true, data: data || null });
  } catch (err) { next(err); }
}

export async function getResumenFinanciero(req, res, next) {
  try {
    const data = await resumenFinanciero({ user: req.user });
    res.json({ ok: true, data });
  } catch (err) { next(err); }
}
