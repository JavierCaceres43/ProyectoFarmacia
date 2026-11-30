import { useEffect, useState } from 'react';
import { resumenFinancieroApi } from '../services/resumenFinancieroApi.js';

const fmt = (v) => new Intl.NumberFormat('es-BO', {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
}).format(Number(v ?? 0));
const fmtFecha = (v) => v ? String(v).replace('T', ' ').slice(0, 16) : '-';

export default function ResumenFinanciero() {
  const [data, setData] = useState({ cuentas: [], cajas: [] });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  async function cargar() {
    setLoading(true); setError('');
    try {
      const r = await resumenFinancieroApi.obtener();
      setData({ cuentas: r?.data?.cuentas || [], cajas: r?.data?.cajas || [] });
    } catch (e) { setError(e.message || 'No se pudo cargar el resumen financiero'); }
    finally { setLoading(false); }
  }

  useEffect(() => { cargar(); }, []); // eslint-disable-line

  return (
    <div className="p-4 max-w-7xl mx-auto">
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-semibold">Resumen financiero</h1>
        <button className="px-3 py-2 rounded border" onClick={cargar} disabled={loading}>Actualizar</button>
      </div>
      {error && <div className="mb-3 p-3 rounded bg-red-50 text-red-700 border border-red-200">{error}</div>}
      {loading && <div className="mb-3 text-sm text-slate-500">Cargando...</div>}

      <section className="bg-white border rounded p-4 mb-4 overflow-auto">
        <h2 className="font-medium mb-3">Cuentas bancarias</h2>
        <table className="min-w-full text-sm">
          <thead className="bg-slate-50"><tr>
            <th className="p-2 text-left">Banco</th><th className="p-2 text-left">Número</th>
            <th className="p-2 text-center">Moneda</th><th className="p-2 text-center">Estado</th>
            <th className="p-2 text-right">Saldo inicial</th><th className="p-2 text-right">Saldo actual</th>
            <th className="p-2 text-right">Mov. activos</th><th className="p-2 text-right">Conciliados</th>
          </tr></thead>
          <tbody>
            {data.cuentas.map(c => <tr key={c.id_registro} className="border-t">
              <td className="p-2">{c.nombre}</td><td className="p-2">{c.detalle || '-'}</td>
              <td className="p-2 text-center">{c.moneda || '-'}</td><td className="p-2 text-center">{c.estado || '-'}</td>
              <td className="p-2 text-right">{fmt(c.saldo_inicial)}</td><td className="p-2 text-right font-semibold">{fmt(c.saldo_actual)}</td>
              <td className="p-2 text-right">{c.movimientos_activos ?? 0}</td><td className="p-2 text-right">{c.movimientos_conciliados ?? 0}</td>
            </tr>)}
            {!loading && data.cuentas.length === 0 && <tr><td className="p-4 text-center text-slate-500" colSpan={8}>Sin cuentas bancarias.</td></tr>}
          </tbody>
        </table>
      </section>

      <section className="bg-white border rounded p-4 overflow-auto">
        <h2 className="font-medium mb-3">Cajas con sesión abierta</h2>
        <table className="min-w-full text-sm">
          <thead className="bg-slate-50"><tr>
            <th className="p-2 text-left">Caja</th><th className="p-2 text-center">Estado</th>
            <th className="p-2 text-center">Sesión</th><th className="p-2 text-left">Apertura</th>
            <th className="p-2 text-left">Cierre</th><th className="p-2 text-right">Saldo inicial</th>
            <th className="p-2 text-right">Saldo esperado</th>
          </tr></thead>
          <tbody>
            {data.cajas.map(c => <tr key={c.id_registro} className="border-t">
              <td className="p-2">{c.nombre}</td><td className="p-2 text-center">{c.estado || 'Sin sesión'}</td>
              <td className="p-2 text-center">{c.id_sesion ?? '-'}</td><td className="p-2">{fmtFecha(c.apertura)}</td>
              <td className="p-2">{fmtFecha(c.cierre)}</td><td className="p-2 text-right">{fmt(c.saldo_inicial)}</td>
              <td className="p-2 text-right font-semibold">{c.saldo_esperado == null ? '-' : fmt(c.saldo_esperado)}</td>
            </tr>)}
            {!loading && data.cajas.length === 0 && <tr><td className="p-4 text-center text-slate-500" colSpan={7}>Sin cajas activas.</td></tr>}
          </tbody>
        </table>
      </section>
    </div>
  );
}
