export default {
  grupo: 'Compras y gastos',
  icono: 'truck',
  orden: 5,
  items: [
    { label: 'Registrar compra', to: '/dashboard/compras/registrar', permiso: 'COMPRAS_REGISTRAR' },
    { label: 'Consultar compras', to: '/dashboard/compras/consultar', permiso: 'COMPRAS_CONSULTAR' },
    { label: 'Costos adicionales', to: '/dashboard/compras/costos-adicionales', permiso: 'COMPRAS_REGISTRAR' },
    { label: 'Recepción', to: '/dashboard/compras/recepcion', permiso: 'RECEPCION_REGISTRAR' },
    { label: 'Pagos a proveedor', to: '/dashboard/compras/pagos', permiso: 'COMPRAS_PAGAR' },
    { label: 'Devolución a proveedor', to: '/dashboard/compras/devolucion', permiso: 'COMPRAS_REGISTRAR' },
    { label: 'Gastos', to: '/dashboard/compras/gastos', permiso: 'GASTOS_REGISTRAR' },
  ],
}