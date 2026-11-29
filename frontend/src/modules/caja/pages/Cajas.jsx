import { useEffect, useState } from 'react';
import { cajasApi } from '../services/cajasApi.js';
import ConfirmDialog from '../components/ConfirmDialog.jsx';

export default function Cajas() {
  const [cajas, setCajas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [nombre, setNombre] = useState('');
  const [editando, setEditando] = useState(null);
  const [busqueda, setBusqueda] = useState('');
  const [filtroEstado, setFiltroEstado] = useState('Todas');
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(null);

  async function cargar() {
    setCargando(true); setError('');
    try { const res = await cajasApi.listar({ todas: true }); setCajas(res?.data || []); }
    catch (err) { setError(err.message || 'Error al cargar cajas'); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []);

  async function onSubmit(e) {
    e.preventDefault(); if (busy) return;
    setBusy(true); setError('');
    try {
      if (editando) { await cajasApi.renombrar(editando.id_caja, nombre.trim()); setEditando(null); }
      else { await cajasApi.registrar(nombre.trim()); }
      setNombre(''); await cargar();
    } catch (err) { setError(err.message || 'No se pudo guardar'); }
    finally { setBusy(false); }
  }

  async function ejecutarConfirmado() {
    if (!confirm || busy) return;
    setBusy(true); setError('');
    try { await confirm.action(); setConfirm(null); await cargar(); }
    catch (err) { setError(err.message || 'No se pudo completar la acción'); }
    finally { setBusy(false); }
  }

  const filtradas = cajas.filter(c => {
    const q = busqueda.trim().toLowerCase();
    const okQ = !q || String(c.nombre || '').toLowerCase().includes(q);
    const okE = filtroEstado === 'Todas' ? true : c.estado === filtroEstado;
    return okQ && okE;
  });

  return (
    <div className="module-page">
      <div className="module-header"><div><p className="module-kicker">Caja y tesorería</p><h1>Cajas</h1><p className="module-subtitle">Cree, renombre, habilite, deshabilite o elimine cajas.</p></div></div>
      <div aria-live="polite">{error && <p style={{ color: '#b00020' }}>Error: {error}</p>}</div>
      <div className="card" style={{ marginBottom: 16, maxWidth: 640 }}>
        <h2 style={{ marginTop: 0 }}>{editando ? 'Renombrar caja' : 'Nueva caja'}</h2>
        <form onSubmit={onSubmit}>
          <div className="form-group"><label htmlFor="caja-nombre">Nombre de la caja</label><input id="caja-nombre" type="text" maxLength={50} value={nombre} onChange={e => setNombre(e.target.value)} required disabled={busy} /></div>
          <div className="cell-actions">
            <button type="submit" className="btn btn-primary" disabled={busy}>{busy ? 'Guardando...' : editando ? 'Guardar cambios' : 'Crear caja'}</button>
            {editando && <button type="button" className="btn btn-outline" disabled={busy} onClick={() => { setEditando(null); setNombre(''); }}>Cancelar</button>}
          </div>
        </form>
      </div>
      <div className="card table-card">
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginBottom: 12 }}>
          <div className="form-group" style={{ margin: 0 }}><label htmlFor="caja-buscar">Buscar</label><input id="caja-buscar" value={busqueda} onChange={e => setBusqueda(e.target.value)} placeholder="Nombre de caja" /></div>
          <div className="form-group" style={{ margin: 0 }}><label htmlFor="caja-estado">Estado</label><select id="caja-estado" value={filtroEstado} onChange={e => setFiltroEstado(e.target.value)}><option>Todas</option><option>Activa</option><option>Inactiva</option></select></div>
        </div>
        {cargando ? <p>Cargando...</p> : (
          <div className="table-scroll"><table className="data-table"><thead><tr><th>Nombre</th><th>Estado</th><th>Acciones</th></tr></thead><tbody>
            {filtradas.length === 0 && <tr><td colSpan={3}>Todavía no hay cajas. Pulse “Nueva caja” para crear la primera.</td></tr>}
            {filtradas.map(c => (
              <tr key={c.id_caja}>
                <td>{c.nombre}</td>
                <td><span style={{ padding: '2px 8px', borderRadius: 12, background: c.estado==='Activa'?'#e7f5ec':'#f5e7e7', color: c.estado==='Activa'?'#1b7f3a':'#8a1c1c' }}>{c.estado}</span></td>
                <td className="cell-actions">
                  <button type="button" className="btn btn-outline" disabled={busy} onClick={() => { setEditando(c); setNombre(c.nombre); }}>Renombrar</button>
                  {c.estado === 'Activa'
                    ? <button type="button" className="btn btn-outline" disabled={busy} onClick={() => setConfirm({ title: 'Deshabilitar caja', message: `Se deshabilitará la caja "${c.nombre}". Podrá habilitarla después.`, confirmLabel: 'Deshabilitar', action: () => cajasApi.deshabilitar(c.id_caja) })}>Deshabilitar</button>
                    : <button type="button" className="btn btn-outline" disabled={busy} onClick={() => setConfirm({ title: 'Habilitar caja', message: `Se habilitará la caja "${c.nombre}".`, confirmLabel: 'Habilitar', confirmTone: 'primary', action: () => cajasApi.habilitar(c.id_caja) })}>Habilitar</button>}
                  <button type="button" className="btn btn-outline" disabled={busy} onClick={() => setConfirm({ title: 'Eliminar caja', message: `Se eliminará la caja "${c.nombre}". Esta acción no se puede deshacer y solo funciona si nunca se usó.`, confirmLabel: 'Eliminar', action: () => cajasApi.eliminar(c.id_caja) })}>Eliminar</button>
                </td>
              </tr>
            ))}
          </tbody></table></div>
        )}
      </div>
      <ConfirmDialog open={!!confirm} title={confirm?.title} message={confirm?.message} confirmLabel={confirm?.confirmLabel} confirmTone={confirm?.confirmTone || 'danger'} onCancel={() => !busy && setConfirm(null)} onConfirm={ejecutarConfirmado} busy={busy} />
    </div>
  );
}
