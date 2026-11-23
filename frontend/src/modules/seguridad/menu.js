export default {
  grupo: 'Seguridad y acceso',
  icono: 'user',
  orden: 1,
  items: [
    { label: 'Datos personales', to: '/dashboard/seguridad/datos-personales', permiso: null },
    { label: 'Usuarios', to: '/dashboard/seguridad/usuarios', permiso: 'USUARIOS_GESTIONAR' },
    { label: 'Roles y permisos', to: '/dashboard/seguridad/roles', permiso: 'ROLES_GESTIONAR' },
  ],
}