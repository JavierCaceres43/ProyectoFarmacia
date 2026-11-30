import Cajas from './pages/Cajas.jsx'
import MediosPago from './pages/MediosPago.jsx'
import CuentasBancarias from './pages/CuentasBancarias.jsx'
import SesionCaja from './pages/SesionCaja.jsx'
import MovimientosCaja from './pages/MovimientosCaja.jsx'
import ReportesCaja from './pages/ReportesCaja.jsx'
import MovimientosBancarios from './pages/MovimientosBancarios.jsx'
import ResumenFinanciero from './pages/ResumenFinanciero.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'
import { useAuth } from '../../services/AuthProvider.jsx'

function PermisoResumen({ children }) {
  const { tienePermiso } = useAuth()
  if (!tienePermiso('CAJA_CONSULTAR') && !tienePermiso('MEDIOS_PAGO_GESTIONAR')) {
    return (
      <div className="module-page">
        <div className="module-header"><h1>No tiene permiso para esta sección</h1></div>
        <div className="empty-state">Consulte con una administradora si necesita acceso.</div>
      </div>
    )
  }
  return children
}

export default [
  { path: 'caja/cajas', element: (<RequireAuth permiso="CAJA_GESTIONAR"><Cajas /></RequireAuth>) },
  { path: 'caja/medios-pago', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MediosPago /></RequireAuth>) },
  { path: 'caja/cuentas-bancarias', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><CuentasBancarias /></RequireAuth>) },
  { path: 'caja/sesiones', element: (<RequireAuth permiso="CAJA_OPERAR"><SesionCaja /></RequireAuth>) },
  { path: 'caja/movimientos', element: (<RequireAuth permiso="CAJA_CONSULTAR"><MovimientosCaja /></RequireAuth>) },
  { path: 'caja/reportes', element: (<RequireAuth permiso="CAJA_CONSULTAR"><ReportesCaja /></RequireAuth>) },
  { path: 'caja/movimientos-bancarios', element: (<RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MovimientosBancarios /></RequireAuth>) },
  { path: 'caja/resumen-financiero', element: (<RequireAuth><PermisoResumen><ResumenFinanciero /></PermisoResumen></RequireAuth>) },
]
