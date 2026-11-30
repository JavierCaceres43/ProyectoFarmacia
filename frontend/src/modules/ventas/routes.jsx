// Rutas del módulo "ventas".
// Se montan automáticamente bajo /dashboard (no edites App.jsx).

import RequireAuth from '../../components/RequireAuth.jsx'
import ModuleSection from '../../pages/ModuleSection.jsx'

export default [
  {
    path: 'ventas/nueva',
    element: (
      <RequireAuth permiso="VENTAS_REGISTRAR">
        <ModuleSection titulo="Nueva venta" />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/listar',
    element: (
      <RequireAuth permiso="VENTAS_CONSULTAR">
        <ModuleSection titulo="Listar ventas" />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/cobros',
    element: (
      <RequireAuth permiso="VENTAS_REGISTRAR">
        <ModuleSection titulo="Cobros" />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/devoluciones',
    element: (
      <RequireAuth permiso="VENTAS_DEVOLVER">
        <ModuleSection titulo="Devoluciones" />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/anulaciones',
    element: (
      <RequireAuth permiso="VENTAS_ANULAR">
        <ModuleSection titulo="Anulaciones" />
      </RequireAuth>
    ),
  },
  {
    path: 'ventas/cuentas-por-cobrar',
    element: (
      <RequireAuth permiso="CREDITO_GESTIONAR">
        <ModuleSection titulo="Cuentas por cobrar" />
      </RequireAuth>
    ),
  },
]
