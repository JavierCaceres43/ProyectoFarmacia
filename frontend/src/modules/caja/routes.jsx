import './caja.css'
import Cajas from './pages/Cajas.jsx'
import MediosPago from './pages/MediosPago.jsx'
import CuentasBancarias from './pages/CuentasBancarias.jsx'
import SesionCaja from './pages/SesionCaja.jsx'
import MovimientosCaja from './pages/MovimientosCaja.jsx'
import ReportesCaja from './pages/ReportesCaja.jsx'
import MovimientosBancarios from './pages/MovimientosBancarios.jsx'
import ResumenFinanciero from './pages/ResumenFinanciero.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'
import RequirePermisoAny from './components/RequirePermisoAny.jsx'
import { ConfigCajaProvider } from './context/ConfigCajaContext.jsx'

const conConfig = (element) => (
  <ConfigCajaProvider>
    <div className="caja-modulo">{element}</div>
  </ConfigCajaProvider>
)

export default [
  { path: 'caja/cajas', element: conConfig(<RequireAuth permiso="CAJA_GESTIONAR"><Cajas /></RequireAuth>) },
  { path: 'caja/medios-pago', element: conConfig(<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MediosPago /></RequireAuth>) },
  { path: 'caja/cuentas-bancarias', element: conConfig(<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><CuentasBancarias /></RequireAuth>) },
  { path: 'caja/sesiones', element: conConfig(<RequireAuth permiso="CAJA_OPERAR"><SesionCaja /></RequireAuth>) },
  {
    path: 'caja/movimientos',
    element: conConfig(
      <RequirePermisoAny permisos={['CAJA_CONSULTAR', 'CAJA_OPERAR', 'CAJA_GESTIONAR']}>
        <MovimientosCaja />
      </RequirePermisoAny>,
    ),
  },
  { path: 'caja/reportes', element: conConfig(<RequireAuth permiso="CAJA_CONSULTAR"><ReportesCaja /></RequireAuth>) },
  { path: 'caja/movimientos-bancarios', element: conConfig(<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MovimientosBancarios /></RequireAuth>) },
  {
    path: 'caja/resumen-financiero',
    element: conConfig(
      <RequirePermisoAny permisos={['CAJA_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR']}>
        <ResumenFinanciero />
      </RequirePermisoAny>,
    ),
  },
]
