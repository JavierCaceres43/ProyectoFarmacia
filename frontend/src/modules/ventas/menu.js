export default {
  grupo: 'Ventas y crédito',
  icono: 'tag',
  orden: 7,
  items: [
    { label: 'Dashboard del día', to: '/dashboard/ventas/dashboard', permiso: 'VENTAS_CONSULTAR' },
    { label: 'Nueva venta', to: '/dashboard/ventas/nueva', permiso: 'VENTAS_REGISTRAR' },
    { label: 'Listar ventas', to: '/dashboard/ventas/listar', permiso: 'VENTAS_CONSULTAR' },
    { label: 'Cobros', to: '/dashboard/ventas/cobros', permiso: 'VENTAS_REGISTRAR' },
    { label: 'Devoluciones', to: '/dashboard/ventas/devoluciones', permiso: 'VENTAS_DEVOLVER' },
    { label: 'Anulaciones', to: '/dashboard/ventas/anulaciones', permiso: 'VENTAS_ANULAR' },
    { label: 'Cuentas por cobrar', to: '/dashboard/ventas/cuentas-por-cobrar', permiso: 'CREDITO_GESTIONAR' },
  ],
}