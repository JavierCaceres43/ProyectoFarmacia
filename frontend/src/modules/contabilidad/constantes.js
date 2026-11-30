export const TIPOS_CUENTA = ['Activo', 'Pasivo', 'Patrimonio', 'Ingreso', 'Gasto']
export const NATURALEZAS = ['Deudora', 'Acreedora']

export const OPERACIONES_MODELO = [
  'Venta', 'Compra', 'PagoProveedor', 'Gasto', 'CobroCredito',
  'Depreciacion', 'CostoTercero', 'CostoPropio',
]

export const BASES_POR_OPERACION = {
  Venta: ['COBRADO', 'CREDITO', 'TOTAL', 'COSTO'],
  Compra: ['MERCADERIA', 'DURABLE', 'OTROS', 'TOTAL'],
  PagoProveedor: ['MONTO'],
  Gasto: ['IMPORTE'],
  CobroCredito: ['MONTO'],
  Depreciacion: ['DEPRECIACION'],
  CostoTercero: ['IMPORTE'],
  CostoPropio: ['IMPORTE'],
}

export const BASES_CON_CUENTA_MEDIO = ['COBRADO', 'MONTO', 'IMPORTE']

export const TIPOS_ASIENTO = [
  ...OPERACIONES_MODELO, 'Reversion', 'Ajuste',
]

export const MESES = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
]

export function hoy() {
  const fecha = new Date()
  return `${fecha.getFullYear()}-${String(fecha.getMonth() + 1).padStart(2, '0')}-${String(fecha.getDate()).padStart(2, '0')}`
}

export function inicioDeMes() {
  return `${hoy().slice(0, 7)}-01`
}

export function anioActual() {
  return new Date().getFullYear()
}
