import './inventario.css'
import Existencias from './pages/Existencias.jsx'
import Lotes from './pages/Lotes.jsx'
import Movimientos from './pages/Movimientos.jsx'
import Ajustes from './pages/Ajustes.jsx'
import AlertasVencimiento from './pages/AlertasVencimiento.jsx'

export default [
  { path: 'inventario/existencias', element: <Existencias /> },
  { path: 'inventario/lotes', element: <Lotes /> },
  { path: 'inventario/movimientos', element: <Movimientos /> },
  { path: 'inventario/ajustes', element: <Ajustes /> },
  { path: 'inventario/alertas-vencimiento', element: <AlertasVencimiento /> },
]
