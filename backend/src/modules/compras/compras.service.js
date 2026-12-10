import { sql } from '../../config/db.js';
import { callProc, firstRecordset, firstRecord } from '../../shared/callProc.js';

// Cada función envuelve UN procedimiento almacenado. La lógica de negocio vive
// en SQL; aquí solo se declaran los tipos y se devuelven los recordsets.

export async function listarCompras({ idProveedor, desde, hasta, estado, user }) {
  const recordsets = await callProc('usp_Compra_Consultar', {
    id_proveedor: [sql.Int, idProveedor ?? null],
    desde: [sql.Date, desde ?? null],
    hasta: [sql.Date, hasta ?? null],
    estado: [sql.NVarChar(20), estado || null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function obtenerCompra({ id, user }) {
  const recordsets = await callProc('usp_Compra_ObtenerDetalle', {
    id_compra: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return {
    compra: firstRecord(recordsets),
    lineas: Array.isArray(recordsets?.[1]) ? recordsets[1] : [],
    costos: Array.isArray(recordsets?.[2]) ? recordsets[2] : [],
    pagos: Array.isArray(recordsets?.[3]) ? recordsets[3] : [],
    recepciones: Array.isArray(recordsets?.[4]) ? recordsets[4] : [],
  };
}

export async function registrarCompra({
  idProveedor,
  fecha,
  documentoRef,
  condicionPago,
  detalle,
  idMedioPago,
  referenciaPago,
  idSesion,
  user,
}) {
  const recordsets = await callProc('usp_Compra_Registrar', {
    id_proveedor: [sql.Int, idProveedor],
    fecha: [sql.Date, fecha],
    documento_ref: [sql.NVarChar(50), documentoRef],
    condicion_pago: [sql.NVarChar(10), condicionPago],
    detalle: [sql.NVarChar(sql.MAX), JSON.stringify(detalle)],
    id_usuario: [sql.Int, user.id_usuario],
    id_medio_pago: [sql.Int, idMedioPago ?? null],
    referencia_pago: [sql.NVarChar(60), referenciaPago ?? null],
    id_sesion: [sql.Int, idSesion ?? null],
  }, { user });
  // Contado puede emitir recordsets intermedios (pago); tomar el que trae id_compra.
  const all = Array.isArray(recordsets) ? recordsets : [];
  for (let i = all.length - 1; i >= 0; i--) {
    const rs = all[i];
    if (Array.isArray(rs) && rs[0] && rs[0].id_compra !== undefined) return rs[0];
  }
  return firstRecord(recordsets);
}

export async function clasificarDestino({ idDetalle, destino, user }) {
  await callProc('usp_DetalleCompra_ClasificarDestino', {
    id_detalle: [sql.Int, idDetalle],
    destino: [sql.NVarChar(12), destino],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return null;
}

export async function registrarCosto({
  idCompra,
  tipo,
  importe,
  fecha,
  cobradoPor,
  idProveedor,
  idMedio,
  idSesion,
  respaldo,
  user,
}) {
  const recordsets = await callProc('usp_CostoAdicional_Registrar', {
    id_compra: [sql.Int, idCompra],
    tipo: [sql.NVarChar(50), tipo],
    importe: [sql.Decimal(14, 2), importe],
    fecha: [sql.Date, fecha],
    id_usuario: [sql.Int, user.id_usuario],
    cobrado_por: [sql.NVarChar(10), cobradoPor],
    id_proveedor: [sql.Int, idProveedor ?? null],
    id_medio: [sql.Int, idMedio ?? null],
    id_sesion: [sql.Int, idSesion ?? null],
    respaldo: [sql.NVarChar(100), respaldo ?? null],
  }, { user });
  return firstRecord(recordsets);
}

export async function distribuirCosto({ idCosto, criterio, user }) {
  const recordsets = await callProc('usp_DistribucionCosto_Calcular', {
    id_costo: [sql.Int, idCosto],
    criterio: [sql.NVarChar(10), criterio],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function pagarCosto({ idCosto, monto, fecha, idMedio, referencia, idSesion, user }) {
  const recordsets = await callProc('usp_PagoCostoAdicional_Registrar', {
    id_costo: [sql.Int, idCosto],
    monto: [sql.Decimal(14, 2), monto],
    fecha: [sql.Date, fecha],
    id_medio: [sql.Int, idMedio],
    referencia: [sql.NVarChar(60), referencia ?? null],
    id_sesion: [sql.Int, idSesion ?? null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarRecepcion({ idCompra, fecha, detalle, user }) {
  const recordsets = await callProc('usp_Recepcion_Registrar', {
    id_compra: [sql.Int, idCompra],
    fecha: [sql.Date, fecha],
    detalle: [sql.NVarChar(sql.MAX), JSON.stringify(detalle)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function confirmarRecepcion({ idRecepcion, user }) {
  const recordsets = await callProc('usp_Recepcion_Confirmar', {
    id_recepcion: [sql.Int, idRecepcion],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarPago({ idCompra, monto, fecha, idMedio, referencia, idSesion, user }) {
  const recordsets = await callProc('usp_PagoProveedor_Registrar', {
    id_compra: [sql.Int, idCompra],
    monto: [sql.Decimal(14, 2), monto],
    fecha: [sql.Date, fecha],
    id_medio: [sql.Int, idMedio],
    referencia: [sql.NVarChar(60), referencia ?? null],
    id_sesion: [sql.Int, idSesion ?? null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarDevolucion({ idCompra, fecha, motivo, compensacion, detalle, user }) {
  const recordsets = await callProc('usp_DevolucionProveedor_Registrar', {
    id_compra: [sql.Int, idCompra],
    fecha: [sql.Date, fecha],
    motivo: [sql.NVarChar(200), motivo],
    compensacion: [sql.NVarChar(15), compensacion],
    detalle: [sql.NVarChar(sql.MAX), JSON.stringify(detalle)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarGasto({
  tipo,
  clasificacion,
  importe,
  fecha,
  respaldo,
  idProveedor,
  idMedio,
  idSesion,
  user,
}) {
  const recordsets = await callProc('usp_Gasto_Registrar', {
    tipo: [sql.NVarChar(15), tipo],
    clasificacion: [sql.NVarChar(80), clasificacion],
    importe: [sql.Decimal(14, 2), importe],
    fecha: [sql.Date, fecha],
    respaldo: [sql.NVarChar(100), respaldo],
    id_proveedor: [sql.Int, idProveedor ?? null],
    id_medio: [sql.Int, idMedio],
    id_sesion: [sql.Int, idSesion ?? null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

// --- Consultas auxiliares de otros módulos (solo lectura) -------------------
// Se exponen desde compras para no bloquear las pantallas mientras caja y
// catálogo publican sus propios endpoints. Cuando existan, se cambia el front.

export async function listarMediosPago({ user }) {
  const recordsets = await callProc('usp_MedioPago_Listar', {
    solo_habilitados: [sql.Bit, 1],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function obtenerCajaAbierta({ user }) {
  const recordsets = await callProc('usp_SesionCaja_Consultar', {
    id_caja: [sql.Int, null],
    id_usuario: [sql.Int, user.id_usuario],
    desde: [sql.Date, null],
    hasta: [sql.Date, null],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  const sesiones = firstRecordset(recordsets);
  return sesiones.find((sesion) => sesion.estado === 'Abierta') || null;
}

export async function obtenerProducto({ id, user }) {
  const recordsets = await callProc('usp_Producto_Obtener', {
    id_producto: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function listarLotesProducto({ idProducto, incluirAgotados, user }) {
  const recordsets = await callProc('usp_Lote_Listar', {
    id_producto: [sql.Int, idProducto],
    incluir_agotados: [sql.Bit, incluirAgotados ? 1 : 0],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}
