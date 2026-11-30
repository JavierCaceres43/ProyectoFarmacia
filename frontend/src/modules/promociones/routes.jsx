// Rutas del módulo "promociones".
// Se montan automáticamente bajo /dashboard (no edites App.jsx).

import RequireAuth from '../../components/RequireAuth.jsx'
import ModuleSection from '../../pages/ModuleSection.jsx'

export default [
  {
    path: 'promociones/campanas',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <ModuleSection titulo="Campañas" />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/promociones',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <ModuleSection titulo="Promociones" />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/historial',
    element: (
      <RequireAuth permiso="PROMOCIONES_GESTIONAR">
        <ModuleSection titulo="Historial de campañas" />
      </RequireAuth>
    ),
  },
  {
    path: 'promociones/reporte-descuentos',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ModuleSection titulo="Reporte de descuentos" />
      </RequireAuth>
    ),
  },
]
