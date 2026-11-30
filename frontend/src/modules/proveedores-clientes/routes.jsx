import './proveedores-clientes.css'
import Proveedores from './pages/Proveedores.jsx'
import Clientes from './pages/Clientes.jsx'
import SaldosClientes from './pages/SaldosClientes.jsx'
import SaldosProveedores from './pages/SaldosProveedores.jsx'

export default [
  { path: 'proveedores-clientes/proveedores', element: <Proveedores /> },
  { path: 'proveedores-clientes/clientes', element: <Clientes /> },
  { path: 'proveedores-clientes/saldos-clientes', element: <SaldosClientes /> },
  { path: 'proveedores-clientes/saldos-proveedores', element: <SaldosProveedores /> },
]
