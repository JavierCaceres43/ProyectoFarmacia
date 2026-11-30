export default {
  grupo: 'Caja y tesorería',
  icono: 'clipboard',
  orden: 9,
  items: [
    { label: 'Abrir/cerrar caja', to: '/dashboard/caja/sesiones', permiso: 'CAJA_OPERAR' },
    { label: 'Movimientos de caja', to: '/dashboard/caja/movimientos', permiso: 'CAJA_CONSULTAR' },
    { label: 'Reportes de caja', to: '/dashboard/caja/reportes', permiso: 'CAJA_CONSULTAR' },
    { label: 'Movimientos bancarios', to: '/dashboard/caja/movimientos-bancarios', permiso: 'MEDIOS_PAGO_GESTIONAR' },
    { label: 'Medios de pago', to: '/dashboard/caja/medios-pago', permiso: 'MEDIOS_PAGO_GESTIONAR' },
    { label: 'Cuentas bancarias', to: '/dashboard/caja/cuentas-bancarias', permiso: 'MEDIOS_PAGO_GESTIONAR' },
    { label: 'Resumen financiero', to: '/dashboard/caja/resumen-financiero', permiso: 'CAJA_CONSULTAR' },
    { label: 'Resumen financiero (medios de pago)', to: '/dashboard/caja/resumen-financiero', permiso: 'MEDIOS_PAGO_GESTIONAR' },
    { label: 'Cajas', to: '/dashboard/caja/cajas', permiso: 'CAJA_GESTIONAR' },
  ],
}