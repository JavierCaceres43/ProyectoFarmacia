import RequireAuth from '../../components/RequireAuth.jsx'
import PlanCuentas from './pages/PlanCuentas.jsx'
import ModelosContables from './pages/ModelosContables.jsx'
import Periodos from './pages/Periodos.jsx'
import Asientos from './pages/Asientos.jsx'
import ActivosFijos from './pages/ActivosFijos.jsx'
import LibroDiario from './pages/LibroDiario.jsx'
import LibroMayor from './pages/LibroMayor.jsx'
import BalanceComprobacion from './pages/BalanceComprobacion.jsx'

export default [
  {
    path: 'contabilidad/plan-cuentas',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <PlanCuentas />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/modelos',
    element: (
      <RequireAuth permiso="CONTABILIDAD_GESTIONAR">
        <ModelosContables />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/periodos',
    element: (
      <RequireAuth permiso="PERIODOS_GESTIONAR">
        <Periodos />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/asientos',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <Asientos />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/activos',
    element: (
      <RequireAuth permiso="ACTIVOS_GESTIONAR">
        <ActivosFijos />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/libro-diario',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <LibroDiario />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/libro-mayor',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <LibroMayor />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/balance',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <BalanceComprobacion />
      </RequireAuth>
    ),
  },
]
