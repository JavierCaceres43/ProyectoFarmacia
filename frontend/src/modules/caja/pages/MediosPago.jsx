import { useEffect, useState } from 'react';
import { operacionesApi } from '../services/operacionesApi.js';

const VACIO = {
  nombre: '',
  tipo: 'NoEfectivo',
  exige_referencia: false,
  id_cuenta_contable: '',
  id_cuenta_bancaria: '',
};

export default function MediosPago() {
  const [medios, setMedios] = useState([]);
  const [cuentas, setCuentas] = useState([]);
  const [bancarias, setBancarias] = useState([]);
  const [formulario, setFormulario] = useState(VACIO);
  const [mostrarInactivos, setMostrarInactivos] = useState(false);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [mensaje, setMensaje] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [accionId, setAccionId] = useState(null);
  const [recarga, setRecarga] = useState(0);

  useEffect(() => {
    let activo = true;
    Promise.all([
      operacionesApi.listarMediosPago(!mostrarInactivos),
      operacionesApi.listarCuentasContables(),
      operacionesApi.listarCuentasBancarias(),
    ])
      .then(([resMedios, resCuentas, resBancarias]) => {
        if (!activo) return;
        setMedios(resMedios?.data || []);
        setCuentas(resCuentas?.data || []);
        setBancarias(resBancarias?.data || []);
      })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los datos.'); })
      .finally(() => { if (activo) setCargando(false); });
    return () => { activo = false; };
  }, [mostrarInactivos, recarga]);

  async function guardar(event) {
    event.preventDefault();
    if (guardando) return;
    setGuardando(true);
    setError('');
    setMensaje('');
    try {
      await operacionesApi.registrarMedioPago({
        nombre: formulario.nombre.trim(),
        tipo: formulario.tipo,
        exige_referencia: formulario.exige_referencia,
        id_cuenta_contable: Number(formulario.id_cuenta_contable),
        id_cuenta_bancaria: formulario.id_cuenta_bancaria ? Number(formulario.id_cuenta_bancaria) : null,
      });
      setFormulario(VACIO);
      setMensaje('Medio de pago registrado.');
      setRecarga((valor) => valor + 1);
    } catch (err) {
      setError(err.message || 'No se pudo registrar el medio de pago.');
    } finally {
      setGuardando(false);
    }
  }

  async function alternar(medio) {
    setAccionId(medio.id_medio);
    setError('');
    setMensaje('');
    try {
      await operacionesApi.habilitarMedioPago(medio.id_medio, medio.estado !== 'Habilitado');
      setMensaje(`Medio de pago ${medio.estado === 'Habilitado' ? 'deshabilitado' : 'habilitado'}.`);
      setRecarga((valor) => valor + 1);
    } catch (err) {
      setError(err.message || 'No se pudo cambiar el estado.');
    } finally {
      setAccionId(null);
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Medios de pago</h1>
          <p className="module-subtitle">Configure cómo se cobra a los clientes.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <section className="card form-card">
        <h2>Nuevo medio de pago</h2>
        <form onSubmit={guardar} className="form-grid">
          <div className="form-group">
            <label htmlFor="mp-nombre">Nombre</label>
            <input id="mp-nombre" type="text" maxLength={50} required value={formulario.nombre} onChange={(e) => setFormulario({ ...formulario, nombre: e.target.value })} />
          </div>
          <div className="form-group">
            <label htmlFor="mp-tipo">Tipo</label>
            <select id="mp-tipo" value={formulario.tipo} onChange={(e) => setFormulario({ ...formulario, tipo: e.target.value })}>
              <option value="NoEfectivo">NoEfectivo</option>
              <option value="Efectivo">Efectivo</option>
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="mp-cuenta">Cuenta contable</label>
            <select id="mp-cuenta" required value={formulario.id_cuenta_contable} onChange={(e) => setFormulario({ ...formulario, id_cuenta_contable: e.target.value })}>
              <option value="">Seleccione una cuenta</option>
              {cuentas.map((c) => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} · {c.nombre}</option>)}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="mp-bancaria">Cuenta bancaria (opcional)</label>
            <select id="mp-bancaria" value={formulario.id_cuenta_bancaria} onChange={(e) => setFormulario({ ...formulario, id_cuenta_bancaria: e.target.value })}>
              <option value="">Ninguna</option>
              {bancarias.map((b) => <option key={b.id_cuenta} value={b.id_cuenta}>{b.banco} · {b.numero}</option>)}
            </select>
          </div>
          <div className="form-group">
            <label><input type="checkbox" checked={formulario.exige_referencia} onChange={(e) => setFormulario({ ...formulario, exige_referencia: e.target.checked })} /> Exige referencia</label>
          </div>
          <div className="form-group">
            <button type="submit" className="btn btn-primary" disabled={guardando}>{guardando ? 'Guardando...' : 'Registrar'}</button>
          </div>
        </form>
      </section>

      <div className="toolbar">
        <div className="form-group">
          <label><input type="checkbox" checked={mostrarInactivos} onChange={(e) => setMostrarInactivos(e.target.checked)} /> Mostrar deshabilitados</label>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando medios de pago...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr><th>Nombre</th><th>Tipo</th><th>Exige referencia</th><th>Cuenta bancaria</th><th>Estado</th><th>Acciones</th></tr>
              </thead>
              <tbody>
                {medios.length === 0 ? (
                  <tr><td colSpan={6}>No hay medios de pago.</td></tr>
                ) : medios.map((m) => (
                  <tr key={m.id_medio}>
                    <td>{m.nombre}</td>
                    <td>{m.tipo}</td>
                    <td>{m.exige_referencia ? 'Sí' : 'No'}</td>
                    <td>{bancarias.find((b) => b.id_cuenta === m.id_cuenta_bancaria)?.numero || '—'}</td>
                    <td>{m.estado}</td>
                    <td className="cell-actions">
                      <button type="button" className="btn btn-outline" onClick={() => alternar(m)} disabled={accionId !== null}>
                        {accionId === m.id_medio ? 'Procesando...' : m.estado === 'Habilitado' ? 'Deshabilitar' : 'Habilitar'}
                      </button>
                    </td>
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
