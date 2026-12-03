import './inventario.css'
import Existencias from './pages/Existencias.jsx'
import Lotes from './pages/Lotes.jsx'
import Movimientos from './pages/Movimientos.jsx'
import Ajustes from './pages/Ajustes.jsx'
import AlertasVencimiento from './pages/AlertasVencimiento.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  { path: 'inventario/existencias', element: (<RequireAuth permiso="INVENTARIO_CONSULTAR"><Existencias /></RequireAuth>) },
  { path: 'inventario/lotes', element: (<RequireAuth permiso="INVENTARIO_CONSULTAR"><Lotes /></RequireAuth>) },
  { path: 'inventario/movimientos', element: (<RequireAuth permiso="INVENTARIO_CONSULTAR"><Movimientos /></RequireAuth>) },
  { path: 'inventario/ajustes', element: (<RequireAuth permiso="INVENTARIO_AJUSTAR"><Ajustes /></RequireAuth>) },
  { path: 'inventario/alertas-vencimiento', element: (<RequireAuth permiso="INVENTARIO_CONSULTAR"><AlertasVencimiento /></RequireAuth>) },
]
