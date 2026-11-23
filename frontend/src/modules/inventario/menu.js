export default {
  grupo: 'Inventario',
  icono: 'box',
  orden: 6,
  items: [
    { label: 'Existencias', to: '/dashboard/inventario/existencias', permiso: 'INVENTARIO_CONSULTAR' },
    { label: 'Lotes', to: '/dashboard/inventario/lotes', permiso: 'INVENTARIO_CONSULTAR' },
    { label: 'Movimientos (kardex)', to: '/dashboard/inventario/movimientos', permiso: 'INVENTARIO_CONSULTAR' },
    { label: 'Ajustes', to: '/dashboard/inventario/ajustes', permiso: 'INVENTARIO_AJUSTAR' },
    { label: 'Alertas de vencimiento', to: '/dashboard/inventario/alertas-vencimiento', permiso: 'INVENTARIO_CONSULTAR' },
  ],
}