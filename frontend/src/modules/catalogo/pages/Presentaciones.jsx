import { useEffect, useRef, useState } from 'react';
import { presentacionesApi } from '../services/presentacionesApi.js';
import { productosApi } from '../services/productosApi.js';

export default function Presentaciones() {
  const [productos, setProductos] = useState([]);
  const [idProducto, setIdProducto] = useState('');
  const [presentaciones, setPresentaciones] = useState([]);
  const [soloHabilitadas, setSoloHabilitadas] = useState(true);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [error, setError] = useState('');
  const [modalAbierto, setModalAbierto] = useState(false);
  const [editando, setEditando] = useState(null);
  const [nombre, setNombre] = useState('');
  const [factor, setFactor] = useState('');
  const [errorModal, setErrorModal] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [accionId, setAccionId] = useState(null);
  const inputNombreRef = useRef(null);

  async function cargarProductos() {
    try {
      const res = await productosApi.listar({ soloHabilitados: false });
      setProductos(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar productos');
    }
  }

  async function cargar() {
    if (!idProducto) { setPresentaciones([]); setCargando(false); return; }
    setRecargando(true);
    setError('');
    try {
      const res = await presentacionesApi.listar(idProducto, soloHabilitadas);
      setPresentaciones(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar presentaciones');
    } finally {
      setRecargando(false);
      setCargando(false);
    }
  }

  useEffect(() => { cargarProductos(); }, []);
  useEffect(() => { cargar(); /* eslint-disable-next-line react-hooks/exhaustive-deps */ }, [idProducto, soloHabilitadas]);

  useEffect(() => {
    if (!modalAbierto) return;
    const timer = setTimeout(() => inputNombreRef.current?.focus(), 0);
    function onKeyDown(event) {
      if (event.key === 'Escape' && !guardando) cerrarModal();
    }
    window.addEventListener('keydown', onKeyDown);
    return () => { clearTimeout(timer); window.removeEventListener('keydown', onKeyDown); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modalAbierto, guardando]);

  function abrirNueva() {
    setEditando(null);
    setNombre('');
    setFactor('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function abrirEditar(p) {
    setEditando(p);
    setNombre(p.nombre);
    setFactor(String(p.factor));
    setErrorModal('');
    setModalAbierto(true);
  }

  function cerrarModal() {
    if (guardando) return;
    setModalAbierto(false);
    setEditando(null);
    setNombre('');
    setFactor('');
    setErrorModal('');
  }

  async function guardar(event) {
    if (event) event.preventDefault();
    if (guardando) return;
    if (!idProducto) { setErrorModal('Selecciona un producto.'); return; }
    if (!nombre.trim()) { setErrorModal('El nombre es obligatorio.'); return; }
    if (!/^\d+$/.test(factor) || Number(factor) < 1) { setErrorModal('El factor debe ser un entero mayor o igual a 1.'); return; }
    setGuardando(true);
    setErrorModal('');
    try {
      if (editando) {
        await presentacionesApi.modificar(editando.id_presentacion, { nombre: nombre.trim(), factor: Number(factor) });
      } else {
        await presentacionesApi.crear(idProducto, { nombre: nombre.trim(), factor: Number(factor) });
      }
      setModalAbierto(false);
      await cargar();
    } catch (err) {
      setErrorModal(err.message || 'Error al guardar la presentación');
    } finally {
      setGuardando(false);
    }
  }

  async function cambiarEstado(p) {
    setAccionId(p.id_presentacion);
    setError('');
    try {
      if (p.estado === 'Habilitada') await presentacionesApi.deshabilitar(p.id_presentacion);
      else await presentacionesApi.habilitar(p.id_presentacion);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al cambiar el estado');
    } finally {
      setAccionId(null);
    }
  }

  const ocupado = guardando || accionId !== null;

  if (cargando && !idProducto) return <p>Cargando...</p>;

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Catálogo</p>
          <h1>Presentaciones</h1>
          <p className="module-subtitle">Caja, blíster, tableta y demás presentaciones de cada producto.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado || !idProducto}>
          Nueva presentación
        </button>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="producto">Producto</label>
            <select id="producto" value={idProducto} onChange={(e) => setIdProducto(e.target.value)} disabled={ocupado}>
              <option value="">Seleccionar producto...</option>
              {productos.map((p) => (
                <option key={p.id_producto} value={p.id_producto}>{p.nombre} ({p.marca})</option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label>
              <input type="checkbox" checked={soloHabilitadas} onChange={(e) => setSoloHabilitadas(e.target.checked)} disabled={ocupado} />{' '}
              Mostrar solo habilitadas
            </label>
          </div>
        </div>
      </div>

      {idProducto && (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Nombre</th>
                  <th>Factor</th>
                  <th>Precio</th>
                  <th>Estado</th>
                  <th>Referencia</th>
                  <th>Acciones</th>
                </tr>
              </thead>
              <tbody>
                {presentaciones.length === 0 && (
                  <tr><td colSpan={6}>No hay presentaciones para este producto.</td></tr>
                )}
                {presentaciones.map((p) => (
                  <tr key={p.id_presentacion}>
                    <td>{p.nombre}</td>
                    <td>{p.factor}</td>
                    <td>{p.precio_venta}</td>
                    <td>{p.estado}</td>
                    <td>{p.es_referencia ? 'Sí' : ''}</td>
                    <td className="cell-actions">
                      <button type="button" className="btn btn-outline" onClick={() => abrirEditar(p)} disabled={ocupado}>
                        Editar
                      </button>
                      {p.factor !== 1 && (
                        <button type="button" className="btn btn-outline" onClick={() => cambiarEstado(p)} disabled={ocupado}>
                          {accionId === p.id_presentacion ? 'Procesando...' : (p.estado === 'Habilitada' ? 'Deshabilitar' : 'Habilitar')}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modalAbierto && (
        <div role="dialog" aria-modal="true"
             style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>{editando ? 'Editar presentación' : 'Nueva presentación'}</h2>
            <form onSubmit={guardar}>
              <div className="form-group">
                <label htmlFor="nombre-presentacion">Nombre *</label>
                <input id="nombre-presentacion" ref={inputNombreRef} type="text" maxLength={60}
                       value={nombre} onChange={(e) => setNombre(e.target.value)} disabled={guardando} />
              </div>
              <div className="form-group">
                <label htmlFor="factor-presentacion">Factor * (unidades de la base)</label>
                <input id="factor-presentacion" type="number" step="1" min="1"
                       value={factor} onChange={(e) => setFactor(e.target.value)} disabled={guardando} />
              </div>
              {errorModal && <p style={{ color: 'red' }}>{errorModal}</p>}
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={cerrarModal} disabled={guardando}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>
                  {guardando ? 'Guardando...' : 'Guardar'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
