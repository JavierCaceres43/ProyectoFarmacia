import Cajas from './pages/Cajas.jsx'
import MediosPago from './pages/MediosPago.jsx'
import CuentasBancarias from './pages/CuentasBancarias.jsx'
import SesionCaja from './pages/SesionCaja.jsx'
import MovimientosCaja from './pages/MovimientosCaja.jsx'
import ReportesCaja from './pages/ReportesCaja.jsx'
import MovimientosBancarios from './pages/MovimientosBancarios.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  { path: 'caja/cajas', element: (<RequireAuth permiso="CAJA_GESTIONAR"><Cajas /></RequireAuth>) },
  { path: 'caja/medios-pago', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MediosPago /></RequireAuth>) },
  { path: 'caja/cuentas-bancarias', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><CuentasBancarias /></RequireAuth>) },
  { path: 'caja/sesiones', element: (<RequireAuth permiso="CAJA_OPERAR"><SesionCaja /></RequireAuth>) },
  { path: 'caja/movimientos', element: (<RequireAuth permiso="CAJA_CONSULTAR"><MovimientosCaja /></RequireAuth>) },
  { path: 'caja/reportes', element: (<RequireAuth permiso="CAJA_CONSULTAR"><ReportesCaja /></RequireAuth>) },
  { path: 'caja/movimientos-bancarios', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MovimientosBancarios /></RequireAuth>) },
]
