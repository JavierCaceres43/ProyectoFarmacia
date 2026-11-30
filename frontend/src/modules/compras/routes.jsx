import './compras.css'
import ConsultarCompras from './pages/ConsultarCompras.jsx'
import RegistrarCompra from './pages/RegistrarCompra.jsx'
import DetalleCompra from './pages/DetalleCompra.jsx'
import Gastos from './pages/Gastos.jsx'

export default [
  { path: 'compras/consultar', element: <ConsultarCompras /> },
  { path: 'compras/registrar', element: <RegistrarCompra /> },
  { path: 'compras/costos-adicionales', element: <ConsultarCompras modo="costos" /> },
  { path: 'compras/recepcion', element: <ConsultarCompras modo="recepcion" /> },
  { path: 'compras/pagos', element: <ConsultarCompras modo="pagos" /> },
  { path: 'compras/devolucion', element: <ConsultarCompras modo="devolucion" /> },
  { path: 'compras/gastos', element: <Gastos /> },
  { path: 'compras/:id', element: <DetalleCompra /> },
]
