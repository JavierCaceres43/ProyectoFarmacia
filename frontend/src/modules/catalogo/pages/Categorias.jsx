import { useEffect, useRef, useState } from 'react';
import { categoriasApi } from '../services/categoriasApi.js';

const NOMBRE_MAX = 80;

function normalizar(texto) {
  return String(texto || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();
}

export default function Categorias() {
  const [categorias, setCategorias] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [primeraCarga, setPrimeraCarga] = useState(true);
  const [error, setError] = useState('');
  const [busqueda, setBusqueda] = useState('');
  const [mostrarDeshabilitadas, setMostrarDeshabilitadas] = useState(false);
  const [modalAbierto, setModalAbierto] = useState(false);
  const [editando, setEditando] = useState(null);
  const [nombre, setNombre] = useState('');
  const [errorNombre, setErrorNombre] = useState('');
  const [errorModal, setErrorModal] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [accionId, setAccionId] = useState(null);
  const inputNombreRef = useRef(null);

  async function cargar() {
    if (primeraCarga) setCargando(true);
    else setRecargando(true);
    setError('');
    try {
      const res = await categoriasApi.listar({ todas: mostrarDeshabilitadas });
      setCategorias(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar categorías');
    } finally {
      setCargando(false);
      setRecargando(false);
      setPrimeraCarga(false);
    }
  }

  useEffect(() => {
    cargar();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mostrarDeshabilitadas]);

  useEffect(() => {
    if (!modalAbierto) return;
    const timer = setTimeout(() => {
      inputNombreRef.current?.focus();
    }, 0);
    function onKeyDown(event) {
      if (event.key === 'Escape' && !guardando) {
        cerrarModal();
      }
    }
    window.addEventListener('keydown', onKeyDown);
    return () => {
      clearTimeout(timer);
      window.removeEventListener('keydown', onKeyDown);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modalAbierto, guardando]);

  function abrirNueva() {
    setEditando(null);
    setNombre('');
    setErrorNombre('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function abrirEditar(categoria) {
    setEditando(categoria);
    setNombre(categoria.nombre);
    setErrorNombre('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function cerrarModal() {
    if (guardando) return;
    setModalAbierto(false);
    setEditando(null);
    setNombre('');
    setErrorNombre('');
    setErrorModal('');
  }

  async function guardar(event) {
    if (event) event.preventDefault();
    if (guardando) return;
    const limpio = nombre.trim();
    if (limpio.length < 1 || limpio.length > NOMBRE_MAX) {
      setErrorNombre('El nombre debe tener entre 1 y 80 caracteres.');
      return;
    }
    setGuardando(true);
    setErrorNombre('');
    setErrorModal('');
    try {
      if (editando) {
        await categoriasApi.modificar(editando.id_categoria, limpio);
      } else {
        await categoriasApi.crear(limpio);
      }
      setModalAbierto(false);
      setEditando(null);
      setNombre('');
      await cargar();
    } catch (err) {
      if (err.status === 422) {
        setErrorNombre(err.message || 'El nombre no es válido.');
      } else {
        setErrorModal(err.message || 'Error al guardar la categoría');
      }
    } finally {
      setGuardando(false);
    }
  }

  async function deshabilitar(categoria) {
    const mensaje = categoria.total_productos > 0
      ? `Esta categoría tiene ${categoria.total_productos} productos. Seguirán existiendo, pero no podrás editarlos hasta cambiarlos a otra categoría habilitada. ¿Deseas deshabilitarla?`
      : '¿Deseas deshabilitar esta categoría?';
    if (!window.confirm(mensaje)) return;
    setAccionId(categoria.id_categoria);
    try {
      await categoriasApi.deshabilitar(categoria.id_categoria);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al deshabilitar la categoría');
    } finally {
      setAccionId(null);
    }
  }

  async function habilitar(categoria) {
    setAccionId(categoria.id_categoria);
    try {
      await categoriasApi.habilitar(categoria.id_categoria);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al habilitar la categoría');
    } finally {
      setAccionId(null);
    }
  }

  // Las deshabilitadas aparecen primero para poder habilitarlas o corregirlas
  const filtradas = categorias
    .filter((c) => normalizar(c.nombre).includes(normalizar(busqueda.trim())))
    .sort((a, b) => {
      const da = a.estado === 'Habilitada' ? 1 : 0;
      const db = b.estado === 'Habilitada' ? 1 : 0;
      if (da !== db) return da - db;
      return normalizar(a.nombre).localeCompare(normalizar(b.nombre));
    });

  const ocupado = guardando || accionId !== null;

  if (cargando) return <p>Cargando categorías...</p>;

  let mensajeVacio = 'No hay categorías registradas.';
  if (filtradas.length === 0) {
    if (busqueda.trim()) mensajeVacio = 'Ninguna categoría coincide con la búsqueda.';
    else if (!mostrarDeshabilitadas) mensajeVacio = 'No hay categorías habilitadas.';
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Catálogo</p>
          <h1>Categorías</h1>
          <p className="module-subtitle">Gestiona las categorías de productos.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado}>
          Nueva categoría
        </button>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="busqueda">Buscar</label>
            <input
              id="busqueda"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Nombre de la categoría"
            />
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={mostrarDeshabilitadas}
                onChange={(e) => setMostrarDeshabilitadas(e.target.checked)}
                disabled={ocupado}
              />{' '}
              Mostrar deshabilitadas
            </label>
          </div>
        </div>
      </div>

      <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Nombre</th>
                <th>Estado</th>
                <th>Productos</th>
                <th>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtradas.length === 0 && (
                <tr>
                  <td colSpan={4}>{mensajeVacio}</td>
                </tr>
              )}
              {filtradas.map((c) => (
                <tr
                  key={c.id_categoria}
                  style={c.estado === 'Habilitada' ? undefined : { background: '#f6f2f0', color: '#8f8580' }}
                >
                  <td>{c.nombre}</td>
                  <td>
                    <span style={{ fontWeight: 700, color: c.estado === 'Habilitada' ? '#1a7f37' : '#b3261e' }}>
                      {c.estado}
                    </span>
                  </td>
                  <td>{c.total_productos}</td>
                  <td className="cell-actions">
                    <button type="button" className="btn btn-outline" onClick={() => abrirEditar(c)} disabled={ocupado}>
                      Editar
                    </button>
                    {c.estado === 'Habilitada' ? (
                      <button type="button" className="btn btn-outline" onClick={() => deshabilitar(c)} disabled={ocupado}>
                        {accionId === c.id_categoria ? 'Procesando...' : 'Deshabilitar'}
                      </button>
                    ) : (
                      <button type="button" className="btn btn-outline" onClick={() => habilitar(c)} disabled={ocupado}>
                        {accionId === c.id_categoria ? 'Procesando...' : 'Habilitar'}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {modalAbierto && (
        <div
          role="dialog"
          aria-modal="true"
          style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}
        >
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>{editando ? 'Editar categoría' : 'Nueva categoría'}</h2>
            <form onSubmit={guardar}>
              <div className="form-group">
                <label htmlFor="nombre-categoria">Nombre</label>
                <input
                  ref={inputNombreRef}
                  id="nombre-categoria"
                  type="text"
                  maxLength={NOMBRE_MAX}
                  value={nombre}
                  onChange={(e) => setNombre(e.target.value)}
                  disabled={guardando}
                />
                {errorNombre && <span className="field-help" style={{ color: 'red' }}>{errorNombre}</span>}
                {errorModal && <span className="field-help" style={{ color: 'red' }}>{errorModal}</span>}
              </div>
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
    </div>
  );
}
