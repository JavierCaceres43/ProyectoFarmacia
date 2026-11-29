import { useEffect, useMemo, useState } from 'react';
import { reportesCajaApi } from '../services/reportesCajaApi.js';
import { cajasApi } from '../services/cajasApi.js';

const fmtBob = (v) => new Intl.NumberFormat('es-BO', { style: 'currency', currency: 'BOB' }).format(Number(v || 0));
const today = () => new Date().toISOString().slice(0, 10);
function csvEscape(v){ const s=String(v??''); return /[",\n;]/.test(s)?`"${s.replace(/"/g,'""')}"`:s; }
function downloadCsv(name, rows){
  const bom='\uFEFF';
  const csv = rows.map(r=>r.map(csvEscape).join(';')).join('\n');
  const blob=new Blob([bom+csv],{type:'text/csv;charset=utf-8;'});
  const a=document.createElement('a'); a.href=URL.createObjectURL(blob); a.download=name; a.click(); URL.revokeObjectURL(a.href);
}

export default function ReportesCaja(){
  const [tab,setTab]=useState('diario');
  const [desde,setDesde]=useState(today());
  const [hasta,setHasta]=useState(today());
  const [idCaja,setIdCaja]=useState('');
  const [cajas,setCajas]=useState([]);
  const [data,setData]=useState(null);
  const [loading,setLoading]=useState(false);
  const [error,setError]=useState('');

  useEffect(()=>{ cajasApi.listar({todas:true}).then(r=>setCajas(r?.data||[])).catch(()=>{}); },[]);

  async function consultar(){
    setLoading(true); setError('');
    try{
      if(tab==='diario') setData(await reportesCajaApi.diario({desde,hasta,id_caja:idCaja||undefined}));
      else if(tab==='diferencias') setData(await reportesCajaApi.diferencias({desde,hasta}));
      else setData(await reportesCajaApi.resumenMedios({desde,hasta}));
    }catch(e){ setError(e.message||'Error al consultar reporte'); setData(null); }
    finally{ setLoading(false); }
  }
  useEffect(()=>{ consultar(); /* eslint-disable-next-line */ },[tab]);

  const resumen = data?.data?.resumen || data?.data || [];
  const medios = data?.data?.medios || [];

  function exportar(){
    if(tab==='diario'){
      const rows=[['Día','Caja','Sesiones','Ingresos','Egresos','Diferencias','Saldo cerrado']];
      (Array.isArray(resumen)?resumen:[]).forEach(r=>rows.push([r.dia?.slice(0,10),r.caja,r.sesiones,r.ingresos,r.egresos,r.diferencias,r.saldo_cerrado]));
      rows.push([]); rows.push(['Día','Caja','Medio','Tipo','Total','Total anulado']);
      medios.forEach(m=>rows.push([m.dia?.slice(0,10),m.caja,m.medio,m.tipo_medio,m.total,m.total_anulado]));
      downloadCsv(`reporte-caja-diario-${desde}-${hasta}.csv`,rows);
    } else if(tab==='diferencias'){
      const rows=[['Sesión','Caja','Cajero','Apertura','Cierre','Saldo inicial','Esperado','Contado','Diferencia','Explicación']];
      (Array.isArray(resumen)?resumen:[]).forEach(r=>rows.push([r.id_sesion,r.caja,r.cajero,r.apertura,r.cierre,r.saldo_inicial,r.saldo_esperado,r.saldo_final,r.diferencia,r.explicacion]));
      downloadCsv(`reporte-diferencias-caja-${desde}-${hasta}.csv`,rows);
    } else {
      const rows=[['Medio','Tipo','Cobros','Total','Total anulado']];
      (Array.isArray(data?.data)?data.data:[]).forEach(r=>rows.push([r.medio,r.tipo_medio,r.cantidad_cobros,r.total,r.total_anulado]));
      downloadCsv(`resumen-medios-pago-${desde}-${hasta}.csv`,rows);
    }
  }

  return <div className="p-4 max-w-7xl mx-auto">
    <div className="flex items-center justify-between mb-4">
      <h1 className="text-2xl font-semibold">Reportes de caja</h1>
      <button className="px-3 py-2 rounded bg-slate-700 text-white" onClick={exportar} disabled={loading}>Exportar CSV</button>
    </div>
    <div className="flex gap-2 mb-4">
      {[['diario','Caja diario'],['diferencias','Diferencias'],['medios','Resumen medios de pago']].map(([k,l])=>(
        <button key={k} onClick={()=>setTab(k)} className={`px-3 py-2 rounded border ${tab===k?'bg-blue-600 text-white':'bg-white'}`}>{l}</button>
      ))}
    </div>
    <div className="bg-white rounded border p-4 mb-4 grid grid-cols-1 md:grid-cols-5 gap-3 items-end">
      <label className="text-sm">Desde<input type="date" className="mt-1 w-full border rounded px-2 py-2" value={desde} onChange={e=>setDesde(e.target.value)} /></label>
      <label className="text-sm">Hasta<input type="date" className="mt-1 w-full border rounded px-2 py-2" value={hasta} onChange={e=>setHasta(e.target.value)} /></label>
      {tab==='diario' && <label className="text-sm">Caja<select className="mt-1 w-full border rounded px-2 py-2" value={idCaja} onChange={e=>setIdCaja(e.target.value)}><option value="">Todas</option>{cajas.map(c=><option key={c.id_caja} value={c.id_caja}>{c.nombre}</option>)}</select></label>}
      <div className="md:col-span-2"><button className="px-4 py-2 rounded bg-blue-600 text-white" onClick={consultar} disabled={loading}>{loading?'Consultando...':'Consultar'}</button></div>
    </div>
    {error && <div className="mb-4 p-3 rounded bg-red-50 text-red-700 border border-red-200">{error}</div>}

    {tab==='diario' && <>
      <div className="bg-white rounded border overflow-auto mb-4">
        <table className="min-w-full text-sm"><thead className="bg-slate-50"><tr>
          <th className="p-2 text-left">Día</th><th className="p-2 text-left">Caja</th><th className="p-2 text-right">Sesiones</th><th className="p-2 text-right">Ingresos</th><th className="p-2 text-right">Egresos</th><th className="p-2 text-right">Diferencias</th><th className="p-2 text-right">Saldo cerrado</th>
        </tr></thead><tbody>
          {(Array.isArray(resumen)?resumen:[]).map((r,i)=><tr key={i} className="border-t">
            <td className="p-2">{String(r.dia||'').slice(0,10)}</td><td className="p-2">{r.caja}</td><td className="p-2 text-right">{r.sesiones}</td>
            <td className="p-2 text-right">{fmtBob(r.ingresos)}</td><td className="p-2 text-right">{fmtBob(r.egresos)}</td>
            <td className="p-2 text-right">{fmtBob(r.diferencias)}</td><td className="p-2 text-right">{fmtBob(r.saldo_cerrado)}</td>
          </tr>)}
          {!loading && (!resumen || resumen.length===0) && <tr><td className="p-4 text-center text-slate-500" colSpan={7}>Sin datos para el rango.</td></tr>}
        </tbody></table>
      </div>
      <div className="bg-white rounded border overflow-auto">
        <div className="p-3 font-medium border-b">Desglose por medio de pago</div>
        <table className="min-w-full text-sm"><thead className="bg-slate-50"><tr>
          <th className="p-2 text-left">Día</th><th className="p-2 text-left">Caja</th><th className="p-2 text-left">Medio</th><th className="p-2 text-right">Total</th><th className="p-2 text-right">Total anulado</th>
        </tr></thead><tbody>
          {medios.map((m,i)=><tr key={i} className="border-t"><td className="p-2">{String(m.dia||'').slice(0,10)}</td><td className="p-2">{m.caja}</td><td className="p-2">{m.medio}</td><td className="p-2 text-right">{fmtBob(m.total)}</td><td className="p-2 text-right">{fmtBob(m.total_anulado)}</td></tr>)}
          {!loading && medios.length===0 && <tr><td className="p-4 text-center text-slate-500" colSpan={5}>Sin desglose.</td></tr>}
        </tbody></table>
      </div>
    </>}

    {tab==='diferencias' && <div className="bg-white rounded border overflow-auto">
      <table className="min-w-full text-sm"><thead className="bg-slate-50"><tr>
        <th className="p-2 text-left">Sesión</th><th className="p-2 text-left">Caja</th><th className="p-2 text-left">Cajero</th><th className="p-2 text-right">Esperado</th><th className="p-2 text-right">Contado</th><th className="p-2 text-right">Diferencia</th><th className="p-2 text-left">Explicación</th>
      </tr></thead><tbody>
        {(Array.isArray(resumen)?resumen:[]).map((r,i)=><tr key={i} className="border-t">
          <td className="p-2">#{r.id_sesion}</td><td className="p-2">{r.caja}</td><td className="p-2">{r.cajero}</td>
          <td className="p-2 text-right">{fmtBob(r.saldo_esperado)}</td><td className="p-2 text-right">{fmtBob(r.saldo_final)}</td>
          <td className={`p-2 text-right ${Number(r.diferencia)<0?'text-red-700':'text-amber-700'}`}>{fmtBob(r.diferencia)}</td><td className="p-2">{r.explicacion||'-'}</td>
        </tr>)}
        {!loading && (!resumen || resumen.length===0) && <tr><td className="p-4 text-center text-slate-500" colSpan={7}>Sin diferencias en el rango.</td></tr>}
      </tbody></table>
    </div>}

    {tab==='medios' && <div className="bg-white rounded border overflow-auto">
      <table className="min-w-full text-sm"><thead className="bg-slate-50"><tr>
        <th className="p-2 text-left">Medio</th><th className="p-2 text-left">Tipo</th><th className="p-2 text-right">Cobros</th><th className="p-2 text-right">Total</th><th className="p-2 text-right">Total anulado</th>
      </tr></thead><tbody>
        {(Array.isArray(data?.data)?data.data:[]).map((r,i)=><tr key={i} className="border-t">
          <td className="p-2">{r.medio}</td><td className="p-2">{r.tipo_medio}</td><td className="p-2 text-right">{r.cantidad_cobros}</td>
          <td className="p-2 text-right">{fmtBob(r.total)}</td><td className="p-2 text-right">{fmtBob(r.total_anulado)}</td>
        </tr>)}
        {!loading && (!(data?.data)||data.data.length===0) && <tr><td className="p-4 text-center text-slate-500" colSpan={5}>Sin datos para el rango.</td></tr>}
      </tbody></table>
    </div>}
  </div>;
}
