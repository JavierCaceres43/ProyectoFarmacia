export default {
  grupo: 'Promociones y descuentos',
  icono: 'tag',
  orden: 8,
  items: [
    { label: 'Campañas', to: '/dashboard/promociones/campanas', permiso: 'PROMOCIONES_GESTIONAR' },
    { label: 'Promociones', to: '/dashboard/promociones/promociones', permiso: 'PROMOCIONES_GESTIONAR' },
    { label: 'Historial de campañas', to: '/dashboard/promociones/historial', permiso: 'PROMOCIONES_GESTIONAR' },
    { label: 'Reporte de descuentos', to: '/dashboard/promociones/reporte-descuentos', permiso: 'REPORTES_VER' },
  ],
}