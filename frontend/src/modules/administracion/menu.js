export default {
  grupo: 'Administración',
  icono: 'clipboard',
  orden: 2,
  items: [
    { label: 'Historial de actividad', to: '/dashboard/administracion/historial', permiso: 'HISTORIAL_VER' },
    { label: 'Parámetros', to: '/dashboard/administracion/parametros', permiso: 'PARAMETROS_GESTIONAR' },
    { label: 'Respaldos', to: '/dashboard/administracion/respaldos', permiso: 'RESPALDO_GENERAR' },
  ],
}