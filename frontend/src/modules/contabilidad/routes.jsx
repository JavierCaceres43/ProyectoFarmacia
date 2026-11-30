// Rutas del módulo "contabilidad". Se montan automáticamente bajo /dashboard.
import LibroDiario from './pages/LibroDiario.jsx'
import LibroMayor from './pages/LibroMayor.jsx'
import Balance from './pages/Balance.jsx'
import Activos from './pages/Activos.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  {
    path: 'contabilidad/libro-diario',
    element: <RequireAuth permiso="CONTABILIDAD_CONSULTAR"><LibroDiario /></RequireAuth>,
  },
  {
    path: 'contabilidad/libro-mayor',
    element: <RequireAuth permiso="CONTABILIDAD_CONSULTAR"><LibroMayor /></RequireAuth>,
  },
  {
    path: 'contabilidad/balance',
    element: <RequireAuth permiso="CONTABILIDAD_CONSULTAR"><Balance /></RequireAuth>,
  },
  {
    path: 'contabilidad/activos',
    element: <RequireAuth permiso="ACTIVOS_GESTIONAR"><Activos /></RequireAuth>,
  },
]
