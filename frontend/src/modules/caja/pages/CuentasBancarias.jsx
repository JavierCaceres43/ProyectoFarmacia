import { useEffect, useState } from 'react';
import { operacionesApi } from '../services/operacionesApi.js';

const VACIO = { banco: '', numero: '', moneda: 'BOB', id_cuenta_contable: '' };

export default function CuentasBancarias() {
  const [cuentas, setCuentas] = useState([]);
  const [contables, setContables] = useState([]);
  const [formulario, setFormulario] = useState(VACIO);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [mensaje, setMensaje] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [recarga, setRecarga] = useState(0);

  useEffect(() => {
    let activo = true;
    Promise.all([operacionesApi.listarCuentasBancarias(), operacionesApi.listarCuentasContables()])
      .then(([resBancarias, resContables]) => {
        if (!activo) return;
        setCuentas(resBancarias?.data || []);
        setContables(resContables?.data || []);
      })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar las cuentas.'); })
      .finally(() => { if (activo) setCargando(false); });
    return () => { activo = false; };
  }, [recarga]);

  async function guardar(event) {
    event.preventDefault();
    if (guardando) return;
    setGuardando(true);
    setError('');
    setMensaje('');
    try {
      await operacionesApi.registrarCuentaBancaria({
        banco: formulario.banco.trim(),
        numero: formulario.numero.trim(),
        moneda: formulario.moneda,
        id_cuenta_contable: Number(formulario.id_cuenta_contable),
      });
      setFormulario(VACIO);
      setMensaje('Cuenta bancaria registrada.');
      setRecarga((valor) => valor + 1);
    } catch (err) {
      setError(err.message || 'No se pudo registrar la cuenta bancaria.');
    } finally {
      setGuardando(false);
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Cuentas bancarias</h1>
          <p className="module-subtitle">Cuentas usadas por los medios de pago no efectivo.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <section className="card form-card">
        <h2>Nueva cuenta bancaria</h2>
        <form onSubmit={guardar} className="form-grid">
          <div className="form-group">
            <label htmlFor="cb-banco">Banco</label>
            <input id="cb-banco" type="text" maxLength={80} required value={formulario.banco} onChange={(e) => setFormulario({ ...formulario, banco: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="cb-numero">Número de cuenta</label>
            <input id="cb-numero" type="text" maxLength={30} required value={formulario.numero} onChange={(e) => setFormulario({ ...formulario, numero: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="cb-moneda">Moneda</label>
            <select id="cb-moneda" value={formulario.moneda} onChange={(e) => setFormulario({ ...formulario, moneda: e.target.value })}>
              <option value="BOB">BOB</option>
              <option value="USD">USD</option>
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="cb-contable">Cuenta contable</label>
            <select id="cb-contable" required value={formulario.id_cuenta_contable} onChange={(e) => setFormulario({ ...formulario, id_cuenta_contable: e.target.value })}>
              <option value="">Seleccione una cuenta</option>
              {contables.map((c) => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} · {c.nombre}</option>)}
            </select>
          </div>
          <div className="form-group">
            <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Registrar'}</button>
          </div>
        </form>
      </section>

      {cargando ? (
        <div className="loading-state" role="status">Cargando cuentas bancarias...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr><th>Banco</th><th>Número</th><th>Moneda</th><th>Cuenta contable</th><th>Estado</th></tr>
              </thead>
              <tbody>
                {cuentas.length === 0 ? (
                  <tr><td colSpan={5}>No hay cuentas bancarias registradas.</td></tr>
                ) : cuentas.map((c) => (
                  <tr key={c.id_cuenta}>
                    <td>{c.banco}</td>
                    <td>{c.numero}</td>
                    <td>{c.moneda}</td>
                    <td>{contables.find((x) => x.id_cuenta === c.id_cuenta_contable)?.codigo || c.id_cuenta_contable}</td>
                    <td>{c.estado}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
}
