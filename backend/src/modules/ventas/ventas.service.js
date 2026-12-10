import { sql } from '../../config/db.js';
import { callProc, firstRecord } from '../../shared/callProc.js';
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

function bandera(valor, nombre, defecto = null) {
  if (valor === undefined || valor === null || valor === '') return defecto;
  if (typeof valor === 'boolean') return valor;
  if (valor === 1 || valor === '1' || valor === 'true') return true;
  if (valor === 0 || valor === '0' || valor === 'false') return false;
  throw new HttpError(422, `${nombre} debe ser verdadero o falso.`, 'VALIDATION_ERROR');
}

function importe(valor, nombre) {
  if (valor === undefined || valor === null || valor === '') return null;
  const numero = Number(valor);
  if (!Number.isFinite(numero) || numero < 0) {
    throw new HttpError(422, `${nombre} debe ser un número mayor o igual a cero.`, 'VALIDATION_ERROR');
  }
  return Math.round(numero * 100) / 100;
}

function detalleVenta(valor) {
  if (!Array.isArray(valor) || valor.length === 0) {
    throw new HttpError(422, 'El detalle de la venta es obligatorio.', 'VALIDATION_ERROR');
  }
  return valor.map((linea, indice) => {
    const etiqueta = `La línea ${indice + 1}`;
    const idProducto = entero(linea?.id_producto, `${etiqueta} (producto)`);
    const cantidad = entero(linea?.cantidad, `${etiqueta} (cantidad)`);
    if (!idProducto || !cantidad) {
      throw new HttpError(422, `${etiqueta} tiene un producto o una cantidad inválidos.`, 'VALIDATION_ERROR');
    }
    return {
      id_producto: idProducto,
      cantidad,
      descuento_manual: importe(linea?.descuento_manual, `${etiqueta} (descuento)`) ?? 0,
    };
  });
}

function detalleDevolucion(valor) {
  if (!Array.isArray(valor) || valor.length === 0) {
    throw new HttpError(422, 'La devolución debe tener al menos una línea.', 'VALIDATION_ERROR');
  }
  return valor.map((linea, indice) => {
    const etiqueta = `La línea ${indice + 1}`;
    const idDetalle = entero(linea?.id_detalle_venta, `${etiqueta} (detalle de venta)`);
    const cantidad = entero(linea?.cantidad, `${etiqueta} (cantidad)`);
    if (!idDetalle || !cantidad) {
      throw new HttpError(422, `${etiqueta} tiene un detalle o una cantidad inválidos.`, 'VALIDATION_ERROR');
    }
    if (linea?.estado_producto !== 'Reutilizable' && linea?.estado_producto !== 'Danado') {
      throw new HttpError(422, `${etiqueta}: el estado debe ser Reutilizable o Danado.`, 'VALIDATION_ERROR');
    }
    return {
      id_detalle_venta: idDetalle,
      cantidad,
      estado_producto: linea.estado_producto,
    };
  });
}

