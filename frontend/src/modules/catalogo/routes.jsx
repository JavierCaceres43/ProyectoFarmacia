import ProductosPrueba from './pages/ProductosPrueba.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  {
    path: 'catalogo/productos',
    element: (
      <RequireAuth permiso="PRODUCTOS_CONSULTAR">
        <ProductosPrueba />
      </RequireAuth>
    ),
  },
]
