// Rutas del módulo "caja". Se montan automáticamente bajo /dashboard.
import Cajas from './pages/Cajas.jsx';
import Sesiones from './pages/Sesiones.jsx';
import Movimientos from './pages/Movimientos.jsx';
import MediosPago from './pages/MediosPago.jsx';
import CuentasBancarias from './pages/CuentasBancarias.jsx';
import RequireAuth from '../../components/RequireAuth.jsx';

export default [
  {
    path: 'caja/cajas',
    element: <RequireAuth permiso="CAJA_GESTIONAR"><Cajas /></RequireAuth>,
  },
  {
    path: 'caja/sesiones',
    element: <RequireAuth permiso="CAJA_OPERAR"><Sesiones /></RequireAuth>,
  },
  {
    path: 'caja/movimientos',
    element: <RequireAuth permiso="CAJA_OPERAR"><Movimientos /></RequireAuth>,
  },
  {
    path: 'caja/movimientos/:idSesion',
    element: <RequireAuth permiso="CAJA_OPERAR"><Movimientos /></RequireAuth>,
  },
  {
    path: 'caja/medios-pago',
    element: <RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><MediosPago /></RequireAuth>,
  },
  {
    path: 'caja/cuentas-bancarias',
    element: <RequireAuth permiso="MEDIOS_PAGO_GESTIONAR"><CuentasBancarias /></RequireAuth>,
  },
];
