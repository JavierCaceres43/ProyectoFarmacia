export default {
  grupo: 'Proveedores y clientes',
  icono: 'truck',
  orden: 4,
  items: [
    { label: 'Proveedores', to: '/dashboard/proveedores-clientes/proveedores', permiso: 'PROVEEDORES_GESTIONAR' },
    { label: 'Clientes', to: '/dashboard/proveedores-clientes/clientes', permiso: 'CLIENTES_GESTIONAR' },
    { label: 'Saldo de proveedor/cliente', to: '/dashboard/proveedores-clientes/saldos', permiso: 'PROVEEDORES_GESTIONAR' },
  ],
}