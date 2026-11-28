import Cajas from './pages/Cajas.jsx'
import SesionCaja from './pages/SesionCaja.jsx'
import MovimientosCaja from './pages/MovimientosCaja.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  {
    path: 'caja/cajas',
    element: (
      <RequireAuth permiso="CAJA_GESTIONAR">
        <Cajas />
      </RequireAuth>
    ),
  },
  {
    path: 'caja/sesiones',
    element: (
      <RequireAuth permiso="CAJA_OPERAR">
        <SesionCaja />
      </RequireAuth>
    ),
  },
  {
    path: 'caja/movimientos',
    element: (
      <RequireAuth permiso="CAJA_CONSULTAR">
        <MovimientosCaja />
      </RequireAuth>
    ),
  },
]
