export default {
  grupo: 'Contabilidad',
  icono: 'box',
  orden: 10,
  items: [
    { label: 'Panel contable', to: '/dashboard/contabilidad/resumen', permiso: 'CONTABILIDAD_CONSULTAR' },
    {
      label: 'Asientos contables',
      items: [
        { label: 'Asientos', to: '/dashboard/contabilidad/asientos', permiso: 'CONTABILIDAD_CONSULTAR' },
        { label: 'Modelos contables', to: '/dashboard/contabilidad/modelos', permiso: 'CONTABILIDAD_GESTIONAR' },
        { label: 'Periodos', to: '/dashboard/contabilidad/periodos', permiso: 'PERIODOS_GESTIONAR' },
        { label: 'Plan de cuentas', to: '/dashboard/contabilidad/plan-cuentas', permisos: ['CONTABILIDAD_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR'] },
        { label: 'Activos fijos', to: '/dashboard/contabilidad/activos', permisos: ['ACTIVOS_GESTIONAR', 'CONTABILIDAD_CONSULTAR'] },
        { label: 'Libro diario', to: '/dashboard/contabilidad/libro-diario', permiso: 'CONTABILIDAD_CONSULTAR' },
        { label: 'Libro mayor', to: '/dashboard/contabilidad/libro-mayor', permiso: 'CONTABILIDAD_CONSULTAR' },
        { label: 'Balance de comprobación', to: '/dashboard/contabilidad/balance', permiso: 'CONTABILIDAD_CONSULTAR' },
        { label: 'Balance general', to: '/dashboard/contabilidad/balance-general', permiso: 'CONTABILIDAD_CONSULTAR' },
      ],
    },
    { label: 'Configuración', to: '/dashboard/contabilidad/configuracion', permiso: 'CONTABILIDAD_CONSULTAR' },
  ],
}
