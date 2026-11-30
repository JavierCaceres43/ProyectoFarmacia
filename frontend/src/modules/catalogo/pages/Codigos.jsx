import { useEffect, useRef, useState } from 'react';
import { codigosApi } from '../services/codigosApi.js';
import { productosApi } from '../services/productosApi.js';

export default function Codigos() {
  const [productos, setProductos] = useState([]);
  const [idProducto, setIdProducto] = useState('');
  const [codigos, setCodigos] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [error, setError] = useState('');
  const [modalAbierto, setModalAbierto] = useState(false);
  const [modalQR, setModalQR] = useState(false);
  const [codigoQR, setCodigoQR] = useState('');
  const [editando, setEditando] = useState(null);
  const [tipo, setTipo] = useState('Barras');
  const [codigo, setCodigo] = useState('');
  const [presentacion, setPresentacion] = useState('');
  const [nuevoCodigo, setNuevoCodigo] = useState('');
  const [errorModal, setErrorModal] = useState('');
  const [guardando, setGuardando] = useState(false);
  const inputTipoRef = useRef(null);

  async function cargarProductos() {
    try {
      const res = await productosApi.listar({ soloHabilitados: true });
      setProductos(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar productos');
    }
  }

  async function cargarCodigos() {
    if (!idProducto) { setCodigos([]); return; }
    setRecargando(true);
    setError('');
    try {
      const res = await codigosApi.listar(idProducto);
      setCodigos(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar códigos');
    } finally {
      setRecargando(false);
      setCargando(false);
    }
  }

  useEffect(() => {
    cargarProductos();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    setCargando(true);
    cargarCodigos();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [idProducto]);

  useEffect(() => {
    if (!modalAbierto) return;
    const timer = setTimeout(() => inputTipoRef.current?.focus(), 0);
    function onKeyDown(event) {
      if (event.key === 'Escape' && !guardando) cerrarModal();
    }
    window.addEventListener('keydown', onKeyDown);
    return () => { clearTimeout(timer); window.removeEventListener('keydown', onKeyDown); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modalAbierto, guardando]);

  function abrirNuevo() {
    setEditando(null);
    setTipo('Barras');
    setCodigo('');
    setPresentacion('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function abrirReemplazar(codigo) {
    setEditando(codigo);
    setNuevoCodigo('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function cerrarModal() {
    if (guardando) return;
    setModalAbierto(false);
    setEditando(null);
    setTipo('Barras');
    setCodigo('');
    setPresentacion('');
    setNuevoCodigo('');
    setErrorModal('');
  }

  async function guardar(event) {
    if (event) event.preventDefault();
    if (guardando) return;
    if (!idProducto) { setErrorModal('Selecciona un producto.'); return; }
    setGuardando(true);
    setErrorModal('');
    try {
      if (editando) {
        if (!nuevoCodigo.trim()) { setErrorModal('El nuevo código es obligatorio.'); setGuardando(false); return; }
        await codigosApi.reemplazar(editando.id_codigo, nuevoCodigo.trim());
      } else {
        if (!tipo.trim()) { setErrorModal('El tipo es obligatorio.'); setGuardando(false); return; }
        if (!codigo.trim()) { setErrorModal('El código es obligatorio.'); setGuardando(false); return; }
        await codigosApi.asociar(idProducto, {
          tipo: tipo.trim(),
          codigo: codigo.trim(),
          presentacion: presentacion.trim() || null,
        });
      }
      setModalAbierto(false);
      setEditando(null);
      setTipo('Barras');
      setCodigo('');
      setPresentacion('');
      setNuevoCodigo('');
      await cargarCodigos();
    } catch (err) {
      setErrorModal(err.message || 'Error al guardar el código');
    } finally {
      setGuardando(false);
    }
  }

  async function generarQR() {
    if (!idProducto) { setError('Selecciona un producto.'); return; }
    try {
      const res = await codigosApi.generarQR(idProducto);
      setCodigoQR(res?.data?.codigo || '');
      setModalQR(true);
    } catch (err) {
      setError(err.message || 'Error al generar QR');
    }
  }

  const ocupado = guardando;

  if (cargando && !idProducto) {
    return (
      <div className="module-page">
        <p>Cargando...</p>
      </div>
    );
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Catálogo</p>
          <h1>Códigos de barras/QR</h1>
          <p className="module-subtitle">Gestiona los códigos de productos.</p>
        </div>
        <div style={{ display: 'flex', gap: '0.5rem' }}>
          <button type="button" className="btn btn-outline" onClick={generarQR} disabled={ocupado || !idProducto}>
            Generar QR interno
          </button>
          <button type="button" className="btn btn-primary" onClick={abrirNuevo} disabled={ocupado || !idProducto}>
            Asociar código
          </button>
        </div>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="producto">Producto</label>
            <select
              id="producto"
              value={idProducto}
              onChange={(e) => setIdProducto(e.target.value)}
              disabled={ocupado}
            >
              <option value="">Seleccionar producto...</option>
              {productos.map((p) => (
                <option key={p.id_producto} value={p.id_producto}>{p.nombre} ({p.marca})</option>
              ))}
            </select>
          </div>
        </div>
      </div>

      {idProducto && (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Tipo</th>
                  <th>Código</th>
                  <th>Presentación</th>
                  <th>Estado</th>
                  <th>Acciones</th>
                </tr>
              </thead>
              <tbody>
                {codigos.length === 0 && (
                  <tr>
                    <td colSpan={5}>No hay códigos asociados a este producto.</td>
                  </tr>
                )}
                {codigos.map((c) => (
                  <tr key={c.id_codigo}>
                    <td>{c.tipo}</td>
                    <td>{c.codigo}</td>
                    <td>{c.presentacion || '-'}</td>
                    <td>{c.activo ? 'Activo' : 'Inactivo'}</td>
                    <td className="cell-actions">
                      {c.activo && (
                        <button type="button" className="btn btn-outline" onClick={() => abrirReemplazar(c)} disabled={ocupado}>
                          Reemplazar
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
        <div
          role="dialog"
          aria-modal="true"
          style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}
        >
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>{editando ? 'Reemplazar código' : 'Asociar código'}</h2>
            <form onSubmit={guardar}>
              {editando ? (
                <>
                  <p>Código actual: <strong>{editando.codigo}</strong></p>
                  <div className="form-group">
                    <label htmlFor="nuevo-codigo">Nuevo código *</label>
                    <input
                      id="nuevo-codigo"
                      ref={inputTipoRef}
                      type="text"
                      maxLength={60}
                      value={nuevoCodigo}
                      onChange={(e) => setNuevoCodigo(e.target.value)}
                      disabled={guardando}
                    />
                  </div>
                </>
              ) : (
                <>
                  <div className="form-group">
                    <label htmlFor="tipo">Tipo *</label>
                    <input
                      id="tipo"
                      ref={inputTipoRef}
                      type="text"
                      maxLength={20}
                      value={tipo}
                      onChange={(e) => setTipo(e.target.value)}
                      disabled={guardando}
                      placeholder="Barras, QR, etc."
                    />
                  </div>
                  <div className="form-group">
                    <label htmlFor="codigo">Código *</label>
                    <input
                      id="codigo"
                      type="text"
                      maxLength={60}
                      value={codigo}
                      onChange={(e) => setCodigo(e.target.value)}
                      disabled={guardando}
                    />
                  </div>
                  <div className="form-group">
                    <label htmlFor="presentacion-codigo">Presentación</label>
                    <input
                      id="presentacion-codigo"
                      type="text"
                      maxLength={100}
                      value={presentacion}
                      onChange={(e) => setPresentacion(e.target.value)}
                      disabled={guardando}
                    />
                  </div>
                </>
              )}
              {errorModal && <p style={{ color: 'red' }}>{errorModal}</p>}
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={cerrarModal} disabled={guardando}>
                  Cancelar
                </button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>
                  {guardando ? 'Guardando...' : 'Guardar'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {modalQR && (
        <div
          role="dialog"
          aria-modal="true"
          style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}
        >
          <div className="card" style={{ width: '100%', maxWidth: 400, textAlign: 'center' }}>
            <h2>QR interno generado</h2>
            <p style={{ fontSize: '1.2rem', fontWeight: 'bold', margin: '1rem 0' }}>{codigoQR}</p>
            <button type="button" className="btn btn-primary" onClick={() => { setModalQR(false); cargarCodigos(); }}>
              Cerrar
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
