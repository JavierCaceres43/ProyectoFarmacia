import './ventas.css'
import RequireAuth from '../../components/RequireAuth.jsx'
import DashboardVentas from './pages/DashboardVentas.jsx'
import NuevaVenta from './pages/NuevaVenta.jsx'
import ListarVentas from './pages/ListarVentas.jsx'
import Cobros from './pages/Cobros.jsx'
import Devoluciones from './pages/Devoluciones.jsx'
import Anulaciones from './pages/Anulaciones.jsx'
import CuentasPorCobrar from './pages/CuentasPorCobrar.jsx'

export default [
  {
    path: 'ventas/dashboard',
    element: (
      <RequireAuth permiso="VENTAS_CONSULTAR">
        <DashboardVentas />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/nueva',
    element: (
      <RequireAuth permiso="VENTAS_REGISTRAR">
        <NuevaVenta />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/listar',
    element: (
      <RequireAuth permiso="VENTAS_CONSULTAR">
        <ListarVentas />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/cobros',
    element: (
      <RequireAuth permiso="VENTAS_REGISTRAR">
        <Cobros />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/devoluciones',
    element: (
      <RequireAuth permiso="VENTAS_DEVOLVER">
        <Devoluciones />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/anulaciones',
    element: (
      <RequireAuth permiso="VENTAS_ANULAR">
        <Anulaciones />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/cuentas-por-cobrar',
    element: (
      <RequireAuth permiso="CREDITO_GESTIONAR">
        <CuentasPorCobrar />
      </RequireAuth>
    ),
  },
]