export async function consultarVentas(user, filtros) {
  const desde = fecha(filtros?.desde, 'La fecha inicial');
  const hasta = fecha(filtros?.hasta, 'La fecha final');
  const recordsets = await callProc('usp_Venta_Consultar', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario: [sql.Int, entero(filtros?.id_usuario, 'El usuario')],
    id_cliente: [sql.Int, entero(filtros?.id_cliente, 'El cliente')],
    estado: [sql.NVarChar(12), filtros?.estado || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return recordsets?.[0] || [];
}

export async function registrarVenta(user, datos) {
  const idSesion = entero(datos.id_sesion, 'La sesión de caja');
  if (!idSesion) throw new HttpError(422, 'La sesión de caja es obligatoria.', 'VALIDATION_ERROR');
  const idCliente = entero(datos.id_cliente, 'El cliente');
  const detalleJson = JSON.stringify(detalleVenta(datos.detalle));
  const [recordsets] = await callProc('usp_Venta_Registrar', {
    id_usuario: [sql.Int, user.id_usuario],
    id_sesion: [sql.Int, idSesion],
    id_cliente: [sql.Int, idCliente],
    detalle: [sql.NVarChar(sql.MAX), detalleJson],
    id_autoriza_descuento: [sql.Int, entero(datos.id_autoriza_descuento, 'El autorizador')],
  }, { user });
  return firstRecord(recordsets);
}

export async function confirmarVenta(user, datos) {
  const idVenta = entero(datos?.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const aCredito = bandera(datos.a_credito, 'El crédito', false);
  const diasCredito = entero(datos.dias_credito, 'Los días de crédito');
  const [recordsets] = await callProc('usp_Venta_Confirmar', {
    id_venta: [sql.Int, idVenta],
    id_usuario: [sql.Int, user.id_usuario],
    a_credito: [sql.Bit, aCredito ? 1 : 0],
    dias_credito: [sql.Int, diasCredito],
  }, { user });
  return firstRecord(recordsets);
}

export async function cancelarVenta(user, idVentaBruto) {
  const idVenta = entero(idVentaBruto, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  await callProc('usp_Venta_CancelarPendiente', {
    id_venta: [sql.Int, idVenta],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return { id_venta: idVenta, estado: 'Anulada' };
}

export async function anularVenta(user, datos) {
  const idVenta = entero(datos.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const motivo = texto(datos.motivo, 'El motivo', 200);
  const idAutoriza = entero(datos.id_autoriza, 'El autorizador');
  await callProc('usp_Venta_Anular', {
    id_venta: [sql.Int, idVenta],
    motivo: [sql.NVarChar(200), motivo],
    id_usuario: [sql.Int, user.id_usuario],
    id_autoriza: [sql.Int, idAutoriza],
  }, { user });
  return { id_venta: idVenta, estado: 'Anulada' };
}

export async function obtenerComprobante(user, idVenta) {
  const id = entero(idVenta, 'La venta');
  if (!id) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const recordsets = await callProc('usp_Venta_ObtenerComprobante', {
    id_venta: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  const [cabeceras = [], lineas = [], cobros = []] = Array.isArray(recordsets) ? recordsets : [];
  return {
    cabecera: cabeceras[0] || null,
    lineas: Array.isArray(lineas) ? lineas : [],
    cobros: Array.isArray(cobros) ? cobros : [],
  };
}

export async function registrarCobro(user, datos) {
  const idVenta = entero(datos.id_venta, 'La venta');
  if (!idVenta) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const idMedio = entero(datos.id_medio, 'El medio de pago');
  if (!idMedio) throw new HttpError(422, 'El medio de pago es obligatorio.', 'VALIDATION_ERROR');
  const monto = Number(datos.monto);
  if (isNaN(monto) || monto <= 0) {
    throw new HttpError(422, 'El monto debe ser un numero positivo.', 'VALIDATION_ERROR');
  }
  // SP instalado en BD: (id_venta,id_medio,monto,referencia,id_usuario). No acepta id_saldo.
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
  const tipoEfecto = datos.tipo_efecto;
  if (!['Reembolso', 'Cambio', 'NotaCredito'].includes(tipoEfecto)) {
    throw new HttpError(422, 'El efecto debe ser Reembolso, Cambio o NotaCredito.', 'VALIDATION_ERROR');
  }
  const idSesion = entero(datos.id_sesion, 'La sesión de caja');
  if (tipoEfecto === 'Reembolso' && !idSesion) {
    throw new HttpError(422, 'La sesión de caja es obligatoria para un reembolso.', 'VALIDATION_ERROR');
  }
  const detalle = detalleDevolucion(datos.detalle);
  const [recordsets] = await callProc('usp_DevolucionVenta_Registrar', {
    id_venta: [sql.Int, idVenta],
    motivo: [sql.NVarChar(200), motivo],
    tipo_efecto: [sql.NVarChar(15), tipoEfecto],
    detalle: [sql.NVarChar(sql.MAX), JSON.stringify(detalle)],
    id_usuario: [sql.Int, user.id_usuario],
    id_sesion: [sql.Int, idSesion],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarCuentasPorCobrar(user, filtros) {
  const idCliente = entero(filtros?.id_cliente, 'El cliente');
  const soloPendientes = bandera(filtros?.solo_pendientes, 'Solo pendientes', true);
  const recordsets = await callProc('usp_CuentaPorCobrar_Listar', {
    id_cliente: [sql.Int, idCliente],
    solo_pendientes: [sql.Bit, soloPendientes ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return recordsets?.[0] || [];
}

export async function listarDetalleVenta(user, idVenta) {
  const id = entero(idVenta, 'La venta');
  if (!id) throw new HttpError(422, 'El id de venta es obligatorio.', 'VALIDATION_ERROR');
  const recordsets = await callProc('usp_Venta_Detalle_Listar', {
    id_venta: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return recordsets?.[0] || [];
}

export async function listarPresentaciones(user, idProducto) {
  const producto = entero(idProducto, 'El producto');
  if (!producto) throw new HttpError(422, 'El id de producto es obligatorio.', 'VALIDATION_ERROR');
  const recordsets = await callProc('usp_Presentacion_Listar', {
    id_producto: [sql.Int, producto],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return recordsets?.[0] || [];
}

export async function listarSaldosFavor(user, idCliente) {
  const cliente = entero(idCliente, 'El cliente');
  const recordsets = await callProc('usp_SaldoFavor_Listar', {
    id_cliente: [sql.Int, cliente],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return recordsets?.[0] || [];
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
