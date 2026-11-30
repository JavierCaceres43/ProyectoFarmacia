// Rutas del módulo "contabilidad".
// Se montan automáticamente bajo /dashboard (no edites App.jsx).

import RequireAuth from '../../components/RequireAuth.jsx'
import ModuleSection from '../../pages/ModuleSection.jsx'

export default [
  {
    path: 'contabilidad/plan-cuentas',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <ModuleSection titulo="Plan de cuentas" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/modelos',
    element: (
      <RequireAuth permiso="CONTABILIDAD_GESTIONAR">
        <ModuleSection titulo="Modelos contables" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/periodos',
    element: (
      <RequireAuth permiso="PERIODOS_GESTIONAR">
        <ModuleSection titulo="Periodos" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/asientos',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <ModuleSection titulo="Asientos" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/activos',
    element: (
      <RequireAuth permiso="ACTIVOS_GESTIONAR">
        <ModuleSection titulo="Activos fijos" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/libro-diario',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <ModuleSection titulo="Libro diario" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/libro-mayor',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <ModuleSection titulo="Libro mayor" />
      </RequireAuth>
    ),
  },
  {
    path: 'contabilidad/balance',
    element: (
      <RequireAuth permiso="CONTABILIDAD_CONSULTAR">
        <ModuleSection titulo="Balance de comprobación" />
      </RequireAuth>
    ),
  },
]
