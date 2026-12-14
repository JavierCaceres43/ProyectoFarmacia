export default {
  grupo: 'Reportes operativos',
  icono: 'clipboard',
  orden: 11,
  items: [
    { label: 'Últimos movimientos', to: '/dashboard/reportes/ultimos-movimientos', permiso: 'REPORTES_VER' },
    {
      label: 'Ventas',
      items: [
        { label: 'Ventas', to: '/dashboard/reportes/ventas', permiso: 'REPORTES_VER' },
        { label: 'Ventas por cliente', to: '/dashboard/reportes/ventas-cliente', permiso: 'REPORTES_VER' },
        { label: 'Ventas por categoría', to: '/dashboard/reportes/ventas-categoria', permiso: 'REPORTES_VER' },
        { label: 'Ventas por vendedor', to: '/dashboard/reportes/ventas-vendedor', permiso: 'REPORTES_VER' },
        { label: 'Utilidad por producto', to: '/dashboard/reportes/utilidad-producto', permiso: 'REPORTES_VER' },
        { label: 'Comparativo de ventas', to: '/dashboard/reportes/comparativo-ventas', permiso: 'REPORTES_VER' },
      ],
    },
    {
      label: 'Compras y gastos',
      items: [
        { label: 'Compras', to: '/dashboard/reportes/compras', permiso: 'REPORTES_VER' },
        { label: 'Gastos por periodo', to: '/dashboard/reportes/gastos-periodo', permiso: 'REPORTES_VER' },
      ],
    },
    {
      label: 'Inventario y caja',
      items: [
        { label: 'Inventario valorizado', to: '/dashboard/reportes/inventario', permiso: 'REPORTES_VER' },
        { label: 'Cierres de caja', to: '/dashboard/reportes/cierres-caja', permiso: 'REPORTES_VER' },
      ],
    },
    {
      label: 'Cartera',
      items: [
        { label: 'Antigüedad por cobrar', to: '/dashboard/reportes/antiguedad-cobrar', permiso: 'REPORTES_VER' },
      ],
    },
  ],
}
