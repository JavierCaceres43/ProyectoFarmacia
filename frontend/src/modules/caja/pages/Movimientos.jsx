import { useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';
import { operacionesApi } from '../services/operacionesApi.js';

const money = new Intl.NumberFormat('es-BO', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

function fechaHora(valor) {
  if (!valor) return '—';
  const fecha = new Date(valor);
  return Number.isNaN(fecha.getTime()) ? String(valor) : fecha.toLocaleString('es-BO');
}

export default function Movimientos() {
  const { idSesion } = useParams();
  const [sesiones, setSesiones] = useState([]);
  const [seleccion, setSeleccion] = useState(idSesion || '');
  const [detalle, setDetalle] = useState({ movimientos: [], cobros: [] });
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [mensaje, setMensaje] = useState('');
  const [formulario, setFormulario] = useState({ tipo: 'Ingreso', monto: '', concepto: '' });
  const [guardando, setGuardando] = useState(false);
  const [recarga, setRecarga] = useState(0);

  useEffect(() => { if (idSesion) setSeleccion(idSesion); }, [idSesion]);

  useEffect(() => {
    let activo = true;
    operacionesApi.listarSesiones()
      .then((res) => { if (activo) setSesiones(res?.data || []); })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar las sesiones.'); });
    return () => { activo = false; };
  }, [recarga]);

  useEffect(() => {
    if (!seleccion) {
      setDetalle({ movimientos: [], cobros: [] });
      setCargando(false);
      return;
    }
    let activo = true;
    setCargando(true);
    setError('');
    operacionesApi.consultarMovimientos(seleccion)
      .then((res) => { if (activo) setDetalle(res?.data || { movimientos: [], cobros: [] }); })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los movimientos.'); })
      .finally(() => { if (activo) setCargando(false); });
    return () => { activo = false; };
  }, [seleccion, recarga]);

  const sesion = sesiones.find((s) => String(s.id_sesion) === String(seleccion));
  const abierta = sesion?.estado === 'Abierta';

  async function registrar(event) {
    event.preventDefault();
    if (guardando || !abierta) return;
    setGuardando(true);
    setError('');
    setMensaje('');
    try {
      await operacionesApi.registrarMovimiento(seleccion, {
        tipo: formulario.tipo,
        monto: Number(formulario.monto),
        concepto: formulario.concepto.trim(),
      });
      setFormulario({ tipo: 'Ingreso', monto: '', concepto: '' });
      setMensaje('Movimiento registrado.');
      setRecarga((valor) => valor + 1);
    } catch (err) {
      setError(err.message || 'No se pudo registrar el movimiento.');
    } finally {
      setGuardando(false);
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Movimientos de caja</h1>
          <p className="module-subtitle">Ingresos, egresos y cobros de una sesión.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="selector-sesion">Sesión de caja</label>
          <select id="selector-sesion" value={seleccion} onChange={(e) => setSeleccion(e.target.value)}>
            <option value="">Seleccione una sesión</option>
            {sesiones.map((s) => (
              <option key={s.id_sesion} value={s.id_sesion}>
                {s.caja} · {s.usuario} · {fechaHora(s.apertura)} · {s.estado}
              </option>
            ))}
          </select>
        </div>
      </div>

      {!seleccion ? (
        <div className="empty-state">Seleccione una sesión para ver sus movimientos.</div>
      ) : cargando ? (
        <div className="loading-state" role="status">Cargando movimientos...</div>
      ) : (
        <>
          {abierta && (
            <section className="card form-card">
              <h2>Registrar movimiento</h2>
              <form onSubmit={registrar} className="form-grid">
                <div className="form-group">
                  <label htmlFor="mov-tipo">Tipo</label>
                  <select id="mov-tipo" value={formulario.tipo} onChange={(e) => setFormulario({ ...formulario, tipo: e.target.value })}>
                    <option value="Ingreso">Ingreso</option>
                    <option value="Egreso">Egreso</option>
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="mov-monto">Monto</label>
                  <input id="mov-monto" type="number" min="0.01" step="0.01" required value={formulario.monto} onChange={(e) => setFormulario({ ...formulario, monto: e.target.value })} />
                </div>
                <div className="form-group">
                  <label htmlFor="mov-concepto">Concepto</label>
                  <input id="mov-concepto" type="text" maxLength={200} required value={formulario.concepto} onChange={(e) => setFormulario({ ...formulario, concepto: e.target.value })} />
                </div>
                <div className="form-group">
                  <button type="submit" className="btn btn-primary" disabled={guardando}>
                    {guardando ? 'Guardando...' : 'Guardar'}
                  </button>
                </div>
              </form>
            </section>
          )}

          <section className="card table-card">
            <h2>Movimientos manuales</h2>
            <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr><th>Fecha</th><th>Tipo</th><th>Concepto</th><th>Monto</th></tr>
                </thead>
                <tbody>
                  {detalle.movimientos.length === 0 ? (
                    <tr><td colSpan={4}>No hay movimientos manuales.</td></tr>
                  ) : detalle.movimientos.map((m) => (
                    <tr key={m.id_movimiento}>
                      <td>{fechaHora(m.fecha)}</td>
                      <td>{m.tipo}</td>
                      <td>{m.concepto}</td>
                      <td>{money.format(m.monto || 0)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>

          <section className="card table-card">
            <h2>Cobros de la sesión</h2>
            <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr><th>Fecha</th><th>Venta</th><th>Monto</th><th>Cobro de crédito</th></tr>
                </thead>
                <tbody>
                  {detalle.cobros.length === 0 ? (
                    <tr><td colSpan={4}>No hay cobros registrados.</td></tr>
                  ) : detalle.cobros.map((c) => (
                    <tr key={c.id_cobro}>
                      <td>{fechaHora(c.fecha)}</td>
                      <td>{c.id_venta}</td>
                      <td>{money.format(c.monto || 0)}</td>
                      <td>{c.cobro_de_credito ? 'Sí' : 'No'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        </>
      )}
    </div>
  );
}
