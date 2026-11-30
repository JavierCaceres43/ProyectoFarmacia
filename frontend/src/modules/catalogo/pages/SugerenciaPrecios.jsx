import { useEffect, useState } from 'react';
import { preciosApi } from '../services/preciosApi.js';

export default function SugerenciaPrecios() {
  const [datos, setDatos] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [error, setError] = useState('');
  const [margen, setMargen] = useState('30');
  const [soloProblemas, setSoloProblemas] = useState(false);

  async function cargar() {
    setCargando(true);
    setError('');
    try {
      const res = await preciosApi.sugerir({
        margen: margen === '' ? undefined : Number(margen),
        soloProblemas,
      });
      setDatos(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar sugerencia de precios');
    } finally {
      setCargando(false);
      setRecargando(false);
    }
  }

  useEffect(() => {
    cargar();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  async function aplicarFiltros(event) {
    if (event) event.preventDefault();
    setRecargando(true);
    await cargar();
  }

  if (cargando) return <p>Cargando sugerencia de precios...</p>;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Catálogo</p>
          <h1>Sugerencia de precios</h1>
          <p className="module-subtitle">Analiza márgenes y precios sugeridos por producto.</p>
        </div>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <form onSubmit={aplicarFiltros} className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="margen">Margen mínimo (%)</label>
            <input
              id="margen"
              type="number"
              step="0.1"
              min="0"
              max="1000"
              value={margen}
              onChange={(e) => setMargen(e.target.value)}
            />
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={soloProblemas}
                onChange={(e) => setSoloProblemas(e.target.checked)}
              />{' '}
              Solo problemas
            </label>
          </div>
          <button type="submit" className="btn btn-primary" disabled={recargando}>
            {recargando ? 'Consultando...' : 'Consultar'}
          </button>
        </div>
      </form>

      <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Producto</th>
                <th>Marca</th>
                <th>Presentación</th>
                <th>Costo</th>
                <th>Precio venta</th>
                <th>Recargo sobre costo %</th>
                <th>Margen real %</th>
                <th>Precio sugerido</th>
                <th>Cubre costo</th>
                <th>Sin costo</th>
              </tr>
            </thead>
            <tbody>
              {datos.length === 0 && (
                <tr>
                  <td colSpan={10}>No hay productos habilitados.</td>
                </tr>
              )}
              {datos.map((p) => {
                const noCubre = p.cubre_costo === false || p.cubre_costo === 0;
                const sinCosto = p.sin_costo === true || p.sin_costo === 1;
                let estilo = {};
                if (sinCosto) estilo = { background: '#fff3cd' };
                else if (noCubre) estilo = { background: '#f8d7da' };
                return (
                  <tr key={p.id_producto} style={estilo}>
                    <td>{p.nombre}</td>
                    <td>{p.marca}</td>
                    <td>{p.presentacion}</td>
                    <td>{p.precio_costo}</td>
                    <td>{p.precio_venta}</td>
                    <td>{p.recargo_sobre_costo_porc != null ? p.recargo_sobre_costo_porc : '-'}</td>
                    <td>{p.margen_real_porc != null ? p.margen_real_porc : '-'}</td>
                    <td>{p.precio_sugerido}</td>
                    <td>{p.cubre_costo ? 'Sí' : 'No'}</td>
                    <td>{p.sin_costo ? 'Sí' : 'No'}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>

      <div style={{ marginTop: '0.5rem', fontSize: '0.85rem', color: '#666' }}>
        <span style={{ background: '#f8d7da', padding: '2px 6px', marginRight: 8 }}>Rojo: no cubre el margen mínimo</span>
        <span style={{ background: '#fff3cd', padding: '2px 6px' }}>Amarillo: sin costo</span>
      </div>
    </div>
  );
}
