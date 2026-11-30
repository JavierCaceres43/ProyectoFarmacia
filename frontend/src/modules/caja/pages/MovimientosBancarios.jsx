import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useAuth } from '../../../services/AuthProvider.jsx';
import { movimientosBancariosApi } from '../services/movimientosBancariosApi.js';
import { cuentasBancariasApi } from '../services/cuentasBancariasApi.js';
import { sesionesCajaApi } from '../services/sesionesCajaApi.js';
import ConfirmTesoreria from '../components/ConfirmTesoreria.jsx';
import TablaDatos from '../components/TablaDatos.jsx';

const fmtBob = (v) => new Intl.NumberFormat('es-BO', { style: 'currency', currency: 'BOB' }).format(Number(v || 0));
const today = () => new Date().toISOString().slice(0, 10);
const TIPOS = ['Depósito','Retiro','Comisión','Transferencia','Ajuste'];
const TIPOS_REGISTRABLES = TIPOS.filter(t => t !== 'Depósito' && t !== 'Transferencia');
function csvEscape(v){ const s=String(v??''); return /[",\n;]/.test(s)?`"${s.replace(/"/g,'""')}"`:s; }
function downloadCsv(name, rows){ const bom='\uFEFF'; const csv=rows.map(r=>r.map(csvEscape).join(';')).join('\n'); const blob=new Blob([bom+csv],{type:'text/csv;charset=utf-8;'}); const a=document.createElement('a'); a.href=URL.createObjectURL(blob); a.download=name; a.click(); URL.revokeObjectURL(a.href); }

export default function MovimientosBancarios(){
  const { tienePermiso } = useAuth();
  const puedeGestionar = tienePermiso('MEDIOS_PAGO_GESTIONAR');
  const [cuentas,setCuentas]=useState([]);
  const [f,setF]=useState({id_cuenta:'',desde:'',hasta:'',tipo:'',estado:'',conciliado:''});
  const [rows,setRows]=useState([]);
  const [totalesFilas,setTotalesFilas]=useState([]);
  const [saldo,setSaldo]=useState(null);
  const [loading,setLoading]=useState(false);
  const [error,setError]=useState('');
  const [msg,setMsg]=useState('');
  const [form,setForm]=useState({id_cuenta:'',tipo:'Depósito',monto:'',referencia:'',fecha:today()});
  const [dep,setDep]=useState({id_cuenta:'',id_sesion:'',monto:'',referencia:''});
  const [transferencia,setTransferencia]=useState({id_cuenta_origen:'',id_cuenta_destino:'',monto:'',referencia:'',fecha:today()});
  const [sesionActual,setSesionActual]=useState(null);
  const [busyId,setBusyId]=useState(null);
  const [confirm,setConfirm]=useState(null);

  async function cargarCuentas(){ try{ const r=await cuentasBancariasApi.listar({todas:true}); setCuentas(r?.data||[]);}catch{} }
  async function cargarSesion(){ try{ const r=await sesionesCajaApi.actual(); setSesionActual(r?.data||null); if(r?.data?.id_sesion) setDep(d=>({...d,id_sesion:String(r.data.id_sesion)})); }catch{} }
  async function cargar(parametros = f){
    setLoading(true); setError('');
    try{
      const params={...parametros}; Object.keys(params).forEach(k=>{ if(params[k]==='') delete params[k]; });
      if(params.conciliado!==undefined) params.conciliado = params.conciliado==='true';
      const paramsTotales = { ...params }; delete paramsTotales.conciliado;
      const [r, rt] = await Promise.all([
        movimientosBancariosApi.listar(params),
        movimientosBancariosApi.listar(paramsTotales),
      ]);
      setRows(r?.data||[]); setTotalesFilas(rt?.data||[]);
      if(parametros.id_cuenta){ const s=await movimientosBancariosApi.saldo(parametros.id_cuenta); setSaldo(s?.data?.saldo ?? s?.saldo ?? null); } else setSaldo(null);
    }catch(e){ setError(e.message||'Error al cargar movimientos'); }
    finally{ setLoading(false); }
  }
  useEffect(()=>{ cargarCuentas(); cargarSesion(); cargar(); },[]); // eslint-disable-line

  const totales = useMemo(() => {
    const activos = totalesFilas.filter(r => r.estado !== 'Anulado');
    const conciliados = activos.filter(r => r.conciliado);
    const pendientes = activos.filter(r => !r.conciliado);
    return {
      conciliados: conciliados.length,
      pendientes: pendientes.length,
      conciliadoBs: conciliados.reduce((suma, r) => suma + Number(r.monto || 0), 0),
      pendienteBs: pendientes.reduce((suma, r) => suma + Number(r.monto || 0), 0),
    };
  }, [totalesFilas]);

  function alternarPendientes(){
    const nuevo = { ...f, conciliado: f.conciliado === 'false' ? '' : 'false' };
    setF(nuevo); cargar(nuevo);
  }

  function nombreCuenta(id) {
    const c = cuentas.find(item => String(item.id_cuenta) === String(id));
    return c ? `${c.banco} - ${c.numero}` : `#${id}`;
  }

  function pedirConfirmacion(config) {
    if (busyId) return;
    setConfirm({ reason: '', requireReason: false, ...config });
  }

  async function ejecutarConfirmado() {
    const actual = confirm;
    setConfirm(null);
    if (actual?.action) await actual.action(actual.reason);
  }

  function pedirRegistro(e){
    e.preventDefault();
    if (busyId) return;
    pedirConfirmacion({
      title: 'Registrar movimiento bancario',
      message: `Se registrará un movimiento de ${form.tipo} por ${fmtBob(form.monto)} en la cuenta ${nombreCuenta(form.id_cuenta)}.`,
      confirmLabel: 'Registrar',
      confirmTone: 'primary',
      action: () => ejecutarRegistro(),
    });
  }

  async function ejecutarRegistro(){
    setBusyId('registro'); setError(''); setMsg('');
    try{
      await movimientosBancariosApi.registrar({...form,monto:Number(form.monto),id_cuenta:Number(form.id_cuenta)});
      setMsg('Movimiento bancario registrado.'); setForm(s=>({...s,monto:'',referencia:''})); cargar();
    }catch(e){ setError(e.message||'No se pudo registrar'); }
    finally{ setBusyId(null); }
  }

  function pedirDeposito(e){
    e.preventDefault();
    if (busyId) return;
    pedirConfirmacion({
      title: 'Depósito desde caja',
      message: `Se registrará un depósito de ${fmtBob(dep.monto)} desde la sesión #${dep.id_sesion} a la cuenta ${nombreCuenta(dep.id_cuenta)}.`,
      confirmLabel: 'Depositar',
      confirmTone: 'primary',
      action: () => ejecutarDeposito(),
    });
  }

  async function ejecutarDeposito(){
    setBusyId('deposito'); setError(''); setMsg('');
    try{
      await movimientosBancariosApi.depositarDesdeCaja({...dep,monto:Number(dep.monto),id_cuenta:Number(dep.id_cuenta),id_sesion:Number(dep.id_sesion)});
      setMsg('Depósito desde caja registrado.'); setDep(d=>({...d,monto:'',referencia:''})); cargar(); cargarSesion();
    }catch(e){ setError(e.message||'No se pudo registrar el depósito'); }
    finally{ setBusyId(null); }
  }

  function pedirTransferencia(e){
    e.preventDefault();
    if (busyId) return;
    if(!transferencia.id_cuenta_origen || !transferencia.id_cuenta_destino){ setError('Seleccione las dos cuentas de la transferencia.'); return; }
    if(transferencia.id_cuenta_origen===transferencia.id_cuenta_destino){ setError('Las cuentas de origen y destino deben ser distintas.'); return; }
    const monto=Number(transferencia.monto);
    if(!Number.isFinite(monto) || monto<=0){ setError('El monto debe ser mayor que cero.'); return; }
    pedirConfirmacion({
      title: 'Transferencia entre cuentas propias',
      message: `Se transferirán ${fmtBob(monto)} desde ${nombreCuenta(transferencia.id_cuenta_origen)} hacia ${nombreCuenta(transferencia.id_cuenta_destino)}.`,
      confirmLabel: 'Transferir',
      confirmTone: 'primary',
      action: () => ejecutarTransferencia(),
    });
  }

  async function ejecutarTransferencia(){
    setBusyId('transferencia');
    setError(''); setMsg('');
    try{
      await movimientosBancariosApi.transferir({
        ...transferencia,
        monto:Number(transferencia.monto),
        id_cuenta_origen:Number(transferencia.id_cuenta_origen),
        id_cuenta_destino:Number(transferencia.id_cuenta_destino),
      });
      setMsg('Transferencia registrada en ambas cuentas.');
      setTransferencia(s=>({...s,monto:'',referencia:''}));
      cargar();
    }catch(e){ setError(e.message||'No se pudo registrar la transferencia'); } finally{ setBusyId(null); }
  }

  function pedirAnular(row){
    if (!puedeGestionar) return;
    pedirConfirmacion({
      title: 'Anular movimiento bancario',
      message: `El movimiento #${row.id_movimiento} quedará anulado y no contará en el saldo. Esta acción no se puede deshacer.`,
      confirmLabel: 'Anular',
      confirmTone: 'danger',
      requireReason: true,
      reasonLabel: 'Motivo de anulación',
      action: (motivo) => ejecutarAnular(row, motivo),
    });
  }

  async function ejecutarAnular(row, motivo){
    setBusyId(row.id_movimiento); setError(''); setMsg('');
    try{ await movimientosBancariosApi.anular(row.id_movimiento,motivo); setMsg('Movimiento anulado.'); cargar(); }catch(e){ setError(e.message||'No se pudo anular'); } finally{ setBusyId(null); }
  }

  function pedirConciliar(row){
    if (!puedeGestionar) return;
    pedirConfirmacion({
      title: row.conciliado ? 'Desconciliar movimiento' : 'Conciliar movimiento',
      message: row.conciliado
        ? `¿Desea marcar como no conciliado el movimiento #${row.id_movimiento}?`
        : `¿Desea marcar como conciliado el movimiento #${row.id_movimiento}?`,
      confirmLabel: row.conciliado ? 'Desconciliar' : 'Conciliar',
      confirmTone: 'primary',
      action: () => ejecutarConciliar(row),
    });
  }

  async function ejecutarConciliar(row){
    setBusyId(row.id_movimiento); setError(''); setMsg('');
    try{ await movimientosBancariosApi.conciliar(row.id_movimiento,!row.conciliado); setMsg(row.conciliado?'Movimiento desconciliado.':'Movimiento conciliado.'); cargar(); }catch(e){ setError(e.message||'No se pudo actualizar conciliación'); } finally{ setBusyId(null); }
  }

  function exportar(){
    const rowsCsv=[['Fecha','Cuenta','Banco','Tipo','Monto','Referencia','Estado','Conciliado','Sesión','Mov. caja','Usuario','Motivo anulación']];
    rows.forEach(r=>rowsCsv.push([r.fecha,r.cuenta_numero,r.banco,r.tipo,r.monto,r.referencia||'',r.estado,r.conciliado?'Sí':'No',r.id_sesion||'',r.id_movimiento_caja||'',r.usuario_registro||'',r.motivo_anulacion||'']));
    downloadCsv(`movimientos-bancarios-${today()}.csv`, rowsCsv);
  }

  const columnas = [
    { clave: 'fecha', titulo: 'Fecha', valor: r => r.fecha, render: r => String(r.fecha || '').replace('T', ' ').slice(0, 16) },
    { clave: 'cuenta', titulo: 'Cuenta', valor: r => `${r.banco || ''} ${r.cuenta_numero || ''}`.trim() },
    { clave: 'tipo', titulo: 'Tipo' },
    { clave: 'monto', titulo: 'Monto', alinear: 'num', valor: r => Number(r.monto || 0), render: r => fmtBob(r.monto) },
    { clave: 'referencia', titulo: 'Referencia', valor: r => r.referencia || '-' },
    { clave: 'estado', titulo: 'Estado' },
    { clave: 'conciliado', titulo: 'Conciliado', valor: r => r.conciliado ? 'Sí' : 'No' },
    {
      clave: 'origen', titulo: 'Origen',
      valor: r => r.id_movimiento_caja ? `Caja #${r.id_movimiento_caja}` : r.id_grupo_transferencia ? `Transferencia #${r.id_grupo_transferencia}` : 'Manual',
    },
    {
      clave: 'acciones', titulo: 'Acciones', ocultar: true,
      render: r => (
        <div className="cell-actions">
          {puedeGestionar && <button className="px-2 py-1 border rounded" disabled={busyId === r.id_movimiento || r.estado === 'Anulado'} onClick={() => pedirConciliar(r)}>{r.conciliado ? 'Desconciliar' : 'Conciliar'}</button>}
          {puedeGestionar && <button className="px-2 py-1 border rounded text-red-700" disabled={busyId === r.id_movimiento || r.estado === 'Anulado'} onClick={() => pedirAnular(r)}>Anular</button>}
          {!puedeGestionar && <span className="text-slate-500">Solo lectura</span>}
        </div>
      ),
    },
  ];

  const meta = {
    Cuenta: f.id_cuenta ? nombreCuenta(f.id_cuenta) : 'Todas',
    'Saldo de cuenta': saldo === null ? '-' : fmtBob(saldo),
    Desde: f.desde || '-',
    Hasta: f.hasta || '-',
  };

  return <div className="p-4 max-w-7xl mx-auto">
    <div className="flex items-center justify-between mb-4"><h1 className="text-2xl font-semibold">Movimientos bancarios</h1><div className="flex gap-2"><Link className="px-3 py-2 rounded border" to="/dashboard/caja/resumen-financiero">Ver resumen financiero</Link><button className="px-3 py-2 rounded bg-slate-700 text-white" onClick={exportar}>Exportar CSV</button></div></div>
    {error && <div className="mb-3 p-3 rounded bg-red-50 text-red-700 border border-red-200">{error}</div>}
    {msg && <div className="mb-3 p-3 rounded bg-green-50 text-green-700 border border-green-200">{msg}</div>}

    <div className="grid md:grid-cols-3 gap-4 mb-4">
      <form onSubmit={pedirRegistro} className="bg-white border rounded p-4 space-y-3">
        <h2 className="font-medium">Registrar movimiento</h2>
        <select className="w-full border rounded px-2 py-2" value={form.id_cuenta} onChange={e=>setForm({...form,id_cuenta:e.target.value})} required>
          <option value="">Cuenta bancaria</option>
          {cuentas.filter(c=>c.estado==='Activa').map(c=><option key={c.id_cuenta} value={c.id_cuenta}>{c.banco} - {c.numero} ({c.moneda})</option>)}
        </select>
        <div className="grid grid-cols-2 gap-2">
          <select className="border rounded px-2 py-2" value={form.tipo} onChange={e=>setForm({...form,tipo:e.target.value})}>{TIPOS_REGISTRABLES.map(t=><option key={t} value={t}>{t}</option>)}</select>
          <input className="border rounded px-2 py-2" type="number" step="0.01" min="0.01" placeholder="Monto" value={form.monto} onChange={e=>setForm({...form,monto:e.target.value})} required />
        </div>
        <div className="grid grid-cols-2 gap-2">
          <input className="border rounded px-2 py-2" type="date" value={form.fecha} onChange={e=>setForm({...form,fecha:e.target.value})} />
          <input className="border rounded px-2 py-2" placeholder="Referencia" value={form.referencia} onChange={e=>setForm({...form,referencia:e.target.value})} maxLength={60} />
        </div>
        <button className="px-4 py-2 rounded bg-blue-600 text-white" disabled={busyId !== null}>Registrar</button>
      </form>

      <form onSubmit={pedirDeposito} className="bg-white border rounded p-4 space-y-3">
        <h2 className="font-medium">Depósito desde caja</h2>
        <select className="w-full border rounded px-2 py-2" value={dep.id_cuenta} onChange={e=>setDep({...dep,id_cuenta:e.target.value})} required>
          <option value="">Cuenta bancaria destino</option>
          {cuentas.filter(c=>c.estado==='Activa').map(c=><option key={c.id_cuenta} value={c.id_cuenta}>{c.banco} - {c.numero} ({c.moneda})</option>)}
        </select>
        <input className="w-full border rounded px-2 py-2 bg-slate-50" value={dep.id_sesion ? `Sesión abierta #${dep.id_sesion}` : 'No hay sesión abierta'} readOnly />
        <div className="grid grid-cols-2 gap-2">
          <input className="border rounded px-2 py-2" type="number" step="0.01" min="0.01" placeholder="Monto" value={dep.monto} onChange={e=>setDep({...dep,monto:e.target.value})} required />
          <input className="border rounded px-2 py-2" placeholder="Referencia" value={dep.referencia} onChange={e=>setDep({...dep,referencia:e.target.value})} maxLength={60} />
        </div>
        <button className="px-4 py-2 rounded bg-emerald-600 text-white" disabled={!sesionActual?.id_sesion || busyId !== null}>Depositar desde caja</button>
        {!sesionActual?.id_sesion && <div className="text-xs text-slate-500">Requiere una sesión de caja abierta.</div>}
      </form>

      <form onSubmit={pedirTransferencia} className="bg-white border rounded p-4 space-y-3">
        <h2 className="font-medium">Transferencia entre cuentas propias</h2>
        <select className="w-full border rounded px-2 py-2" value={transferencia.id_cuenta_origen} onChange={e=>setTransferencia({...transferencia,id_cuenta_origen:e.target.value,id_cuenta_destino:''})} required>
          <option value="">Cuenta de origen</option>
          {cuentas.filter(c=>c.estado==='Activa').map(c=><option key={c.id_cuenta} value={c.id_cuenta}>{c.banco} - {c.numero} ({c.moneda})</option>)}
        </select>
        <select className="w-full border rounded px-2 py-2" value={transferencia.id_cuenta_destino} onChange={e=>setTransferencia({...transferencia,id_cuenta_destino:e.target.value})} required disabled={!transferencia.id_cuenta_origen}>
          <option value="">Cuenta de destino</option>
          {cuentas.filter(c=>c.estado==='Activa' && String(c.id_cuenta)!==transferencia.id_cuenta_origen).map(c=><option key={c.id_cuenta} value={c.id_cuenta}>{c.banco} - {c.numero} ({c.moneda})</option>)}
        </select>
        <div className="grid grid-cols-2 gap-2">
          <input className="border rounded px-2 py-2" type="number" step="0.01" min="0.01" placeholder="Monto" value={transferencia.monto} onChange={e=>setTransferencia({...transferencia,monto:e.target.value})} required />
          <input className="border rounded px-2 py-2" type="date" value={transferencia.fecha} onChange={e=>setTransferencia({...transferencia,fecha:e.target.value})} />
        </div>
        <input className="w-full border rounded px-2 py-2" placeholder="Referencia" value={transferencia.referencia} onChange={e=>setTransferencia({...transferencia,referencia:e.target.value})} maxLength={60} />
        <button className="px-4 py-2 rounded bg-indigo-600 text-white" disabled={busyId !== null}>{busyId==='transferencia'?'Registrando...':'Registrar transferencia'}</button>
        <div className="text-xs text-slate-500">Registra salida y entrada con el mismo grupo; no genera asiento contable.</div>
      </form>
    </div>

    <div className="bg-white border rounded p-4 mb-4 grid md:grid-cols-6 gap-2 items-end">
      <select className="border rounded px-2 py-2" value={f.id_cuenta} onChange={e=>setF({...f,id_cuenta:e.target.value})}><option value="">Todas las cuentas</option>{cuentas.map(c=><option key={c.id_cuenta} value={c.id_cuenta}>{c.banco} - {c.numero}</option>)}</select>
      <input className="border rounded px-2 py-2" type="date" value={f.desde} onChange={e=>setF({...f,desde:e.target.value})} />
      <input className="border rounded px-2 py-2" type="date" value={f.hasta} onChange={e=>setF({...f,hasta:e.target.value})} />
      <select className="border rounded px-2 py-2" value={f.tipo} onChange={e=>setF({...f,tipo:e.target.value})}><option value="">Todos los tipos</option>{TIPOS.map(t=><option key={t}>{t}</option>)}</select>
      <select className="border rounded px-2 py-2" value={f.estado} onChange={e=>setF({...f,estado:e.target.value})}><option value="">Todos los estados</option><option>Activo</option><option>Anulado</option></select>
      <div className="flex gap-2"><select className="border rounded px-2 py-2 w-full" value={f.conciliado} onChange={e=>setF({...f,conciliado:e.target.value})}><option value="">Conciliación</option><option value="true">Conciliado</option><option value="false">No conciliado</option></select><button className="px-3 py-2 rounded bg-blue-600 text-white" onClick={() => cargar()} disabled={loading}>Filtrar</button><button className="px-3 py-2 rounded border" onClick={alternarPendientes} disabled={loading}>{f.conciliado === 'false' ? 'Ver todos' : 'Solo pendientes'}</button></div>
    </div>
    <div className="mb-3 flex flex-wrap gap-3 text-sm">
      <span className="px-3 py-2 rounded bg-emerald-50 text-emerald-800">Conciliado: <strong>{fmtBob(totales.conciliadoBs)}</strong> ({totales.conciliados} mov.)</span>
      <span className="px-3 py-2 rounded bg-amber-50 text-amber-800">Pendiente: <strong>{fmtBob(totales.pendienteBs)}</strong> ({totales.pendientes} mov.)</span>
    </div>
    {saldo!==null && <div className="mb-3 text-sm">Saldo de cuenta seleccionada: <span className="font-semibold">{fmtBob(saldo)}</span></div>}

    <div className="bg-white border rounded overflow-hidden">
      <TablaDatos
        columnas={columnas}
        filas={rows}
        idFila={r => r.id_movimiento}
        titulo="movimientos bancarios"
        archivo={`movimientos-bancarios-${today()}`}
        cargando={loading}
        vacio="Sin movimientos bancarios."
        meta={meta}
        filaClassName={r => r.estado === 'Anulado' ? 'caja-fila-anulada' : undefined}
        imprimir
      />
    </div>

    <ConfirmTesoreria
      open={!!confirm}
      title={confirm?.title}
      message={confirm?.message}
      confirmLabel={confirm?.confirmLabel || 'Confirmar'}
      confirmTone={confirm?.confirmTone || 'primary'}
      requireReason={!!confirm?.requireReason}
      reasonLabel={confirm?.reasonLabel || 'Motivo'}
      reason={confirm?.reason || ''}
      onReasonChange={v => setConfirm(c => c ? { ...c, reason: v } : c)}
      onCancel={() => !busyId && setConfirm(null)}
      onConfirm={ejecutarConfirmado}
      busy={busyId !== null}
    />
  </div>;
}
