import { sql } from '../../config/db.js';
import { callProc, firstRecord, firstRecordset } from '../../shared/callProc.js';
import { HttpError } from '../../shared/HttpError.js';

function entero(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const numero = Number(valor);
  if (!Number.isInteger(numero) || numero <= 0 || numero > 2147483647) {
    throw new HttpError(422, `${nombre} debe ser un número entero positivo.`, 'VALIDATION_ERROR');
  }
  return numero;
}

function fecha(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const fechaValida = new Date(valor);
  if (Number.isNaN(fechaValida.getTime())) {
    throw new HttpError(422, `${nombre} no es una fecha válida.`, 'VALIDATION_ERROR');
  }
  return fechaValida;
}

function texto(valor, nombre, maximo) {
  if (typeof valor !== 'string' || !valor.trim() || valor.length > maximo) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

export async function consultarVentas(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  const [recordsets] = await callProc('usp_Venta_Consultar', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, entero(filtros?.id_usuario, 'El usuario')],
    id_cliente: [sql.Int, entero(filtros?.id_cliente, 'El cliente')],
    estado: [sql.NVarChar(12), filtros?.estado || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarVenta(user, datos) {
  const idSesion = entero(datos.id_sesion, 'La sesión de caja');
  if (!idSesion) throw new HttpError(422, 'La sesión de caja es obligatoria.', 'VALIDATION_ERROR');
  const idCliente = entero(datos.id_cliente, 'El cliente');
  if (!datos.detalle || !Array.isArray(datos.detalle) || datos.detalle.length === 0) {
    throw new HttpError(422, 'El detalle de la venta es obligatorio.', 'VALIDATION_ERROR');
  }
  const detalleJson = JSON.stringify(datos.detalle);
  const [recordsets] = await callProc('usp_Venta_Registrar', {
    id_usuario: [sql.Int, user.id_usuario],
    id_sesion: [sql.Int, idSesion],
    id_cliente: [sql.Int, idCliente],
    detalle: [sql.NVarChar(sql.MAX), detalleJson],
    id_autoriza_descuento: [sql.Int, entero(datos.id_autoriza_descuento, 'El autorizador')],
  }, { user });
  return firstRecord(recordsets);
}

export async function anularVenta(user, datos) {
  const idVenta = entero(datos.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const motivo = texto(datos.motivo, 'El motivo', 200);
  const [recordsets] = await callProc('usp_Venta_Anular', {
    id_venta: [sql.Int, idVenta],
    motivo: [sql.NVarChar(200), motivo],
    tipo_efecto: [sql.NVarChar(15), datos.tipo_efecto || 'Anulacion'],
    detalle: [sql.NVarChar(sql.MAX), datos.detalle ? JSON.stringify(datos.detalle) : null],
    id_usuario: [sql.Int, user.id_usuario],
    id_sesion: [sql.Int, entero(datos.id_sesion, 'La sesión')],
    id_autoriza: [sql.Int, entero(datos.id_autoriza, 'El autorizador')],
  }, { user });
  return firstRecord(recordsets);
}

export async function obtenerComprobante(user, idVenta) {
  const id = entero(idVenta, 'La venta');
  if (!id) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Venta_ObtenerComprobante', {
    id_venta: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarCobro(user, datos) {
  const idVenta = entero(datos.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const idMedio = entero(datos.id_medio, 'El medio de pago');
  if (!idMedio) throw new HttpError(422, 'El medio de pago es obligatorio.', 'VALIDATION_ERROR');
  const monto = Number(datos.monto);
  if (isNaN(monto) || monto <= 0) {
    throw new HttpError(422, 'El monto debe ser un número positivo.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Cobro_Registrar', {
    id_venta: [sql.Int, idVenta],
    id_medio: [sql.Int, idMedio],
    monto: [sql.Decimal(14, 2), monto],
    referencia: [sql.NVarChar(60), datos.referencia || null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function revertirCobro(user, idCobro, motivo) {
  const id = entero(idCobro, 'El cobro');
  if (!id) throw new HttpError(422, 'El id de cobro es obligatorio.', 'VALIDATION_ERROR');
  const motivoValido = texto(motivo, 'El motivo', 200);
  const [recordsets] = await callProc('usp_Cobro_Revertir', {
    id_cobro: [sql.Int, id],
    motivo: [sql.NVarChar(200), motivoValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarDevolucion(user, datos) {
  const idVenta = entero(datos.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const motivo = texto(datos.motivo, 'El motivo', 200);
  const tipoEfecto = datos.tipo_efecto || 'Devolucion';
  const [recordsets] = await callProc('usp_DevolucionVenta_Registrar', {
    id_venta: [sql.Int, idVenta],
    motivo: [sql.NVarChar(200), motivo],
    tipo_efecto: [sql.NVarChar(15), tipoEfecto],
    detalle: [sql.NVarChar(sql.MAX), datos.detalle ? JSON.stringify(datos.detalle) : null],
    id_usuario: [sql.Int, user.id_usuario],
    id_sesion: [sql.Int, entero(datos.id_sesion, 'La sesión')],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarCuentasPorCobrar(user, filtros) {
  const idCliente = entero(filtros?.id_cliente, 'El cliente');
  const soloPendientes = filtros?.solo_pendientes !== false;
  const [recordsets] = await callProc('usp_CuentaPorCobrar_Listar', {
    id_cliente: [sql.Int, idCliente],
    solo_pendientes: [sql.Bit, soloPendientes ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCobroCuenta(user, datos) {
  const idCuenta = entero(datos.id_cuenta, 'La cuenta');
  if (!idCuenta) throw new HttpError(422, 'El id de cuenta es obligatorio.', 'VALIDATION_ERROR');
  const monto = Number(datos.monto);
  if (isNaN(monto) || monto <= 0) {
    throw new HttpError(422, 'El monto debe ser un número positivo.', 'VALIDATION_ERROR');
  }
  const idMedio = entero(datos.id_medio, 'El medio de pago');
  if (!idMedio) throw new HttpError(422, 'El medio de pago es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_CuentaPorCobrar_RegistrarCobro', {
    id_cuenta: [sql.Int, idCuenta],
    monto: [sql.Decimal(14, 2), monto],
    id_medio: [sql.Int, idMedio],
    referencia: [sql.NVarChar(60), datos.referencia || null],
    id_sesion: [sql.Int, entero(datos.id_sesion, 'La sesión')],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}