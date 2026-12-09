import RequireAuth from '../../components/RequireAuth.jsx'
import ReporteVentas from './pages/ReporteVentas.jsx'
import ReporteCompras from './pages/ReporteCompras.jsx'
import ReporteInventario from './pages/ReporteInventario.jsx'
import AntiguedadCobrar from './pages/AntiguedadCobrar.jsx'
import UtilidadProducto from './pages/UtilidadProducto.jsx'

export default [
  {
    path: 'reportes/ventas',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteVentas />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/compras',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteCompras />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/inventario',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteInventario />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/antiguedad-cobrar',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <AntiguedadCobrar />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/utilidad-producto',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <UtilidadProducto />
      </RequireAuth>
    ),
  },
]
