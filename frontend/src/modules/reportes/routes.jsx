import './reportes.css'
import RequireAuth from '../../components/RequireAuth.jsx'
import ReporteVentas from './pages/ReporteVentas.jsx'
import ReporteCompras from './pages/ReporteCompras.jsx'
import ReporteInventario from './pages/ReporteInventario.jsx'
import AntiguedadCobrar from './pages/AntiguedadCobrar.jsx'
import UtilidadProducto from './pages/UtilidadProducto.jsx'
import VentasCliente from './pages/VentasCliente.jsx'
import GastosPeriodo from './pages/GastosPeriodo.jsx'
import CierresCaja from './pages/CierresCaja.jsx'
import VentasCategoria from './pages/VentasCategoria.jsx'
import VentasVendedor from './pages/VentasVendedor.jsx'
import UltimosMovimientos from './pages/UltimosMovimientos.jsx'
import ComparativoVentas from './pages/ComparativoVentas.jsx'

export default [
  {
    path: 'reportes/ventas',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteVentas />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/compras',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteCompras />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/inventario',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ReporteInventario />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/antiguedad-cobrar',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <AntiguedadCobrar />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/utilidad-producto',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <UtilidadProducto />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/ventas-cliente',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <VentasCliente />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/gastos-periodo',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <GastosPeriodo />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/cierres-caja',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <CierresCaja />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/ventas-categoria',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <VentasCategoria />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/ventas-vendedor',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <VentasVendedor />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/ultimos-movimientos',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <UltimosMovimientos />
      </RequireAuth>
    ),
  },
  {
    path: 'reportes/comparativo-ventas',
    element: (
      <RequireAuth permiso="REPORTES_VER">
        <ComparativoVentas />
      </RequireAuth>
    ),
  },
]
