export default {
  grupo: 'Proveedores y clientes',
  icono: 'truck',
  orden: 4,
  items: [
    { label: 'Proveedores', to: '/dashboard/proveedores-clientes/proveedores', permiso: 'PROVEEDORES_GESTIONAR' },
    { label: 'Clientes', to: '/dashboard/proveedores-clientes/clientes', permiso: 'CLIENTES_GESTIONAR' },
    { label: 'Saldos de clientes', to: '/dashboard/proveedores-clientes/saldos-clientes', permiso: 'CLIENTES_GESTIONAR' },
    { label: 'Saldos de proveedores', to: '/dashboard/proveedores-clientes/saldos-proveedores', permiso: 'PROVEEDORES_GESTIONAR' },
    { label: 'Precios por proveedor', to: '/dashboard/proveedores-clientes/precios-proveedor', permiso: 'PROVEEDORES_GESTIONAR' },
  ],
}
