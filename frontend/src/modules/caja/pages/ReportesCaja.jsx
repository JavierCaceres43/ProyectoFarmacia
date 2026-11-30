import { useEffect, useState } from 'react';
import { reportesCajaApi } from '../services/reportesCajaApi.js';
import { cajasApi } from '../services/cajasApi.js';
import TablaDatos from '../components/TablaDatos.jsx';

const fmtBob = (v) => new Intl.NumberFormat('es-BO', { style: 'currency', currency: 'BOB' }).format(Number(v || 0));
const today = () => new Date().toISOString().slice(0, 10);
function csvEscape(v){ const s=String(v??''); return /[",\n;]/.test(s)?`"${s.replace(/"/g,'""')}"`:s; }
function downloadCsv(name, rows){
  const bom='\uFEFF';
  const csv = rows.map(r=>r.map(csvEscape).join(';')).join('\n');
  const blob=new Blob([bom+csv],{type:'text/csv;charset=utf-8;'});
  const a=document.createElement('a'); a.href=URL.createObjectURL(blob); a.download=name; a.click(); URL.revokeObjectURL(a.href);
}

const COLUMNAS_DIARIO = [
  { clave: 'dia', titulo: 'Día', valor: r => String(r.dia || '').slice(0, 10) },
  { clave: 'caja', titulo: 'Caja' },
  { clave: 'sesiones', titulo: 'Sesiones', alinear: 'num', valor: r => Number(r.sesiones || 0) },
  { clave: 'ingresos', titulo: 'Ingresos', alinear: 'num', valor: r => Number(r.ingresos || 0), render: r => fmtBob(r.ingresos) },
  { clave: 'egresos', titulo: 'Egresos', alinear: 'num', valor: r => Number(r.egresos || 0), render: r => fmtBob(r.egresos) },
  { clave: 'diferencias', titulo: 'Diferencias', alinear: 'num', valor: r => Number(r.diferencias || 0), render: r => fmtBob(r.diferencias) },
  { clave: 'saldo_cerrado', titulo: 'Saldo cerrado', alinear: 'num', valor: r => Number(r.saldo_cerrado || 0), render: r => fmtBob(r.saldo_cerrado) },
];

const COLUMNAS_MEDIOS_DIARIO = [
  { clave: 'dia', titulo: 'Día', valor: r => String(r.dia || '').slice(0, 10) },
  { clave: 'caja', titulo: 'Caja' },
  { clave: 'medio', titulo: 'Medio' },
  { clave: 'total', titulo: 'Total', alinear: 'num', valor: r => Number(r.total || 0), render: r => fmtBob(r.total) },
  { clave: 'total_anulado', titulo: 'Total anulado', alinear: 'num', valor: r => Number(r.total_anulado || 0), render: r => fmtBob(r.total_anulado) },
];

const COLUMNAS_DIFERENCIAS = [
  { clave: 'id_sesion', titulo: 'Sesión', valor: r => `#${r.id_sesion ?? ''}` },
  { clave: 'caja', titulo: 'Caja' },
  { clave: 'cajero', titulo: 'Cajero' },
  { clave: 'saldo_esperado', titulo: 'Esperado', alinear: 'num', valor: r => Number(r.saldo_esperado || 0), render: r => fmtBob(r.saldo_esperado) },
  { clave: 'saldo_final', titulo: 'Contado', alinear: 'num', valor: r => Number(r.saldo_final || 0), render: r => fmtBob(r.saldo_final) },
  {
    clave: 'diferencia', titulo: 'Diferencia', alinear: 'num',
    valor: r => Number(r.diferencia || 0),
    render: r => <span style={{ color: Number(r.diferencia) < 0 ? '#b91c1c' : '#92400e' }}>{fmtBob(r.diferencia)}</span>,
  },
  { clave: 'explicacion', titulo: 'Explicación', valor: r => r.explicacion || '-' },
];

const COLUMNAS_MEDIOS = [
  { clave: 'medio', titulo: 'Medio' },
  { clave: 'tipo_medio', titulo: 'Tipo' },
  { clave: 'cantidad_cobros', titulo: 'Cobros', alinear: 'num', valor: r => Number(r.cantidad_cobros || 0) },
  { clave: 'total', titulo: 'Total', alinear: 'num', valor: r => Number(r.total || 0), render: r => fmtBob(r.total) },
  { clave: 'total_anulado', titulo: 'Total anulado', alinear: 'num', valor: r => Number(r.total_anulado || 0), render: r => fmtBob(r.total_anulado) },
];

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
  const meta = { Desde: desde, Hasta: hasta, Caja: cajas.find(c => String(c.id_caja) === String(idCaja))?.nombre || 'Todas' };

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
      <div className="bg-white rounded border overflow-hidden mb-4">
        <div className="p-3 font-medium border-b">Resumen diario</div>
        <TablaDatos
          columnas={COLUMNAS_DIARIO}
          filas={Array.isArray(resumen) ? resumen : []}
          idFila={(r, i) => `${r.dia || ''}-${r.caja || ''}-${i}`}
          titulo="días"
          archivo={`reporte-caja-diario-${desde}-${hasta}`}
          cargando={loading}
          vacio="Sin datos para el rango."
          meta={meta}
          imprimir
        />
      </div>
      <div className="bg-white rounded border overflow-hidden">
        <div className="p-3 font-medium border-b">Desglose por medio de pago</div>
        <TablaDatos
          columnas={COLUMNAS_MEDIOS_DIARIO}
          filas={medios}
          idFila={(r, i) => `${r.dia || ''}-${r.caja || ''}-${r.medio || ''}-${i}`}
          titulo="medios"
          archivo={`desglose-medios-caja-${desde}-${hasta}`}
          cargando={loading}
          vacio="Sin desglose."
          meta={meta}
          imprimir
        />
      </div>
    </>}

    {tab==='diferencias' && <div className="bg-white rounded border overflow-hidden">
      <div className="p-3 font-medium border-b">Diferencias de cierre</div>
      <TablaDatos
        columnas={COLUMNAS_DIFERENCIAS}
        filas={Array.isArray(resumen) ? resumen : []}
        idFila={r => r.id_sesion}
        titulo="diferencias"
        archivo={`reporte-diferencias-caja-${desde}-${hasta}`}
        cargando={loading}
        vacio="Sin diferencias en el rango."
        meta={meta}
        imprimir
      />
    </div>}

    {tab==='medios' && <div className="bg-white rounded border overflow-hidden">
      <div className="p-3 font-medium border-b">Resumen de medios de pago</div>
      <TablaDatos
        columnas={COLUMNAS_MEDIOS}
        filas={Array.isArray(data?.data) ? data.data : []}
        idFila={r => `${r.medio || ''}-${r.tipo_medio || ''}`}
        titulo="medios"
        archivo={`resumen-medios-pago-${desde}-${hasta}`}
        cargando={loading}
        vacio="Sin datos para el rango."
        meta={meta}
        imprimir
      />
    </div>}
  </div>;
}
