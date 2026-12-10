import './contabilidad.css'
import RequireAuth from '../../components/RequireAuth.jsx'
import RequirePermisoAny from './components/RequirePermisoAny.jsx'
import { ConfigContabilidadProvider } from './context/ConfigContabilidadContext.jsx'
import Resumen from './pages/Resumen.jsx'
import PlanCuentas from './pages/PlanCuentas.jsx'
import ModelosContables from './pages/ModelosContables.jsx'
import Periodos from './pages/Periodos.jsx'
import Asientos from './pages/Asientos.jsx'
import ActivosFijos from './pages/ActivosFijos.jsx'
import LibroDiario from './pages/LibroDiario.jsx'
import LibroMayor from './pages/LibroMayor.jsx'
import Balance from './pages/Balance.jsx'
import BalanceGeneral from './pages/BalanceGeneral.jsx'
import Configuracion from './pages/Configuracion.jsx'

const conConfig = (element) => (
  <ConfigContabilidadProvider>
    <div className="cont-modulo">{element}</div>
  </ConfigContabilidadProvider>
)

const protegida = (permiso, Pagina) => conConfig(
  <RequireAuth permiso={permiso}><Pagina /></RequireAuth>,
)

const protegidaAny = (permisos, Pagina) => conConfig(
  <RequirePermisoAny permisos={permisos}><Pagina /></RequirePermisoAny>,
)

export default [
  { path: 'contabilidad/resumen', element: protegida('CONTABILIDAD_CONSULTAR', Resumen) },
  { path: 'contabilidad/plan-cuentas', element: protegidaAny(['CONTABILIDAD_CONSULTAR', 'MEDIOS_PAGO_GESTIONAR'], PlanCuentas) },
  { path: 'contabilidad/modelos', element: protegida('CONTABILIDAD_GESTIONAR', ModelosContables) },
  { path: 'contabilidad/periodos', element: protegida('PERIODOS_GESTIONAR', Periodos) },
  { path: 'contabilidad/asientos', element: protegida('CONTABILIDAD_CONSULTAR', Asientos) },
  { path: 'contabilidad/activos', element: protegidaAny(['ACTIVOS_GESTIONAR', 'CONTABILIDAD_CONSULTAR'], ActivosFijos) },
  { path: 'contabilidad/libro-diario', element: protegida('CONTABILIDAD_CONSULTAR', LibroDiario) },
  { path: 'contabilidad/libro-mayor', element: protegida('CONTABILIDAD_CONSULTAR', LibroMayor) },
  { path: 'contabilidad/balance', element: protegida('CONTABILIDAD_CONSULTAR', Balance) },
  { path: 'contabilidad/balance-general', element: protegida('CONTABILIDAD_CONSULTAR', BalanceGeneral) },
  { path: 'contabilidad/configuracion', element: protegida('CONTABILIDAD_CONSULTAR', Configuracion) },
]
