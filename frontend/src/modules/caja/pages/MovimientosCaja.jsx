import { useEffect, useState } from 'react';
import { sesionOperativaApi } from '../services/sesionOperativaApi.js';
import { movimientosCajaApi } from '../services/movimientosCajaApi.js';
import { useAuth } from '../../../services/AuthProvider.jsx';

function fmtMonto(v) { const n = Number(v); return Number.isFinite(n) ? n.toFixed(2) : '0.00'; }

export default function MovimientosCaja() {
  const { tienePermiso, usuario } = useAuth();
  const [sesion, setSesion] = useState(null);
  const [movimientos, setMovimientos] = useState([]);
  const [cobros, setCobros] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [okMsg, setOkMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [nuevo, setNuevo] = useState({ tipo: 'Ingreso', monto: '', concepto: '' });
  const [edit, setEdit] = useState(null); // {id_movimiento,monto,concepto}
  const [anular, setAnular] = useState(null); // {id_movimiento,motivo}
  const puedeGestionar = tienePermiso('CAJA_GESTIONAR');
  const puedeOperar = tienePermiso('CAJA_OPERAR');

  async function cargar() {
    setCargando(true); setError('');
    try {
      const ses = await sesionOperativaApi.actual();
      const s = ses?.data || null;
      setSesion(s);
      if (s?.id_sesion) {
        const res = await movimientosCajaApi.listar(s.id_sesion);
        setMovimientos(res?.data?.movimientos || []);
        setCobros(res?.data?.cobros || []);
      } else { setMovimientos([]); setCobros([]); }
    } catch (err) { setError(err.message || 'Error al cargar movimientos'); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []);

  async function onRegistrar(e) {
    e.preventDefault(); if (!sesion) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.registrar({ id_sesion: sesion.id_sesion, tipo: nuevo.tipo, monto: Number(nuevo.monto), concepto: nuevo.concepto });
      setNuevo({ tipo: 'Ingreso', monto: '', concepto: '' }); setOkMsg('Movimiento registrado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al registrar movimiento'); }
    finally { setBusy(false); }
  }

  async function onActualizar(e) {
    e.preventDefault(); if (!edit) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.actualizar(edit.id_movimiento, { monto: Number(edit.monto), concepto: edit.concepto });
      setEdit(null); setOkMsg('Movimiento actualizado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al actualizar movimiento'); }
    finally { setBusy(false); }
  }

  async function onAnular(e) {
    e.preventDefault(); if (!anular) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.anular(anular.id_movimiento, anular.motivo);
      setAnular(null); setOkMsg('Movimiento anulado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al anular movimiento'); }
    finally { setBusy(false); }
  }

  function puedeEditar(m) {
    if (m.estado !== 'Activo') return false;
    if (puedeGestionar) return true;
    return puedeOperar && m.id_usuario_registro === usuario?.id_usuario;
  }

  if (cargando) return <p>Cargando movimientos...</p>;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Movimientos de caja</h1>
          <p className="module-subtitle">Registra y consulta movimientos de la sesión actual.</p>
        </div>
      </div>
      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {okMsg && <p style={{ color: 'green' }}>{okMsg}</p>}

      {!sesion ? <p>No tienes una sesión de caja abierta.</p> : (
        <>
          <div className="card" style={{ marginBottom: 16 }}>
            <p><strong>Caja:</strong> {sesion.caja} | <strong>Sesión:</strong> {sesion.id_sesion} | <strong>Saldo esperado:</strong> {fmtMonto(sesion.saldo_esperado)}</p>
          </div>

          {puedeOperar && (
            <div className="card" style={{ maxWidth: 640, marginBottom: 16 }}>
              <h2>Nuevo movimiento</h2>
              <form onSubmit={onRegistrar}>
                <div className="form-group">
                  <label>Tipo</label>
                  <select value={nuevo.tipo} onChange={(e) => setNuevo({ ...nuevo, tipo: e.target.value })} disabled={busy}>
                    <option value="Ingreso">Ingreso</option>
                    <option value="Egreso">Egreso</option>
                  </select>
                </div>
                <div className="form-group">
                  <label>Monto</label>
                  <input type="number" min="0.01" step="0.01" value={nuevo.monto} onChange={(e) => setNuevo({ ...nuevo, monto: e.target.value })} required disabled={busy} />
                </div>
                <div className="form-group">
                  <label>Concepto</label>
                  <input type="text" maxLength={200} value={nuevo.concepto} onChange={(e) => setNuevo({ ...nuevo, concepto: e.target.value })} required disabled={busy} />
                </div>
                <div className="cell-actions"><button type="submit" className="btn btn-primary" disabled={busy}>Registrar</button></div>
              </form>
            </div>
          )}

          <div className="card table-card">
            <h2>Movimientos</h2>
            <div className="table-scroll">
              <table className="data-table">
                <thead><tr><th>Fecha</th><th>Tipo</th><th>Monto</th><th>Concepto</th><th>Estado</th><th>Acciones</th></tr></thead>
                <tbody>
                  {movimientos.length === 0 && <tr><td colSpan={6}>Sin movimientos.</td></tr>}
                  {movimientos.map((m) => (
                    <tr key={m.id_movimiento}>
                      <td>{m.fecha ? new Date(m.fecha).toLocaleString() : '-'}</td>
                      <td>{m.tipo}</td>
                      <td>{fmtMonto(m.monto)}</td>
                      <td>{m.concepto}{m.estado === 'Anulado' && m.motivo_anulacion ? ` (Motivo: ${m.motivo_anulacion})` : ''}</td>
                      <td>{m.estado}</td>
                      <td className="cell-actions">
                        <button type="button" className="btn btn-outline" disabled={!puedeEditar(m) || busy} onClick={() => setEdit({ id_movimiento: m.id_movimiento, monto: m.monto, concepto: m.concepto })}>Editar</button>
                        <button type="button" className="btn btn-outline" disabled={!puedeEditar(m) || busy} onClick={() => setAnular({ id_movimiento: m.id_movimiento, motivo: '' })}>Anular</button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>

          <div className="card table-card" style={{ marginTop: 16 }}>
            <h2>Cobros en efectivo / sesión</h2>
            <div className="table-scroll">
              <table className="data-table">
                <thead><tr><th>Fecha</th><th>Venta</th><th>Monto</th><th>Posterior</th></tr></thead>
                <tbody>
                  {cobros.length === 0 && <tr><td colSpan={4}>Sin cobros.</td></tr>}
                  {cobros.map((c) => (
                    <tr key={c.id_cobro}><td>{c.fecha ? new Date(c.fecha).toLocaleString() : '-'}</td><td>{c.id_venta}</td><td>{fmtMonto(c.monto)}</td><td>{c.cobro_de_credito ? 'Sí' : 'No'}</td></tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}

      {edit && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>Editar movimiento</h2>
            <form onSubmit={onActualizar}>
              <div className="form-group"><label>Monto</label><input type="number" min="0.01" step="0.01" value={edit.monto} onChange={(e) => setEdit({ ...edit, monto: e.target.value })} required disabled={busy} /></div>
              <div className="form-group"><label>Concepto</label><input type="text" maxLength={200} value={edit.concepto} onChange={(e) => setEdit({ ...edit, concepto: e.target.value })} required disabled={busy} /></div>
              <div className="cell-actions" style={{ justifyContent: 'flex-end' }}>
                <button type="button" className="btn btn-outline" onClick={() => setEdit(null)} disabled={busy}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={busy}>Guardar</button>
              </div>
            </form>
          </div>
        </div>
      )}

      {anular && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>Anular movimiento</h2>
            <form onSubmit={onAnular}>
              <div className="form-group"><label>Motivo</label><input type="text" maxLength={200} value={anular.motivo} onChange={(e) => setAnular({ ...anular, motivo: e.target.value })} required disabled={busy} /></div>
              <div className="cell-actions" style={{ justifyContent: 'flex-end' }}>
                <button type="button" className="btn btn-outline" onClick={() => setAnular(null)} disabled={busy}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={busy}>Anular</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
