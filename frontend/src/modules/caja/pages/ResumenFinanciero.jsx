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

  const totalBancos = data.cuentas.reduce((s, c) => s + Number(c.saldo_actual || 0), 0);
  const cajasAbiertas = data.cajas.filter(c => c.estado === 'Abierta').length;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Resumen financiero</h1>
          <p className="module-subtitle">Vista general del dinero en bancos y el estado de las cajas. Montos en bolivianos (Bs.).</p>
        </div>
        <div className="cell-actions">
          <button type="button" className="btn btn-outline" onClick={cargar} disabled={loading}>Actualizar</button>
        </div>
      </div>

      {error && <div className="alert alert-error" aria-live="polite">{error}</div>}

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 14 }}>
        <div className="card" style={{ padding: 18 }}>
          <div style={{ color: '#6b7280', fontSize: 12, fontWeight: 700, textTransform: 'uppercase', letterSpacing: '.04em' }}>Saldo total en bancos</div>
          <div style={{ marginTop: 6, fontSize: 28, fontWeight: 750, color: '#1f2937' }}>{fmt(totalBancos)} Bs</div>
        </div>
        <div className="card" style={{ padding: 18 }}>
          <div style={{ color: '#6b7280', fontSize: 12, fontWeight: 700, textTransform: 'uppercase', letterSpacing: '.04em' }}>Cuentas bancarias</div>
          <div style={{ marginTop: 6, fontSize: 28, fontWeight: 750, color: '#1f2937' }}>{data.cuentas.length}</div>
        </div>
        <div className="card" style={{ padding: 18 }}>
          <div style={{ color: '#6b7280', fontSize: 12, fontWeight: 700, textTransform: 'uppercase', letterSpacing: '.04em' }}>Cajas abiertas</div>
          <div style={{ marginTop: 6, fontSize: 28, fontWeight: 750, color: '#1f2937' }}>{cajasAbiertas}</div>
        </div>
      </div>

      <div className="card">
        <h2 style={{ marginTop: 0 }}>Cuentas bancarias</h2>
        <p style={{ marginTop: -4, color: '#6b7280', fontSize: 13 }}>Saldo actual calculado a partir del saldo inicial y los movimientos activos.</p>
        <TablaDatos
          columnas={COLUMNAS_CUENTAS}
          filas={data.cuentas}
          idFila={c => c.id_registro}
          titulo="cuentas bancarias"
          archivo="resumen-cuentas-bancarias"
          cargando={loading}
          vacio="No hay cuentas bancarias registradas."
          meta={{ Fuente: 'Resumen financiero', Montos: 'Bs' }}
          imprimir
        />
      </div>

      <div className="card">
        <h2 style={{ marginTop: 0 }}>Cajas</h2>
        <p style={{ marginTop: -4, color: '#6b7280', fontSize: 13 }}>Estado y saldo esperado de las cajas activas.</p>
        <TablaDatos
          columnas={COLUMNAS_CAJAS}
          filas={data.cajas}
          idFila={c => c.id_registro}
          titulo="cajas"
          archivo="resumen-cajas"
          cargando={loading}
          vacio="No hay cajas activas."
          meta={{ Fuente: 'Resumen financiero', Montos: 'Bs' }}
          imprimir
        />
      </div>
    </div>
  );
}
