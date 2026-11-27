import ProductosPrueba from './pages/ProductosPrueba.jsx'
import Categorias from './pages/Categorias.jsx'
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
  {
    path: 'catalogo/categorias',
    element: (
      <RequireAuth permiso="PRODUCTOS_GESTIONAR">
        <Categorias />
      </RequireAuth>
    ),
  },
]
