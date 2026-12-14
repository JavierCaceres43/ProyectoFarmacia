import Productos from './pages/Productos.jsx'
import Categorias from './pages/Categorias.jsx'
import SugerenciaPrecios from './pages/SugerenciaPrecios.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  {
    path: 'catalogo/productos',
    element: (
      <RequireAuth permiso="PRODUCTOS_CONSULTAR">
        <Productos />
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
  {
    path: 'catalogo/sugerencia-precios',
    element: (
      <RequireAuth permiso="PRODUCTOS_CONSULTAR">
        <SugerenciaPrecios />
      </RequireAuth>
    ),
  },
]
