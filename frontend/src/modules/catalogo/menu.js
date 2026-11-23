export default {
  grupo: 'Catálogo de productos',
  icono: 'box',
  orden: 3,
  items: [
    { label: 'Productos', to: '/dashboard/catalogo/productos', permiso: 'PRODUCTOS_CONSULTAR' },
    { label: 'Categorías', to: '/dashboard/catalogo/categorias', permiso: 'PRODUCTOS_GESTIONAR' },
    { label: 'Códigos de barras/QR', to: '/dashboard/catalogo/codigos', permiso: 'PRODUCTOS_GESTIONAR' },
    { label: 'Sugerencia de precios', to: '/dashboard/catalogo/sugerencia-precios', permiso: 'PRODUCTOS_CONSULTAR' },
  ],
}