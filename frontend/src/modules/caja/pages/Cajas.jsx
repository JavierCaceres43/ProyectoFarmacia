import { useEffect, useRef, useState } from 'react';
import { cajasApi } from '../services/cajasApi.js';

const NOMBRE_MAX = 50;

function normalizar(texto) {
  return String(texto || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();
}

export default function Cajas() {
  const [cajas, setCajas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [primeraCarga, setPrimeraCarga] = useState(true);
  const [error, setError] = useState('');
  const [busqueda, setBusqueda] = useState('');
  const [mostrarInactivas, setMostrarInactivas] = useState(false);
  const [modalAbierto, setModalAbierto] = useState(false);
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
      const res = await cajasApi.listar({ todas: mostrarInactivas });
      setCajas(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar cajas');
    } finally {
      setCargando(false);
      setRecargando(false);
      setPrimeraCarga(false);
    }
  }

  useEffect(() => {
    cargar();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mostrarInactivas]);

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
    setNombre('');
    setErrorNombre('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function cerrarModal() {
    if (guardando) return;
    setModalAbierto(false);
    setNombre('');
    setErrorNombre('');
    setErrorModal('');
  }

  async function guardar(event) {
    if (event) event.preventDefault();
    if (guardando) return;
    const limpio = nombre.trim();
    if (limpio.length < 1 || limpio.length > NOMBRE_MAX) {
      setErrorNombre('El nombre debe tener entre 1 y 50 caracteres.');
      return;
    }
    setGuardando(true);
    setErrorNombre('');
    setErrorModal('');
    try {
      await cajasApi.crear(limpio);
      setModalAbierto(false);
      setNombre('');
      await cargar();
    } catch (err) {
      if (err.status === 422) {
        setErrorNombre(err.message || 'El nombre no es válido.');
      } else {
        setErrorModal(err.message || 'Error al guardar la caja');
      }
    } finally {
      setGuardando(false);
    }
  }

  async function deshabilitar(caja) {
    if (!window.confirm(`¿Deseas deshabilitar la caja "${caja.nombre}"?`)) return;
    setAccionId(caja.id_caja);
    try {
      await cajasApi.deshabilitar(caja.id_caja);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al deshabilitar la caja');
    } finally {
      setAccionId(null);
    }
  }

  async function habilitar(caja) {
    setAccionId(caja.id_caja);
    try {
      await cajasApi.habilitar(caja.id_caja);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al habilitar la caja');
    } finally {
      setAccionId(null);
    }
  }

  const filtradas = cajas.filter((c) =>
    normalizar(c.nombre).includes(normalizar(busqueda.trim()))
  );

  const ocupado = guardando || accionId !== null;

  if (cargando) return <p>Cargando cajas...</p>;

  let mensajeVacio = 'No hay cajas registradas.';
  if (filtradas.length === 0) {
    if (busqueda.trim()) mensajeVacio = 'Ninguna caja coincide con la búsqueda.';
    else if (!mostrarInactivas) mensajeVacio = 'No hay cajas activas.';
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Caja y tesorería</p>
          <h1>Cajas</h1>
          <p className="module-subtitle">Administra las cajas de la farmacia.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado}>
          Nueva caja
        </button>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="busqueda-caja">Buscar</label>
            <input
              id="busqueda-caja"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Nombre de la caja"
            />
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={mostrarInactivas}
                onChange={(e) => setMostrarInactivas(e.target.checked)}
                disabled={ocupado}
              />{' '}
              Mostrar inactivas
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
                <th>Sesión abierta</th>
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
                <tr key={c.id_caja}>
                  <td>{c.nombre}</td>
                  <td>{c.estado}</td>
                  <td>{c.sesion_abierta ? 'Sí' : 'No'}</td>
                  <td className="cell-actions">
                    {c.estado === 'Activa' ? (
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => deshabilitar(c)}
                        disabled={ocupado || c.sesion_abierta}
                        title={c.sesion_abierta ? 'Cierre la sesión de caja antes de deshabilitarla.' : undefined}
                      >
                        {accionId === c.id_caja ? 'Procesando...' : 'Deshabilitar'}
                      </button>
                    ) : (
                      <button type="button" className="btn btn-outline" onClick={() => habilitar(c)} disabled={ocupado}>
                        {accionId === c.id_caja ? 'Procesando...' : 'Habilitar'}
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
            <h2>Nueva caja</h2>
            <form onSubmit={guardar}>
              <div className="form-group">
                <label htmlFor="nombre-caja">Nombre</label>
                <input
                  ref={inputNombreRef}
                  id="nombre-caja"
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
