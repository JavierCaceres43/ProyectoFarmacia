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

// Fecha sin hora (columnas DATE): construir en hora local para no correr un dia
// por el uso de useUTC:false en el pool. Las fechas completas se dejan tal cual.
function fechaSQL(valor, nombre) {
  const base = fecha(valor, nombre);
  if (!base) return null;
  if (typeof valor === 'string') {
    const m = valor.trim().match(/^(\d{4})-(\d{2})-(\d{2})(?:[T ]|$)/);
    if (m) return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  }
  return base;
}

function texto(valor, nombre, maximo) {
  if (typeof valor !== 'string' || !valor.trim() || valor.length > maximo) {
    throw new HttpError(422, `${nombre} es obligatorio y debe tener hasta ${maximo} caracteres.`, 'VALIDATION_ERROR');
  }
  return valor.trim();
}

const ESTADOS_CAMPANA = ['Pendiente', 'Vigente', 'Finalizada', 'Desactivada'];
const TIPOS_CAMPANA = ['Descuento', 'General', '2x1', 'Combo'];

export async function listarCampanas(user, filtros) {
  const estado = filtros?.estado ? texto(filtros.estado, 'El estado', 20) : null;
  if (estado && !ESTADOS_CAMPANA.includes(estado)) {
    throw new HttpError(422, 'El estado debe ser Pendiente, Vigente, Finalizada o Desactivada.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Campana_Listar', {
    estado: [sql.NVarChar(20), estado],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function registrarCampana(user, datos) {
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const tipo = texto(datos.tipo, 'El tipo', 40);
  if (!TIPOS_CAMPANA.includes(tipo)) throw new HttpError(422, 'El tipo de campaña no es válido.', 'VALIDATION_ERROR');
  const fechaInicio = fechaSQL(datos.fecha_inicio, 'La fecha de inicio');
  const fechaFin = fechaSQL(datos.fecha_fin, 'La fecha de fin');
  if (!fechaInicio || !fechaFin) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  if (fechaFin <= fechaInicio) {
    throw new HttpError(422, 'La fecha de fin debe ser posterior a la fecha de inicio.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Campana_Registrar', {
    nombre: [sql.NVarChar(100), nombre],
    tipo: [sql.NVarChar(40), tipo],
    fecha_inicio: [sql.Date, fechaInicio],
    fecha_fin: [sql.Date, fechaFin],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarCampana(user, idCampana, datos) {
  const id = entero(idCampana, 'El id de campaña');
  if (!id) throw new HttpError(422, 'El id de campaña es obligatorio.', 'VALIDATION_ERROR');
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const tipo = texto(datos.tipo, 'El tipo', 40);
  if (!TIPOS_CAMPANA.includes(tipo)) throw new HttpError(422, 'El tipo de campaña no es válido.', 'VALIDATION_ERROR');
  const fechaInicio = fechaSQL(datos.fecha_inicio, 'La fecha de inicio');
  const fechaFin = fechaSQL(datos.fecha_fin, 'La fecha de fin');
  if (!fechaInicio || !fechaFin) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  if (fechaFin <= fechaInicio) {
    throw new HttpError(422, 'La fecha de fin debe ser posterior a la fecha de inicio.', 'VALIDATION_ERROR');
  }
  await callProc('usp_Campana_Modificar', {
    id_campana: [sql.Int, id],
    nombre: [sql.NVarChar(100), nombre],
    tipo: [sql.NVarChar(40), tipo],
    fecha_inicio: [sql.Date, fechaInicio],
    fecha_fin: [sql.Date, fechaFin],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return { id_campana: id };
}

export async function activarCampana(user, idCampana) {
  const id = entero(idCampana, 'El id de campaña');
  if (!id) throw new HttpError(422, 'El id de campaña es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Campana_Activar', {
    id_campana: [sql.Int, id],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function finalizarCampana(user, idCampana, desactivar, motivo) {
  const id = entero(idCampana, 'El id de campaña');
  if (!id) throw new HttpError(422, 'El id de campaña es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Campana_Finalizar', {
    id_campana: [sql.Int, id],
    desactivar: [sql.Bit, desactivar ? 1 : 0],
    motivo: [sql.NVarChar(200), motivo || null],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function registrarPromocion(user, datos) {
  const idCampana = entero(datos.id_campana, 'El id de campaña');
  const nombre = texto(datos.nombre, 'El nombre', 100);
  const tipoDescuento = texto(datos.tipo_descuento, 'El tipo de descuento', 12);
  const valor = Number(datos.valor);
  if (isNaN(valor) || valor < 0) {
    throw new HttpError(422, 'El valor debe ser un número positivo.', 'VALIDATION_ERROR');
  }
  const [recordsets] = await callProc('usp_Promocion_Registrar', {
    id_campana: [sql.Int, idCampana],
    nombre: [sql.NVarChar(100), nombre],
    tipo_descuento: [sql.NVarChar(12), tipoDescuento],
    valor: [sql.Decimal(12, 2), valor],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function modificarPromocion(user, idPromocion, nombre) {
  const id = entero(idPromocion, 'El id de promoción');
  if (!id) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  const nombreValido = texto(nombre, 'El nombre', 100);
  const [recordsets] = await callProc('usp_Promocion_Modificar', {
    id_promocion: [sql.Int, id],
    nombre: [sql.NVarChar(100), nombreValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function configurarDescuento(user, datos) {
  const idPromocion = entero(datos.id_promocion, 'El id de promoción');
  if (!idPromocion) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  const tipoDescuento = texto(datos.tipo_descuento, 'El tipo de descuento', 12);
  const valor = Number(datos.valor);
  if (isNaN(valor) || valor < 0) {
    throw new HttpError(422, 'El valor debe ser un número positivo.', 'VALIDATION_ERROR');
  }
  const idProductoEjemplo = entero(datos.id_producto_ejemplo, 'El producto ejemplo');
  const [recordsets] = await callProc('usp_Promocion_ConfigurarDescuento', {
    id_promocion: [sql.Int, idPromocion],
    tipo_descuento: [sql.NVarChar(12), tipoDescuento],
    valor: [sql.Decimal(12, 2), valor],
    id_usuario: [sql.Int, user.id_usuario],
    id_producto_ejemplo: [sql.Int, idProductoEjemplo],
  }, { user });
  return firstRecord(recordsets);
}

export async function asignarProductos(user, idPromocion, productos) {
  const id = entero(idPromocion, 'El id de promoción');
  if (!id) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  if (!Array.isArray(productos) || productos.length === 0) {
    throw new HttpError(422, 'Debe asignar al menos un producto.', 'VALIDATION_ERROR');
  }
  const productosJson = JSON.stringify(productos);
  const [recordsets] = await callProc('usp_Promocion_AsignarProductos', {
    id_promocion: [sql.Int, id],
    productos: [sql.NVarChar(sql.MAX), productosJson],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function asignarAlcance(user, idPromocion, alcances) {
  const id = entero(idPromocion, 'El id de promoción');
  if (!id) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  if (!Array.isArray(alcances)) throw new HttpError(422, 'El alcance debe ser una lista.', 'VALIDATION_ERROR');
  await callProc('usp_Promocion_AsignarAlcance', {
    id_promocion: [sql.Int, id],
    alcances: [sql.NVarChar(sql.MAX), JSON.stringify(alcances)],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return { id_promocion: id };
}

export async function desactivarPromocion(user, idPromocion, motivo) {
  const id = entero(idPromocion, 'El id de promoción');
  if (!id) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  const motivoValido = texto(motivo, 'El motivo', 200);
  const [recordsets] = await callProc('usp_Promocion_Desactivar', {
    id_promocion: [sql.Int, id],
    motivo: [sql.NVarChar(200), motivoValido],
    id_usuario: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecord(recordsets);
}

export async function simularPromocion(user, idPromocion) {
  const id = entero(idPromocion, 'El id de promoción');
  if (!id) throw new HttpError(422, 'El id de promoción es obligatorio.', 'VALIDATION_ERROR');
  const [recordsets] = await callProc('usp_Promocion_Simular', {
    id_promocion: [sql.Int, id],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarPromociones(user, filtros) {
  const idCampana = entero(filtros?.id_campana, 'El id de campaña');
  const soloVigentes = filtros?.solo_vigentes ? 1 : 0;
  const [recordsets] = await callProc('usp_Promocion_Listar', {
    id_campana: [sql.Int, idCampana],
    solo_vigentes: [sql.Bit, soloVigentes],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function listarPromocionesVigentes(user, filtros) {
  const idCampana = entero(filtros?.id_campana, 'El id de campaña');
  const [recordsets] = await callProc('usp_Promocion_ListarVigentes', {
    id_campana: [sql.Int, idCampana],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function historialPromociones(user, filtros) {
  const desde = fechaSQL(filtros?.desde, 'La fecha inicial');
  const hasta = fechaSQL(filtros?.hasta, 'La fecha final');
  const [recordsets] = await callProc('usp_Promocion_Historial', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}

export async function reporteDescuentos(user, filtros) {
  const desde = fechaSQL(filtros?.desde, 'La fecha inicial');
  const hasta = fechaSQL(filtros?.hasta, 'La fecha final');
  if (!desde || !hasta) {
    throw new HttpError(422, 'Las fechas de inicio y fin son obligatorias.', 'VALIDATION_ERROR');
  }
  const idPromocion = entero(filtros?.id_promocion, 'El id de promoción');
  const [recordsets] = await callProc('usp_Promocion_ReporteDescuentos', {
    desde: [sql.Date, desde],
    hasta: [sql.Date, hasta],
    id_promocion: [sql.Int, idPromocion],
    id_usuario_consulta: [sql.Int, user.id_usuario],
  }, { user });
  return firstRecordset(recordsets);
}