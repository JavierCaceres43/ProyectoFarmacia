// Rutas del módulo "reportes".
// Se montan automáticamente bajo /dashboard (no edites App.jsx).

import RequireAuth from '../../components/RequireAuth.jsx'
import ModuleSection from '../../pages/ModuleSection.jsx'

export default [
  {
    path: 'reportes/ventas',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ModuleSection titulo="Reporte de ventas" />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/compras',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ModuleSection titulo="Reporte de compras" />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/inventario',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ModuleSection titulo="Inventario valorizado" />
      </RequireAuth>
    ),
  },
]
