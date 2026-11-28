import { useEffect, useState } from 'react';
import { cajasApi } from '../services/cajasApi.js';
import { sesionOperativaApi } from '../services/sesionOperativaApi.js';

function fmtMonto(v) { const n = Number(v); return Number.isFinite(n) ? n.toFixed(2) : '0.00'; }

export default function SesionCaja() {
  const [cajas, setCajas] = useState([]);
  const [sesion, setSesion] = useState(null);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [okMsg, setOkMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [abrir, setAbrir] = useState({ id_caja: '', saldo_inicial: '0' });
  const [cerrar, setCerrar] = useState({ saldo_contado: '', explicacion: '' });
  const [forzar, setForzar] = useState({ saldo_contado: '', motivo: '' });
  const [showForzar, setShowForzar] = useState(false);

  async function cargar() {
    setCargando(true); setError('');
    try {
      const [cajasRes, sesionRes] = await Promise.all([cajasApi.listar({ todas: false }), sesionOperativaApi.actual()]);
      setCajas(cajasRes?.data || []);
      setSesion(sesionRes?.data || null);
    } catch (err) { setError(err.message || 'Error al cargar sesión de caja'); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []);

  async function onAbrir(e) {
    e.preventDefault(); setBusy(true); setError(''); setOkMsg('');
    try {
      await sesionOperativaApi.abrir(Number(abrir.id_caja), Number(abrir.saldo_inicial));
      setOkMsg('Caja abierta correctamente.'); setAbrir({ id_caja: '', saldo_inicial: '0' }); await cargar();
    } catch (err) { setError(err.message || 'Error al abrir caja'); }
    finally { setBusy(false); }
  }

  async function onCerrar(e) {
    e.preventDefault(); if (!sesion) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      const res = await sesionOperativaApi.cerrar(sesion.id_sesion, Number(cerrar.saldo_contado), cerrar.explicacion);
      const d = res?.data;
      setOkMsg(`Caja cerrada. Esperado: ${fmtMonto(d?.saldo_esperado)} | Contado: ${fmtMonto(d?.saldo_contado)} | Diferencia: ${fmtMonto(d?.diferencia)}`);
      setCerrar({ saldo_contado: '', explicacion: '' }); await cargar();
    } catch (err) { setError(err.message || 'Error al cerrar caja'); }
    finally { setBusy(false); }
  }

  async function onCerrarForzado(e) {
    e.preventDefault(); if (!sesion) return;
    if (!window.confirm('¿Forzar cierre de esta sesión? Esta acción queda registrada.')) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      const res = await sesionOperativaApi.cerrarForzado(sesion.id_sesion, Number(forzar.saldo_contado), forzar.motivo);
      const d = res?.data;
      setOkMsg(`Cierre forzado realizado. Diferencia: ${fmtMonto(d?.diferencia)}`);
      setForzar({ saldo_contado: '', motivo: '' }); setShowForzar(false); await cargar();
    } catch (err) { setError(err.message || 'Error al forzar cierre'); }
    finally { setBusy(false); }
  }

  if (cargando) return <p>Cargando sesión de caja...</p>;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Abrir/cerrar caja</h1>
          <p className="module-subtitle">Gestiona tu sesión de caja actual.</p>
        </div>
      </div>
      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {okMsg && <p style={{ color: 'green' }}>{okMsg}</p>}

      {!sesion ? (
        <div className="card" style={{ maxWidth: 560 }}>
          <h2>Abrir caja</h2>
          <form onSubmit={onAbrir}>
            <div className="form-group">
              <label htmlFor="caja-abrir">Caja</label>
              <select id="caja-abrir" value={abrir.id_caja} onChange={(e) => setAbrir({ ...abrir, id_caja: e.target.value })} required disabled={busy}>
                <option value="">Seleccione una caja</option>
                {cajas.map((c) => <option key={c.id_caja} value={c.id_caja}>{c.nombre}</option>)}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="saldo-inicial">Saldo inicial</label>
              <input id="saldo-inicial" type="number" min="0" step="0.01" value={abrir.saldo_inicial} onChange={(e) => setAbrir({ ...abrir, saldo_inicial: e.target.value })} required disabled={busy} />
            </div>
            <div className="cell-actions"><button type="submit" className="btn btn-primary" disabled={busy}>{busy ? 'Abriendo...' : 'Abrir caja'}</button></div>
          </form>
        </div>
      ) : (
        <div style={{ display: 'grid', gap: 16 }}>
          <div className="card">
            <h2>Sesión actual</h2>
            <p><strong>Caja:</strong> {sesion.caja}</p>
            <p><strong>Apertura:</strong> {sesion.apertura ? new Date(sesion.apertura).toLocaleString() : '-'}</p>
            <p><strong>Saldo inicial:</strong> {fmtMonto(sesion.saldo_inicial)}</p>
            <p><strong>Cobros efectivo:</strong> {fmtMonto(sesion.cobros_efectivo)}</p>
            <p><strong>Cobros no efectivo:</strong> {fmtMonto(sesion.cobros_no_efectivo)}</p>
            <p><strong>Ingresos:</strong> {fmtMonto(sesion.ingresos)}</p>
            <p><strong>Egresos:</strong> {fmtMonto(sesion.egresos)}</p>
            <p><strong>Saldo esperado:</strong> {fmtMonto(sesion.saldo_esperado)}</p>
          </div>

          <div className="card" style={{ maxWidth: 560 }}>
            <h2>Cerrar caja</h2>
            <form onSubmit={onCerrar}>
              <div className="form-group">
                <label htmlFor="saldo-contado">Efectivo contado</label>
                <input id="saldo-contado" type="number" min="0" step="0.01" value={cerrar.saldo_contado} onChange={(e) => setCerrar({ ...cerrar, saldo_contado: e.target.value })} required disabled={busy} />
              </div>
              <div className="form-group">
                <label htmlFor="explicacion">Explicación (si hay diferencia)</label>
                <input id="explicacion" type="text" maxLength={200} value={cerrar.explicacion} onChange={(e) => setCerrar({ ...cerrar, explicacion: e.target.value })} disabled={busy} />
              </div>
              <div className="cell-actions">
                <button type="submit" className="btn btn-primary" disabled={busy}>{busy ? 'Cerrando...' : 'Cerrar caja'}</button>
                <button type="button" className="btn btn-outline" onClick={() => setShowForzar((v) => !v)} disabled={busy}>Cierre forzado</button>
              </div>
            </form>
          </div>

          {showForzar && (
            <div className="card" style={{ maxWidth: 560 }}>
              <h2>Cierre forzado</h2>
              <p style={{ color: '#8a5a44' }}>Solo para gestores de caja. Requiere motivo y queda en historial.</p>
              <form onSubmit={onCerrarForzado}>
                <div className="form-group">
                  <label htmlFor="saldo-forzado">Efectivo contado</label>
                  <input id="saldo-forzado" type="number" min="0" step="0.01" value={forzar.saldo_contado} onChange={(e) => setForzar({ ...forzar, saldo_contado: e.target.value })} required disabled={busy} />
                </div>
                <div className="form-group">
                  <label htmlFor="motivo-forzado">Motivo</label>
                  <input id="motivo-forzado" type="text" maxLength={200} value={forzar.motivo} onChange={(e) => setForzar({ ...forzar, motivo: e.target.value })} required disabled={busy} />
                </div>
                <div className="cell-actions"><button type="submit" className="btn btn-outline" disabled={busy}>Confirmar cierre forzado</button></div>
              </form>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
