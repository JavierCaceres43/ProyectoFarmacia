import { useEffect, useState } from 'react';
import { resumenFinancieroApi } from '../services/resumenFinancieroApi.js';
import TablaDatos from '../components/TablaDatos.jsx';

const fmt = (v) => new Intl.NumberFormat('es-BO', {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
}).format(Number(v ?? 0));
const fmtFecha = (v) => v ? String(v).replace('T', ' ').slice(0, 16) : '-';

const COLUMNAS_CUENTAS = [
  { clave: 'nombre', titulo: 'Banco' },
  { clave: 'detalle', titulo: 'Número', valor: c => c.detalle || '-' },
  { clave: 'moneda', titulo: 'Moneda', alinear: 'centro', valor: c => c.moneda || '-' },
  { clave: 'estado', titulo: 'Estado', alinear: 'centro', valor: c => c.estado || '-' },
  { clave: 'saldo_inicial', titulo: 'Saldo inicial', alinear: 'num', valor: c => Number(c.saldo_inicial || 0), render: c => fmt(c.saldo_inicial) },
  { clave: 'saldo_actual', titulo: 'Saldo actual', alinear: 'num', valor: c => Number(c.saldo_actual || 0), render: c => <strong>{fmt(c.saldo_actual)}</strong> },
  { clave: 'movimientos_activos', titulo: 'Mov. activos', alinear: 'num', valor: c => Number(c.movimientos_activos || 0) },
  { clave: 'movimientos_conciliados', titulo: 'Conciliados', alinear: 'num', valor: c => Number(c.movimientos_conciliados || 0) },
];

const COLUMNAS_CAJAS = [
  { clave: 'nombre', titulo: 'Caja' },
  { clave: 'estado', titulo: 'Estado', alinear: 'centro', valor: c => c.estado || 'Sin sesión' },
  { clave: 'id_sesion', titulo: 'Sesión', alinear: 'centro', valor: c => c.id_sesion ?? '-' },
  { clave: 'apertura', titulo: 'Apertura', valor: c => fmtFecha(c.apertura) },
  { clave: 'cierre', titulo: 'Cierre', valor: c => fmtFecha(c.cierre) },
  { clave: 'saldo_inicial', titulo: 'Saldo inicial', alinear: 'num', valor: c => Number(c.saldo_inicial || 0), render: c => fmt(c.saldo_inicial) },
  {
    clave: 'saldo_esperado', titulo: 'Saldo esperado', alinear: 'num',
    valor: c => c.saldo_esperado == null ? 0 : Number(c.saldo_esperado),
    render: c => c.saldo_esperado == null ? '-' : <strong>{fmt(c.saldo_esperado)}</strong>,
  },
];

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

      <section className="bg-white border rounded p-4 mb-4">
        <h2 className="font-medium mb-3">Cuentas bancarias</h2>
        <TablaDatos
          columnas={COLUMNAS_CUENTAS}
          filas={data.cuentas}
          idFila={c => c.id_registro}
          titulo="cuentas bancarias"
          archivo="resumen-cuentas-bancarias"
          cargando={loading}
          vacio="Sin cuentas bancarias."
          meta={{ Fuente: 'Resumen financiero', Montos: 'Bs' }}
          imprimir
        />
      </section>

      <section className="bg-white border rounded p-4">
        <h2 className="font-medium mb-3">Cajas con sesión abierta</h2>
        <TablaDatos
          columnas={COLUMNAS_CAJAS}
          filas={data.cajas}
          idFila={c => c.id_registro}
          titulo="cajas"
          archivo="resumen-cajas"
          cargando={loading}
          vacio="Sin cajas activas."
          meta={{ Fuente: 'Resumen financiero', Montos: 'Bs' }}
          imprimir
        />
      </section>
    </div>
  );
}
