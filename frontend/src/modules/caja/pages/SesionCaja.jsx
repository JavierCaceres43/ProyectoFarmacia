import { useEffect, useMemo, useState } from 'react';
import { cajasApi } from '../services/cajasApi.js';
import { sesionOperativaApi } from '../services/sesionOperativaApi.js';
import { useAuth } from '../../../services/AuthProvider.jsx';
import ConfirmDialog from '../components/ConfirmDialog.jsx';
import { fmtBs, fmtFechaHora } from '../utils/format.js';
import { DENOMINACIONES, useConfigCaja } from '../context/ConfigCajaContext.jsx';

function normalizar(texto) {
  return String(texto ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();
}

function TicketCierre({ data, config, onClose }) {
  if (!data?.sesion) return null;
  const s = data.sesion;
  const medios = data.medios || [];
  return (
    <div className="card" style={{ marginTop: 16 }}>
      <div className="cell-actions" style={{ justifyContent: 'space-between', alignItems: 'center' }}>
        <h2 style={{ margin: 0 }}>Comprobante de cierre</h2>
        <div className="cell-actions">
          <button type="button" className="btn btn-outline" onClick={() => window.print()}>Imprimir</button>
          <button type="button" className="btn btn-outline" onClick={onClose}>Cerrar vista</button>
        </div>
      </div>
      <div id="comprobante-cierre" className="comprobante-print">
        <p><strong>{config.nombreFarmacia}</strong></p>
        <p>Caja: {s.caja} | Sesión: {config.prefijoComprobante}{s.id_sesion}</p>
        <p>Cajero: {s.cajero}</p>
        <p>Apertura: {fmtFechaHora(s.apertura)}</p>
        <p>Cierre: {fmtFechaHora(s.cierre)}</p>
        <hr />
        <p>Saldo inicial: {fmtBs(s.saldo_inicial)}</p>
        <p>Ventas en efectivo: {fmtBs(s.cobros_efectivo)}</p>
        <p>Ventas por otros medios: {fmtBs(s.cobros_no_efectivo)}</p>
        <p>Ingresos: {fmtBs(s.ingresos)}</p>
        <p>Egresos: {fmtBs(s.egresos)}</p>
        <p><strong>Dinero que debería haber: {fmtBs(s.saldo_esperado)}</strong></p>
        <p><strong>Dinero contado: {fmtBs(s.saldo_final)}</strong></p>
        <p><strong>Diferencia: {fmtBs(s.diferencia)}</strong></p>
        <hr />
        <p><strong>Resumen por medio de pago</strong></p>
        {medios.length === 0 ? <p>Sin cobros.</p> : medios.map(m => <p key={m.id_medio}>{m.nombre}: {fmtBs(m.total)} ({m.cantidad_cobros})</p>)}
      </div>
      <style>{`@media print { body * { visibility: hidden !important; } #comprobante-cierre, #comprobante-cierre * { visibility: visible !important; } #comprobante-cierre { position: absolute; left: 0; top: 0; width: 100%; } @page { size: A4; margin: 12mm; } }
@media print and (max-width: 80mm) { @page { size: 80mm auto; margin: 3mm; } #comprobante-cierre { font-size: 12px; width: 80mm; } }`}</style>
    </div>
  );
}

export default function SesionCaja() {
  const { tienePermiso } = useAuth();
  const { config, actualizar } = useConfigCaja();
  const denominaciones = config.denominacionesActivas;
  const puedeOperar = tienePermiso('CAJA_OPERAR');
  const puedeGestionar = tienePermiso('CAJA_GESTIONAR');
  const [cajas, setCajas] = useState([]);
  const [sesion, setSesion] = useState(null);
  const [alertas, setAlertas] = useState([]);
  const [cerradas, setCerradas] = useState([]);
  const [resumenMedios, setResumenMedios] = useState([]);
  const [busquedaMedios, setBusquedaMedios] = useState('');
  const [busquedaDenominaciones, setBusquedaDenominaciones] = useState('');
  const [busquedaCerradas, setBusquedaCerradas] = useState('');
  const [comprobante, setComprobante] = useState(null);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [okMsg, setOkMsg] = useState('');
  const [busy, setBusy] = useState(false);
  const [abrir, setAbrir] = useState({ id_caja: '', saldo_inicial: '0' });
  const [saldoSugerido, setSaldoSugerido] = useState(null);
  const [conteo, setConteo] = useState(() => Object.fromEntries(denominaciones.map(d => [String(d), '0'])));
  const [explicacion, setExplicacion] = useState('');
  const [modoArqueo, setModoArqueo] = useState('cerrar'); // cerrar | parcial
  const [confirmForzar, setConfirmForzar] = useState(false);
  const [motivoForzar, setMotivoForzar] = useState('');
  const [borradorCaja, setBorradorCaja] = useState(() => ({
    denominacionesActivas: [...config.denominacionesActivas],
    toleranciaArqueo: String(config.toleranciaArqueo),
    prefijoComprobante: config.prefijoComprobante,
  }));
  const [okCaja, setOkCaja] = useState('');

  const totalContado = useMemo(() => denominaciones.reduce((acc, d) => acc + (Number(conteo[String(d)] || 0) * d), 0), [conteo, denominaciones]);
  const mediosFiltrados = useMemo(() => {
    const texto = normalizar(busquedaMedios.trim());
    return !texto ? resumenMedios : resumenMedios.filter((medio) => normalizar(
      `${medio.nombre} ${medio.tipo} ${medio.cantidad_cobros} ${medio.total}`,
    ).includes(texto));
  }, [resumenMedios, busquedaMedios]);
  const denominacionesFiltradas = useMemo(() => {
    const texto = normalizar(busquedaDenominaciones.trim());
    return !texto ? denominaciones : denominaciones.filter((denominacion) => normalizar(
      `Bs ${denominacion.toLocaleString('es-BO', { minimumFractionDigits: denominacion < 1 ? 2 : 0, maximumFractionDigits: 2 })} ${denominacion}`,
    ).includes(texto));
  }, [busquedaDenominaciones, denominaciones]);
  const cerradasFiltradas = useMemo(() => {
    const texto = normalizar(busquedaCerradas.trim());
    return !texto ? cerradas : cerradas.filter((s) => normalizar(
      `${s.caja} ${s.cajero} ${fmtFechaHora(s.cierre)} ${s.diferencia}`,
    ).includes(texto));
  }, [cerradas, busquedaCerradas]);
  const diferencia = useMemo(() => totalContado - Number(sesion?.saldo_esperado || 0), [totalContado, sesion]);
  const dentroDeTolerancia = Math.abs(diferencia) <= config.toleranciaArqueo;
  const estadoDif = dentroDeTolerancia ? 'cuadra' : diferencia > 0 ? 'sobra' : 'falta';

  function guardarPreferenciasCaja() {
    const tolerancia = Number(borradorCaja.toleranciaArqueo);
    if (!Number.isFinite(tolerancia) || tolerancia < 0 || tolerancia > 10000) {
      setError('La tolerancia debe ser un importe en Bs. entre 0 y 10 000.');
      return;
    }
    actualizar({
      denominacionesActivas: borradorCaja.denominacionesActivas,
      toleranciaArqueo: tolerancia,
      prefijoComprobante: borradorCaja.prefijoComprobante.trim().slice(0, 10),
    });
    setError(''); setOkCaja('Preferencias de caja guardadas para esta farmacia.');
  }

  async function cargar() {
    setCargando(true); setError('');
    try {
      const [cajasRes, sesionRes, alertasRes, cerradasRes] = await Promise.all([
        puedeOperar ? cajasApi.listar({ todas: false }) : Promise.resolve({ data: [] }),
        sesionOperativaApi.actual().catch(() => ({ data: null })),
        (puedeOperar || puedeGestionar) ? sesionOperativaApi.alertasAbiertas().catch(() => ({ data: [] })) : Promise.resolve({ data: [] }),
        (puedeOperar || puedeGestionar) ? sesionOperativaApi.cerradas(10).catch(() => ({ data: [] })) : Promise.resolve({ data: [] }),
      ]);
      const s = sesionRes?.data || null;
      setCajas(cajasRes?.data || []);
      setSesion(s);
      setAlertas(alertasRes?.data || []);
      setCerradas(cerradasRes?.data || []);
      if (s?.id_sesion) {
        const r = await sesionOperativaApi.resumenMedios(s.id_sesion).catch(() => ({ data: [] }));
        setResumenMedios(r?.data || []);
      } else setResumenMedios([]);
      if (!s && (cajasRes?.data || []).length === 1) setAbrir(a => ({ ...a, id_caja: String(cajasRes.data[0].id_caja) }));
    } catch (err) { setError(err.message || 'Error al cargar la sesión de caja'); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []); // eslint-disable-line

  useEffect(() => {
    if (!abrir.id_caja) { setSaldoSugerido(null); return; }
    let alive = true;
    sesionOperativaApi.saldoSugerido(abrir.id_caja).then(r => { if (alive) { const sug = Number(r?.data?.saldo_sugerido ?? 0); setSaldoSugerido(sug); setAbrir(a => ({ ...a, saldo_inicial: String(sug.toFixed(2)) })); } }).catch(() => { if (alive) setSaldoSugerido(null); });
    return () => { alive = false; };
  }, [abrir.id_caja]);

  async function onAbrir(e) {
    e.preventDefault(); if (busy || !puedeOperar) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      await sesionOperativaApi.abrir(Number(abrir.id_caja), Number(abrir.saldo_inicial));
      setOkMsg('Caja abierta correctamente.'); setAbrir({ id_caja: '', saldo_inicial: '0' }); await cargar();
    } catch (err) { setError(err.message || 'No se pudo abrir la caja'); }
    finally { setBusy(false); }
  }

  async function onCerrar(e) {
    e.preventDefault(); if (!sesion || busy || !puedeOperar) return;
    if (diferencia !== 0 && !explicacion.trim()) { setError('Hay diferencia en caja. Escriba una explicación antes de cerrar.'); return; }
    setBusy(true); setError(''); setOkMsg('');
    try {
      const res = await sesionOperativaApi.cerrar(sesion.id_sesion, Number(totalContado.toFixed(2)), explicacion.trim() || null);
      const d = res?.data;
      setOkMsg(`Caja cerrada. Dinero que debería haber: ${fmtBs(d?.saldo_esperado)}. Dinero contado: ${fmtBs(d?.saldo_contado)}. Diferencia: ${fmtBs(d?.diferencia)}.`);
      setConteo(Object.fromEntries(denominaciones.map(x => [String(x), '0']))); setExplicacion(''); setModoArqueo('cerrar');
      await cargar();
      const comp = await sesionOperativaApi.comprobante(sesion.id_sesion).catch(() => null);
      if (comp?.data) setComprobante(comp.data);
    } catch (err) { setError(err.message || 'No se pudo cerrar la caja'); }
    finally { setBusy(false); }
  }

  async function onCerrarForzado() {
    if (!sesion || busy || !puedeGestionar) return;
    setBusy(true); setError(''); setOkMsg('');
    try {
      const res = await sesionOperativaApi.cerrarForzado(sesion.id_sesion, Number(totalContado.toFixed(2)), motivoForzar.trim());
      const d = res?.data;
      setOkMsg(`Cierre forzado realizado. Diferencia: ${fmtBs(d?.diferencia)}.`);
      setConfirmForzar(false); setMotivoForzar(''); setExplicacion('');
      await cargar();
      const comp = await sesionOperativaApi.comprobante(sesion.id_sesion).catch(() => null);
      if (comp?.data) setComprobante(comp.data);
    } catch (err) { setError(err.message || 'No se pudo hacer el cierre forzado'); }
    finally { setBusy(false); }
  }

  async function verComprobante(id) {
    setError('');
    try { const r = await sesionOperativaApi.comprobante(id); setComprobante(r?.data || null); }
    catch (err) { setError(err.message || 'No se pudo cargar el comprobante'); }
  }

  if (cargando) return <p>Cargando sesión de caja...</p>;

  const colorDif = estadoDif === 'cuadra' ? '#1b7f3a' : estadoDif === 'sobra' ? '#b26a00' : '#b00020';
  const textoDif = estadoDif === 'cuadra'
    ? config.toleranciaArqueo > 0 ? `Dentro de la tolerancia de ${fmtBs(config.toleranciaArqueo)}` : 'Cuadra'
    : estadoDif === 'sobra' ? `Sobra ${fmtBs(diferencia)}` : `Falta ${fmtBs(Math.abs(diferencia))}`;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Abrir caja / Contar el dinero y cerrar</h1>
          <p className="module-subtitle">Use esta pantalla para abrir su caja, revisar el dinero esperado y contar el efectivo antes de cerrar.</p>
        </div>
      </div>
      <div aria-live="polite">
        {error && <p style={{ color: '#b00020' }}>Error: {error}</p>}
        {okMsg && <p style={{ color: '#1b7f3a' }}>{okMsg}</p>}
        {okCaja && <p style={{ color: '#1b7f3a' }}>{okCaja}</p>}
      </div>

      {alertas.length > 0 && (
        <div className="card" style={{ marginBottom: 16, borderLeft: '6px solid #b26a00' }}>
          <h2 style={{ marginTop: 0 }}>Sesiones abiertas de días anteriores</h2>
          {alertas.map(a => (
            <p key={a.id_sesion}><strong>{a.caja}</strong> — {a.cajero} — abierta el {fmtFechaHora(a.apertura)}</p>
          ))}
        </div>
      )}

      {puedeGestionar && (
        <details className="card" style={{ marginBottom: 16 }}>
          <summary style={{ cursor: 'pointer', fontWeight: 600 }}>Preferencias de arqueo (solo gestores)</summary>
          <p style={{ fontSize: 13, color: '#555' }}>Denominaciones disponibles, tolerancia en Bs. y prefijo del comprobante. Se guardan en esta farmacia.</p>
          <div className="form-group" style={{ maxWidth: 320, marginBottom: 12 }}>
            <label htmlFor="caja-prefijo">Prefijo de comprobante</label>
            <input id="caja-prefijo" maxLength={10} value={borradorCaja.prefijoComprobante} onChange={(e) => setBorradorCaja((a) => ({ ...a, prefijoComprobante: e.target.value }))} />
          </div>
          <div className="form-group" style={{ maxWidth: 320, marginBottom: 12 }}>
            <label htmlFor="caja-tolerancia">Tolerancia de arqueo (Bs)</label>
            <input id="caja-tolerancia" type="number" min="0" max="10000" step="0.01" value={borradorCaja.toleranciaArqueo} onChange={(e) => setBorradorCaja((a) => ({ ...a, toleranciaArqueo: e.target.value }))} />
          </div>
          <p style={{ marginBottom: 8 }}><strong>Denominaciones activas</strong></p>
          <div className="cell-actions" style={{ flexWrap: 'wrap', gap: 12 }}>
            {DENOMINACIONES.map((d) => (
              <label key={d} style={{ fontSize: 14 }}>
                <input type="checkbox" checked={borradorCaja.denominacionesActivas.includes(d)} onChange={(e) => setBorradorCaja((a) => ({
                  ...a,
                  denominacionesActivas: e.target.checked
                    ? [...a.denominacionesActivas, d].sort((x, y) => y - x)
                    : a.denominacionesActivas.filter((x) => x !== d),
                }))} /> Bs {d.toLocaleString('es-BO', { minimumFractionDigits: d < 1 ? 2 : 0, maximumFractionDigits: 2 })}
              </label>
            ))}
          </div>
          <div className="cell-actions" style={{ marginTop: 12 }}>
            <button type="button" className="btn btn-primary" onClick={guardarPreferenciasCaja}>Guardar preferencias</button>
          </div>
        </details>
      )}

      {!sesion ? (
        <div className="card" style={{ maxWidth: 620 }}>
          <h2>Abrir caja</h2>
          <form onSubmit={onAbrir}>
            <div className="form-group">
              <label htmlFor="abrir-caja">Caja</label>
              <select id="abrir-caja" value={abrir.id_caja} onChange={e => setAbrir(a => ({ ...a, id_caja: e.target.value }))} required disabled={busy || !puedeOperar}>
                <option value="">Seleccione una caja</option>
                {cajas.map(c => <option key={c.id_caja} value={c.id_caja}>{c.nombre}</option>)}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="abrir-saldo">Saldo inicial (Bs)</label>
              <input id="abrir-saldo" type="number" min="0" step="0.01" value={abrir.saldo_inicial} onChange={e => setAbrir(a => ({ ...a, saldo_inicial: e.target.value }))} required disabled={busy || !puedeOperar} />
              {saldoSugerido !== null && <small>Saldo sugerido según el último cierre: {fmtBs(saldoSugerido)}. Puede cambiarlo.</small>}
            </div>
            <div className="cell-actions"><button type="submit" className="btn btn-primary" disabled={busy || !puedeOperar}>{busy ? 'Abriendo...' : 'Abrir caja'}</button></div>
          </form>
        </div>
      ) : (
        <>
          <div className="card" style={{ marginBottom: 16 }}>
            <h2 style={{ marginTop: 0 }}>Sesión actual</h2>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(180px,1fr))', gap: 12 }}>
              {[['Caja', sesion.caja], ['Hora de apertura', fmtFechaHora(sesion.apertura)], ['Saldo inicial', fmtBs(sesion.saldo_inicial)],
                ['Ventas en efectivo', fmtBs(sesion.cobros_efectivo)], ['Ventas por otros medios', fmtBs(sesion.cobros_no_efectivo)],
                ['Ingresos', fmtBs(sesion.ingresos)], ['Egresos', fmtBs(sesion.egresos)], ['Dinero que debería haber', fmtBs(sesion.saldo_esperado)]].map(([k,v]) => (
                <div key={k} style={{ padding: 12, border: '1px solid #ddd', borderRadius: 8 }}><div style={{ fontSize: 13, color: '#555' }}>{k}</div><div style={{ fontSize: 20, fontWeight: 700 }}>{v}</div></div>
              ))}
            </div>
            {sesion.apertura_dias_anteriores && <p style={{ color: '#b26a00', marginTop: 12 }}><strong>Atención:</strong> esta sesión se abrió en un día anterior.</p>}
          </div>

          <div className="card" style={{ marginBottom: 16 }}>
            <h2 style={{ marginTop: 0 }}>Resumen por medio de pago</h2>
            {resumenMedios.length === 0 ? <p>Todavía no hay cobros registrados en esta sesión.</p> : (
              <>
                <div className="form-group" style={{ maxWidth: 320, marginBottom: 12 }}>
                  <label htmlFor="sesion-medios-buscar">Buscar medio</label>
                  <input id="sesion-medios-buscar" type="search" value={busquedaMedios}
                    onChange={(e) => setBusquedaMedios(e.target.value)}
                    placeholder="Nombre, tipo o total" />
                </div>
                <table width="100%" cellPadding="6" style={{ borderCollapse: 'collapse' }}><thead><tr><th align="left">Medio</th><th>Tipo</th><th>Cobros</th><th align="right">Total</th></tr></thead><tbody>
                  {mediosFiltrados.length === 0 && <tr><td colSpan={4}>No hay medios que coincidan con la búsqueda.</td></tr>}
                  {mediosFiltrados.map(m => <tr key={m.id_medio} style={{ borderTop: '1px solid #ddd' }}><td>{m.nombre}</td><td align="center">{m.tipo}</td><td align="center">{m.cantidad_cobros}</td><td align="right">{fmtBs(m.total)}</td></tr>)}
                </tbody></table>
              </>
            )}
          </div>

          <div className="card" style={{ marginBottom: 16, maxWidth: 760 }}>
            <h2 style={{ marginTop: 0 }}>Contar el dinero</h2>
            <div className="cell-actions" style={{ marginBottom: 12 }}>
              <button type="button" className={`btn ${modoArqueo==='cerrar'?'btn-primary':'btn-outline'}`} onClick={() => setModoArqueo('cerrar')}>Para cerrar caja</button>
              <button type="button" className={`btn ${modoArqueo==='parcial'?'btn-primary':'btn-outline'}`} onClick={() => setModoArqueo('parcial')}>Contar caja sin cerrar</button>
            </div>
            <div className="form-group" style={{ maxWidth: 320, marginBottom: 12 }}>
              <label htmlFor="sesion-denominaciones-buscar">Buscar billete / moneda</label>
              <input id="sesion-denominaciones-buscar" type="search" value={busquedaDenominaciones}
                onChange={(e) => setBusquedaDenominaciones(e.target.value)}
                placeholder="Valor, por ejemplo 50 o 0.5" />
            </div>
            <table width="100%" cellPadding="6" style={{ borderCollapse: 'collapse' }}><thead><tr><th align="left">Billete / moneda</th><th>Cantidad</th><th align="right">Subtotal</th></tr></thead><tbody>
              {denominacionesFiltradas.length === 0 && <tr><td colSpan={3}>No hay denominaciones que coincidan con la búsqueda.</td></tr>}
              {denominacionesFiltradas.map(d => {
                const cant = Number(conteo[String(d)] || 0);
                return <tr key={d} style={{ borderTop: '1px solid #ddd' }}>
                  <td>Bs {d.toLocaleString('es-BO', { minimumFractionDigits: d < 1 ? 2 : 0, maximumFractionDigits: 2 })}</td>
                  <td align="center"><input aria-label={`Cantidad Bs ${d}`} type="number" min="0" step="1" value={conteo[String(d)]} onChange={e => setConteo(c => ({ ...c, [String(d)]: e.target.value }))} style={{ width: 90 }} disabled={busy} /></td>
                  <td align="right">{fmtBs(cant * d)}</td>
                </tr>;
              })}
            </tbody></table>
            <div style={{ marginTop: 12, fontSize: 18 }}>
              <p><strong>Dinero contado:</strong> {fmtBs(totalContado)}</p>
              <p><strong>Dinero que debería haber:</strong> {fmtBs(sesion.saldo_esperado)}</p>
              <p style={{ color: colorDif, fontWeight: 700 }}><strong>Diferencia:</strong> {textoDif}</p>
            </div>
            {modoArqueo === 'cerrar' ? (
              <form onSubmit={onCerrar}>
                <div className="form-group">
                  <label htmlFor="explicacion-cierre">Explicación {diferencia !== 0 ? '(obligatoria si hay diferencia)' : '(opcional)'}</label>
                  <input id="explicacion-cierre" type="text" maxLength={200} value={explicacion} onChange={e => setExplicacion(e.target.value)} disabled={busy || !puedeOperar} />
                </div>
                <div className="cell-actions">
                  <button type="submit" className="btn btn-primary" disabled={busy || !puedeOperar}>{busy ? 'Cerrando...' : 'Contar el dinero y cerrar'}</button>
                  {puedeGestionar && <button type="button" className="btn btn-outline" onClick={() => setConfirmForzar(true)} disabled={busy}>Cierre forzado</button>}
                </div>
              </form>
            ) : <p style={{ color: '#555' }}>Conteo parcial: no guarda ni cierra la caja. Sirve para revisar el dinero durante el turno.</p>}
          </div>
        </>
      )}

      <div className="card">
        <h2 style={{ marginTop: 0 }}>Sesiones cerradas recientes</h2>
        {cerradas.length === 0 ? <p>Todavía no hay sesiones cerradas para mostrar.</p> : (
          <>
            <div className="form-group" style={{ maxWidth: 320, marginBottom: 12 }}>
              <label htmlFor="sesion-cerradas-buscar">Buscar sesión cerrada</label>
              <input id="sesion-cerradas-buscar" type="search" value={busquedaCerradas}
                onChange={(e) => setBusquedaCerradas(e.target.value)}
                placeholder="Caja, cajero, fecha o diferencia" />
            </div>
            <table width="100%" cellPadding="6" style={{ borderCollapse: 'collapse' }}><thead><tr><th>Caja</th><th>Cajero</th><th>Cierre</th><th align="right">Diferencia</th><th></th></tr></thead><tbody>
              {cerradasFiltradas.length === 0 && <tr><td colSpan={5}>No hay sesiones que coincidan con la búsqueda.</td></tr>}
              {cerradasFiltradas.map(s => <tr key={s.id_sesion} style={{ borderTop: '1px solid #ddd' }}><td>{s.caja}</td><td>{s.cajero}</td><td>{fmtFechaHora(s.cierre)}</td><td align="right" style={{ color: Number(s.diferencia)===0?'#1b7f3a':Number(s.diferencia)>0?'#b26a00':'#b00020' }}>{fmtBs(s.diferencia)}</td><td align="right"><button type="button" className="btn btn-outline" onClick={() => verComprobante(s.id_sesion)}>Reimprimir comprobante</button></td></tr>)}
            </tbody></table>
          </>
        )}
      </div>

      {comprobante && <TicketCierre data={comprobante} config={config} onClose={() => setComprobante(null)} />}

      {!sesion && okMsg && abrir.id_caja && puedeOperar && (
        <div className="card" style={{ marginTop: 16 }}>
          <h2 style={{ marginTop: 0 }}>Cambio de turno</h2>
          <p>Puede abrir una nueva sesión con la misma caja.</p>
          <button type="button" className="btn btn-primary" onClick={() => document.getElementById('abrir-caja')?.focus()}>Abrir nueva sesión</button>
        </div>
      )}

      <ConfirmDialog open={confirmForzar} title="Confirmar cierre forzado" message="Esta acción cerrará la sesión aunque tenga pendientes operativos normales. Quedará registrada en el historial. Esta acción no se puede deshacer." confirmLabel="Confirmar cierre forzado" cancelLabel="Cancelar" onCancel={() => { if (!busy) { setConfirmForzar(false); setMotivoForzar(''); } }} onConfirm={onCerrarForzado} busy={busy} requireReason reason={motivoForzar} onReasonChange={setMotivoForzar} reasonLabel="Motivo del cierre forzado" />
    </div>
  );
}
