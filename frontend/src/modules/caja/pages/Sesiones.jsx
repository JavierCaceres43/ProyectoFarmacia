import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { cajasApi } from '../services/cajasApi.js';
import { operacionesApi } from '../services/operacionesApi.js';

const money = new Intl.NumberFormat('es-BO', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

function fechaHora(valor) {
  if (!valor) return '—';
  const fecha = new Date(valor);
  return Number.isNaN(fecha.getTime()) ? String(valor) : fecha.toLocaleString('es-BO');
}

export default function Sesiones() {
  const [sesiones, setSesiones] = useState([]);
  const [cajas, setCajas] = useState([]);
  const [filtros, setFiltros] = useState({ id_caja: '', desde: '', hasta: '' });
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [mensaje, setMensaje] = useState('');
  const [modal, setModal] = useState(null);
  const [formulario, setFormulario] = useState({});
  const [guardando, setGuardando] = useState(false);

  async function cargar() {
    setCargando(true);
    setError('');
    try {
      const [resSesiones, resCajas] = await Promise.all([
        operacionesApi.listarSesiones(filtros),
        cajasApi.listar({ todas: false }),
      ]);
      setSesiones(resSesiones?.data || []);
      setCajas(resCajas?.data || []);
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las sesiones de caja.');
    } finally {
      setCargando(false);
    }
  }

  useEffect(() => { cargar(); }, [filtros.id_caja, filtros.desde, filtros.hasta]);

  function abrirModal(tipo, datos = {}) {
    setMensaje('');
    setModal(tipo);
    setFormulario(datos);
  }

  function cerrarModal() {
    if (guardando) return;
    setModal(null);
    setFormulario({});
  }

  async function guardar(event) {
    event.preventDefault();
    if (guardando) return;
    setGuardando(true);
    setError('');
    setMensaje('');
    try {
      if (modal === 'abrir') {
        await operacionesApi.abrirSesion({
          id_caja: Number(formulario.id_caja),
          saldo_inicial: Number(formulario.saldo_inicial),
        });
        setMensaje('La caja se abrió correctamente.');
      } else {
        await operacionesApi.cerrarSesion(formulario.id_sesion, {
          saldo_contado: Number(formulario.saldo_contado),
          explicacion: formulario.explicacion || null,
        });
        setMensaje('La caja se cerró correctamente.');
      }
      setModal(null);
      setFormulario({});
      await cargar();
    } catch (err) {
      setError(err.message || 'No se pudo completar la operación.');
    } finally {
      setGuardando(false);
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Sesiones de caja</h1>
          <p className="module-subtitle">Abra, opere y cierre las sesiones de efectivo.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={() => abrirModal('abrir', { saldo_inicial: '0' })}>
          Abrir caja
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="filtro-caja">Caja</label>
          <select
            id="filtro-caja"
            value={filtros.id_caja}
            onChange={(e) => setFiltros({ ...filtros, id_caja: e.target.value })}
          >
            <option value="">Todas</option>
            {cajas.map((caja) => (
              <option key={caja.id_caja} value={caja.id_caja}>{caja.nombre}</option>
            ))}
          </select>
        </div>
        <div className="form-group">
          <label htmlFor="filtro-desde">Desde</label>
          <input id="filtro-desde" type="date" value={filtros.desde} onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="filtro-hasta">Hasta</label>
          <input id="filtro-hasta" type="date" value={filtros.hasta} onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando sesiones...</div>
      ) : sesiones.length === 0 ? (
        <div className="empty-state">No hay sesiones para los filtros seleccionados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Caja</th>
                  <th>Usuario</th>
                  <th>Apertura</th>
                  <th>Cierre</th>
                  <th>Saldo inicial</th>
                  <th>Esperado</th>
                  <th>Contado</th>
                  <th>Diferencia</th>
                  <th>Estado</th>
                  <th>Acciones</th>
                </tr>
              </thead>
              <tbody>
                {sesiones.map((s) => (
                  <tr key={s.id_sesion}>
                    <td>{s.caja}</td>
                    <td>{s.usuario}</td>
                    <td>{fechaHora(s.apertura)}</td>
                    <td>{fechaHora(s.cierre)}</td>
                    <td>{money.format(s.saldo_inicial || 0)}</td>
                    <td>{money.format(s.saldo_esperado || 0)}</td>
                    <td>{s.saldo_final == null ? '—' : money.format(s.saldo_final)}</td>
                    <td>{s.diferencia == null ? '—' : money.format(s.diferencia)}</td>
                    <td>{s.estado}</td>
                    <td className="cell-actions">
                      <Link className="btn btn-outline" to={`/dashboard/caja/movimientos/${s.id_sesion}`}>Movimientos</Link>
                      {s.estado === 'Abierta' && (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => abrirModal('cerrar', { id_sesion: s.id_sesion, caja: s.caja })}
                        >
                          Cerrar
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modal && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>{modal === 'abrir' ? 'Abrir caja' : `Cerrar ${formulario.caja}`}</h2>
            <form onSubmit={guardar}>
              {modal === 'abrir' ? (
                <>
                  <div className="form-group">
                    <label htmlFor="abrir-caja">Caja</label>
                    <select id="abrir-caja" required value={formulario.id_caja || ''} onChange={(e) => setFormulario({ ...formulario, id_caja: e.target.value })}>
                      <option value="">Seleccione una caja</option>
                      {cajas.map((caja) => <option key={caja.id_caja} value={caja.id_caja}>{caja.nombre}</option>)}
                    </select>
                  </div>
                  <div className="form-group">
                    <label htmlFor="abrir-saldo">Saldo inicial</label>
                    <input id="abrir-saldo" type="number" min="0" step="0.01" required value={formulario.saldo_inicial ?? ''} onChange={(e) => setFormulario({ ...formulario, saldo_inicial: e.target.value })} />
                  </div>
                </>
              ) : (
                <>
                  <div className="form-group">
                    <label htmlFor="cerrar-saldo">Efectivo contado</label>
                    <input id="cerrar-saldo" type="number" min="0" step="0.01" required value={formulario.saldo_contado ?? ''} onChange={(e) => setFormulario({ ...formulario, saldo_contado: e.target.value })} />
                  </div>
                  <div className="form-group">
                    <label htmlFor="cerrar-explicacion">Explicación (obligatoria si hay diferencia)</label>
                    <input id="cerrar-explicacion" type="text" maxLength={200} value={formulario.explicacion || ''} onChange={(e) => setFormulario({ ...formulario, explicacion: e.target.value })} />
                  </div>
                </>
              )}
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={cerrarModal} disabled={guardando}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Confirmar'}</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
