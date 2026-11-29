// Rutas del módulo "caja".
// Se montan automáticamente bajo /dashboard (no edites App.jsx).
//
// Para agregar una pantalla:
//   import Listado from './pages/Listado.jsx'
//
//   export default [
//     { path: 'caja/listado', element: <Listado /> },
//   ]
//
import Cajas from './pages/Cajas.jsx'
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
]
