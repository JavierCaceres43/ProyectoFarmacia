import './compras.css'
import ConsultarCompras from './pages/ConsultarCompras.jsx'
import RegistrarCompra from './pages/RegistrarCompra.jsx'
import DetalleCompra from './pages/DetalleCompra.jsx'
import Gastos from './pages/Gastos.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  { path: 'compras/consultar', element: (<RequireAuth permiso="COMPRAS_CONSULTAR"><ConsultarCompras /></RequireAuth>) },
  { path: 'compras/registrar', element: (<RequireAuth permiso="COMPRAS_REGISTRAR"><RegistrarCompra /></RequireAuth>) },
  { path: 'compras/costos-adicionales', element: (<RequireAuth permiso="COMPRAS_REGISTRAR"><ConsultarCompras modo="costos" /></RequireAuth>) },
  { path: 'compras/recepcion', element: (<RequireAuth permiso="RECEPCION_REGISTRAR"><ConsultarCompras modo="recepcion" /></RequireAuth>) },
  { path: 'compras/pagos', element: (<RequireAuth permiso="COMPRAS_PAGAR"><ConsultarCompras modo="pagos" /></RequireAuth>) },
  { path: 'compras/devolucion', element: (<RequireAuth permiso="COMPRAS_REGISTRAR"><ConsultarCompras modo="devolucion" /></RequireAuth>) },
  { path: 'compras/gastos', element: (<RequireAuth permiso="GASTOS_REGISTRAR"><Gastos /></RequireAuth>) },
  { path: 'compras/:id', element: (<RequireAuth permiso="COMPRAS_CONSULTAR"><DetalleCompra /></RequireAuth>) },
]
