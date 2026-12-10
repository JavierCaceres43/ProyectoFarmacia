import { useEffect, useState } from 'react';
import { sesionOperativaApi } from '../services/sesionOperativaApi.js';
import { movimientosCajaApi } from '../services/movimientosCajaApi.js';
import { useAuth } from '../../../services/AuthProvider.jsx';
import ConfirmDialog from '../components/ConfirmDialog.jsx';
import TablaDatos from '../components/TablaDatos.jsx';
import { fmtBs, fmtFechaHora } from '../utils/format.js';
import { useConfigCaja } from '../context/ConfigCajaContext.jsx';

export default function MovimientosCaja() {
  const { tienePermiso, usuario } = useAuth();
  const { config, actualizar } = useConfigCaja();
  const [sesion, setSesion] = useState(null);
  const [movimientos, setMovimientos] = useState([]);
  const [cobros, setCobros] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [okMsg, setOkMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [nuevo, setNuevo] = useState({ tipo: 'Ingreso', monto: '', concepto: '' });
  const [edit, setEdit] = useState(null);
  const [anular, setAnular] = useState(null);
  const [filtro, setFiltro] = useState('');
  const [borradorConceptos, setBorradorConceptos] = useState(() => config.conceptosRapidos.map((c) => ({ ...c })));
  const [errorConceptos, setErrorConceptos] = useState('');
  const [okConceptos, setOkConceptos] = useState('');
  const puedeGestionar = tienePermiso('CAJA_GESTIONAR');
  const puedeOperar = tienePermiso('CAJA_OPERAR');

  async function cargar() {
    setCargando(true); setError('');
    try {
      const ses = await sesionOperativaApi.actual().catch(() => ({ data: null }));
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
  useEffect(() => { cargar(); }, []); // eslint-disable-line

  async function onRegistrar(e) {
    e.preventDefault(); if (!sesion || busy || !puedeOperar) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.registrar({ id_sesion: sesion.id_sesion, tipo: nuevo.tipo, monto: Number(nuevo.monto), concepto: nuevo.concepto.trim() });
      setNuevo({ tipo: 'Ingreso', monto: '', concepto: '' }); setOkMsg('Movimiento registrado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al registrar el movimiento'); }
    finally { setBusy(false); }
  }

  async function onActualizar() {
    if (!edit || busy) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.actualizar(edit.id_movimiento, { monto: Number(edit.monto), concepto: edit.concepto.trim() });
      setEdit(null); setOkMsg('Movimiento actualizado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al actualizar movimiento'); }
    finally { setBusy(false); }
  }

  async function onAnular() {
    if (!anular || busy) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await movimientosCajaApi.anular(anular.id_movimiento, anular.motivo.trim());
      setAnular(null); setOkMsg('Movimiento anulado.'); await cargar();
    } catch (err) { setError(err.message || 'Error al anular movimiento'); }
    finally { setBusy(false); }
  }

  function puedeEditar(m) {
    if (m.estado !== 'Activo' || m.solo_lectura) return false;
    if (puedeGestionar) return true;
    return puedeOperar && m.id_usuario_registro === usuario?.id_usuario;
  }

  function cambiarConcepto(indice, cambios) {
    setBorradorConceptos((actual) => actual.map((concepto, i) => (i === indice ? { ...concepto, ...cambios } : concepto)));
    setErrorConceptos(''); setOkConceptos('');
  }

  function guardarConceptos() {
    const limpios = borradorConceptos
      .map((c) => ({ etiqueta: c.etiqueta.trim(), tipo: c.tipo, concepto: c.concepto.trim() }))
      .filter((c) => c.etiqueta || c.concepto);
    if (limpios.length === 0) { setErrorConceptos('Deje al menos un concepto rápido.'); return; }
    if (limpios.length > 12) { setErrorConceptos('Máximo 12 conceptos rápidos.'); return; }
    if (limpios.some((c) => !c.etiqueta || !c.concepto)) {
      setErrorConceptos('Cada concepto necesita etiqueta y concepto.'); return;
    }
    actualizar({ conceptosRapidos: limpios });
    setBorradorConceptos(limpios);
    setErrorConceptos(''); setOkConceptos('Conceptos rápidos guardados para esta farmacia.');
  }

  const filtrados = movimientos.filter(m => {
    const q = filtro.trim().toLowerCase();
    if (!q) return true;
    return [m.tipo, m.concepto, m.estado, m.origen].some(v => String(v || '').toLowerCase().includes(q));
  });

  const metaMovimientos = {
    Caja: sesion?.caja || '-',
    Sesión: sesion?.id_sesion ?? '-',
    'Saldo esperado': sesion ? fmtBs(sesion.saldo_esperado) : '-',
  };

  const columnasMovimientos = [
    { clave: 'fecha', titulo: 'Fecha', render: m => fmtFechaHora(m.fecha) },
    { clave: 'tipo', titulo: 'Tipo' },
    { clave: 'monto', titulo: 'Monto', alinear: 'num', valor: m => Number(m.monto || 0), render: m => fmtBs(m.monto) },
    {
      clave: 'concepto', titulo: 'Concepto', valor: m => m.concepto || '-',
      render: m => <>{m.concepto}{m.estado === 'Anulado' && m.motivo_anulacion ? <div style={{ color: '#555', fontSize: 12 }}>Motivo: {m.motivo_anulacion}</div> : null}</>,
    },
    {
      clave: 'origen', titulo: 'Origen', valor: m => m.origen || 'Manual',
      render: m => <>{m.origen || 'Manual'}{m.solo_lectura ? <div style={{ fontSize: 12, color: '#555' }}>Corrija desde su módulo</div> : null}</>,
    },
    {
      clave: 'estado', titulo: 'Estado',
      render: m => <span style={{ padding: '2px 8px', borderRadius: 12, background: m.estado === 'Activo' ? '#e7f5ec' : '#f5e7e7', color: m.estado === 'Activo' ? '#1b7f3a' : '#8a1c1c' }}>{m.estado}</span>,
    },
    {
      clave: 'acciones', titulo: 'Acciones', exportar: false,
      render: m => (
        <div className="cell-actions">
          {puedeEditar(m) && <button type="button" className="btn btn-outline" disabled={busy} onClick={() => setEdit({ id_movimiento: m.id_movimiento, monto: m.monto, concepto: m.concepto })}>Editar</button>}
          {puedeEditar(m) && <button type="button" className="btn btn-outline" disabled={busy} onClick={() => setAnular({ id_movimiento: m.id_movimiento, motivo: '' })}>Anular</button>}
          {!puedeEditar(m) && <span style={{ color: '#777' }}>-</span>}
        </div>
      ),
    },
  ];

  const columnasCobros = [
    { clave: 'fecha', titulo: 'Fecha', render: c => fmtFechaHora(c.fecha) },
    { clave: 'id_venta', titulo: 'Venta' },
    { clave: 'monto', titulo: 'Monto', alinear: 'num', valor: c => Number(c.monto || 0), render: c => fmtBs(c.monto) },
    { clave: 'tipo', titulo: 'Tipo', valor: c => c.cobro_de_credito ? 'Cobro posterior' : 'Cobro de venta' },
  ];

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Movimientos de caja</h1>
          <p className="module-subtitle">Registre ingresos y egresos de la caja abierta. Los movimientos generados por otros módulos no se editan ni anulan desde aquí.</p>
        </div>
      </div>
      <div aria-live="polite">{error && <p style={{ color: '#b00020' }}>Error: {error}</p>}{okMsg && <p style={{ color: '#1b7f3a' }}>{okMsg}</p>}</div>

      {cargando ? (
        <div className="card table-card">
          <TablaDatos
            columnas={columnasMovimientos}
            filas={[]}
            cargando
            buscar={false}
            exportar={false}
            titulo="movimientos"
            archivo="movimientos-caja"
          />
        </div>
      ) : !sesion ? (
        <div className="card"><p>Todavía no tiene una caja abierta. Abra una caja para registrarámovimientos.</p></div>
      ) : (
        <>
          <div className="card" style={{ marginBottom: 16 }}>
            <p><strong>Caja:</strong> {sesion.caja} | <strong>Sesión:</strong> {sesion.id_sesion} | <strong>Dinero que debería haber:</strong> {fmtBs(sesion.saldo_esperado)}</p>
          </div>

          {puedeOperar && (
            <div className="card" style={{ maxWidth: 720, marginBottom: 16 }}>
              <h2 style={{ marginTop: 0 }}>Nuevo movimiento</h2>
              <div className="cell-actions" style={{ flexWrap: 'wrap', marginBottom: 12 }}>
                {config.conceptosRapidos.map(r => <button key={r.etiqueta} type="button" className="btn btn-outline" onClick={() => setNuevo(n => ({ ...n, tipo: r.tipo, concepto: r.concepto }))} disabled={busy}>{r.etiqueta}</button>)}
              </div>
              <form onSubmit={onRegistrar}>
                <div className="form-group"><label htmlFor="mov-tipo">Tipo</label><select id="mov-tipo" value={nuevo.tipo} onChange={e => setNuevo({ ...nuevo, tipo: e.target.value })} disabled={busy}><option value="Ingreso">Ingreso</option><option value="Egreso">Egreso</option></select></div>
                <div className="form-group"><label htmlFor="mov-monto">Monto (Bs)</label><input id="mov-monto" type="number" min="0.01" step="0.01" value={nuevo.monto} onChange={e => setNuevo({ ...nuevo, monto: e.target.value })} required disabled={busy} /></div>
                <div className="form-group"><label htmlFor="mov-concepto">Concepto</label><input id="mov-concepto" type="text" maxLength={200} value={nuevo.concepto} onChange={e => setNuevo({ ...nuevo, concepto: e.target.value })} required disabled={busy} /></div>
                <div className="cell-actions"><button type="submit" className="btn btn-primary" disabled={busy}>{busy ? 'Guardando...' : 'Registrar movimiento'}</button></div>
              </form>
            </div>
          )}

          {puedeGestionar && (
            <details className="card" style={{ marginBottom: 16 }}>
              <summary style={{ cursor: 'pointer', fontWeight: 600 }}>Personalizar conceptos rápidos (solo gestores)</summary>
              <p style={{ fontSize: 13, color: '#555' }}>Se guardan en esta farmacia. El operador solo ve los botones; no puede cambiarlos.</p>
              {errorConceptos && <p style={{ color: '#b00020' }}>{errorConceptos}</p>}
              {okConceptos && <p style={{ color: '#1b7f3a' }}>{okConceptos}</p>}
              <div style={{ display: 'grid', gap: 8 }}>
                {borradorConceptos.map((concepto, indice) => (
                  <div key={indice} className="cell-actions" style={{ flexWrap: 'wrap' }}>
                    <input aria-label={`Etiqueta ${indice + 1}`} maxLength={24} placeholder="Etiqueta" value={concepto.etiqueta} onChange={(e) => cambiarConcepto(indice, { etiqueta: e.target.value })} />
                    <select aria-label={`Tipo ${indice + 1}`} value={concepto.tipo} onChange={(e) => cambiarConcepto(indice, { tipo: e.target.value })}>
                      <option value="Egreso">Egreso</option>
                      <option value="Ingreso">Ingreso</option>
                    </select>
                    <input aria-label={`Concepto ${indice + 1}`} maxLength={80} placeholder="Concepto" value={concepto.concepto} onChange={(e) => cambiarConcepto(indice, { concepto: e.target.value })} />
                    <button type="button" className="btn btn-outline" onClick={() => setBorradorConceptos((actual) => actual.filter((_, i) => i !== indice))}>Quitar</button>
                  </div>
                ))}
              </div>
              <div className="cell-actions" style={{ marginTop: 12 }}>
                <button type="button" className="btn btn-outline" disabled={borradorConceptos.length >= 12} onClick={() => setBorradorConceptos((actual) => [...actual, { etiqueta: '', tipo: 'Egreso', concepto: '' }])}>+ Agregar concepto</button>
                <button type="button" className="btn btn-primary" onClick={guardarConceptos}>Guardar conceptos</button>
              </div>
            </details>
          )}

          <div className="card table-card">
            <h2 style={{ marginTop: 0, padding: '16px 16px 0' }}>Movimientos</h2>
            <div className="form-group" style={{ maxWidth: 320, margin: '12px 16px' }}><label htmlFor="mov-buscar">Buscar</label><input id="mov-buscar" value={filtro} onChange={e => setFiltro(e.target.value)} placeholder="Tipo, concepto, estado u origen" /></div>
            <TablaDatos
              columnas={columnasMovimientos}
              filas={filtrados}
              idFila={m => m.id_movimiento}
              titulo="movimientos"
              archivo="movimientos-caja"
              meta={metaMovimientos}
              buscar={false}
              filaClassName={m => m.estado === 'Anulado' ? 'caja-fila-anulada' : undefined}
              vacio="Todavía no hay movimientos que coincidan."
              imprimir
            />
          </div>

          <div className="card table-card" style={{ marginTop: 16 }}>
            <h2 style={{ marginTop: 0, padding: '16px 16px 0' }}>Cobros de la sesión</h2>
            <TablaDatos
              columnas={columnasCobros}
              filas={cobros}
              idFila={c => c.id_cobro}
              titulo="cobros"
              archivo={`cobros-caja-${sesion.id_sesion}`}
              meta={metaMovimientos}
              vacio="Todavía no hay cobros en esta sesión."
              imprimir
            />
          </div>
        </>
      )}

      <ConfirmDialog open={!!edit} title="Editar movimiento" message="Cambie el monto o el concepto. Esta acción queda registrada en el historial." confirmLabel="Guardar cambios" confirmTone="primary" onCancel={() => !busy && setEdit(null)} onConfirm={onActualizar} busy={busy}>
        {edit && <><div className="form-group"><label htmlFor="edit-monto">Monto (Bs)</label><input id="edit-monto" type="number" min="0.01" step="0.01" value={edit.monto} onChange={e => setEdit({ ...edit, monto: e.target.value })} disabled={busy} /></div><div className="form-group"><label htmlFor="edit-concepto">Concepto</label><input id="edit-concepto" type="text" maxLength={200} value={edit.concepto} onChange={e => setEdit({ ...edit, concepto: e.target.value })} disabled={busy} /></div></>}
      </ConfirmDialog>

      <ConfirmDialog open={!!anular} title="Anular movimiento" message="El movimiento quedará anulado y no contará en el saldo de caja. Esta acción no se puede deshacer." confirmLabel="Anular movimiento" onCancel={() => !busy && setAnular(null)} onConfirm={onAnular} busy={busy} requireReason reason={anular?.motivo || ''} onReasonChange={v => setAnular(a => ({ ...a, motivo: v }))} reasonLabel="Motivo de anulación" />
    </div>
  );
}
