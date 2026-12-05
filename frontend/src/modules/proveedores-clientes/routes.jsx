import './proveedores-clientes.css'
import Proveedores from './pages/Proveedores.jsx'
import Clientes from './pages/Clientes.jsx'
import SaldosClientes from './pages/SaldosClientes.jsx'
import SaldosProveedores from './pages/SaldosProveedores.jsx'
import PreciosProveedores from './pages/PreciosProveedores.jsx'
import RequireAuth from '../../components/RequireAuth.jsx'

export default [
  { path: 'proveedores-clientes/proveedores', element: (<RequireAuth permiso="PROVEEDORES_GESTIONAR"><Proveedores /></RequireAuth>) },
  { path: 'proveedores-clientes/clientes', element: (<RequireAuth permiso="CLIENTES_GESTIONAR"><Clientes /></RequireAuth>) },
  { path: 'proveedores-clientes/saldos-clientes', element: (<RequireAuth permiso="CLIENTES_GESTIONAR"><SaldosClientes /></RequireAuth>) },
  { path: 'proveedores-clientes/saldos-proveedores', element: (<RequireAuth permiso="PROVEEDORES_GESTIONAR"><SaldosProveedores /></RequireAuth>) },
  { path: 'proveedores-clientes/precios-proveedor', element: (<RequireAuth permiso="PROVEEDORES_GESTIONAR"><PreciosProveedores /></RequireAuth>) },
]
