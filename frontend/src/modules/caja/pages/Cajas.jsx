import { useEffect, useRef, useState } from 'react';
import { cajasApi } from '../services/cajasApi.js';
import ConfirmDialog from '../components/ConfirmDialog.jsx';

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
  const [editando, setEditando] = useState(null);
  const [nombre, setNombre] = useState('');
  const [errorNombre, setErrorNombre] = useState('');
  const [errorModal, setErrorModal] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [accionId, setAccionId] = useState(null);
  const [confirm, setConfirm] = useState(null);
  const [confirmBusy, setConfirmBusy] = useState(false);
  const inputNombreRef = useRef(null);

  const ocupado = guardando || confirmBusy || accionId !== null || confirm !== null;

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
    setEditando(null);
    setNombre('');
    setErrorNombre('');
    setErrorModal('');
    setModalAbierto(true);
  }

  function abrirRenombrar(caja) {
    setEditando(caja);
    setNombre(caja.nombre || '');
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
      setErrorNombre('El nombre debe tener entre 1 y 50 caracteres.');
      return;
    }
    setGuardando(true);
    setErrorNombre('');
    setErrorModal('');
    try {
      if (editando) {
        await cajasApi.renombrar(editando.id_caja, limpio);
      } else {
        await cajasApi.crear(limpio);
      }
      setModalAbierto(false);
      setEditando(null);
      setNombre('');
      await cargar();
    } catch (err) {
      if (err.status === 422) {
        setErrorNombre(err.message || 'El nombre no es válido.');
      } else {
        setErrorModal(err.message || (editando ? 'Error al renombrar la caja' : 'Error al guardar la caja'));
      }
    } finally {
      setGuardando(false);
    }
  }

  function abrirConfirmacion({ title, message, confirmLabel, confirmTone, caja, action }) {
    setConfirm({ title, message, confirmLabel, confirmTone, id_caja: caja.id_caja, action });
  }

  function confirmarDeshabilitar(caja) {
    abrirConfirmacion({
      title: 'Deshabilitar caja',
      message: `Se deshabilitará la caja "${caja.nombre}". Podrá habilitarla después.`,
      confirmLabel: 'Deshabilitar',
      confirmTone: 'danger',
      caja,
      action: () => cajasApi.deshabilitar(caja.id_caja),
    });
  }

  function confirmarHabilitar(caja) {
    abrirConfirmacion({
      title: 'Habilitar caja',
      message: `Se habilitará la caja "${caja.nombre}".`,
      confirmLabel: 'Habilitar',
      confirmTone: 'primary',
      caja,
      action: () => cajasApi.habilitar(caja.id_caja),
    });
  }

  function confirmarEliminar(caja) {
    abrirConfirmacion({
      title: 'Eliminar caja',
      message: `Se eliminará la caja "${caja.nombre}". Esta acción no se puede deshacer y solo funciona si nunca se usó.`,
      confirmLabel: 'Eliminar',
      confirmTone: 'danger',
      caja,
      action: () => cajasApi.eliminar(caja.id_caja),
    });
  }

  async function ejecutarConfirmado() {
    if (!confirm || confirmBusy) return;
    const idCaja = confirm.id_caja;
    setConfirmBusy(true);
    setAccionId(idCaja);
    setError('');
    try {
      await confirm.action();
      setConfirm(null);
      await cargar();
    } catch (err) {
      setError(err.message || 'No se pudo completar la acción');
    } finally {
      setConfirmBusy(false);
      setAccionId(null);
    }
  }

  const filtradas = cajas.filter((c) =>
    normalizar(c.nombre).includes(normalizar(busqueda.trim()))
  );

  if (cargando) return <p>Cargando cajas...</p>;

  let mensajeVacio = 'No hay cajas registradas.';
  if (filtradas.length === 0) {
    if (busqueda.trim()) mensajeVacio = 'Ninguna caja coincide con la búsqueda.';
    else if (!mostrarInactivas) mensajeVacio = 'No hay cajas activas.';
  }

  const tituloModal = editando ? 'Renombrar caja' : 'Nueva caja';
  const etiquetaGuardar = guardando ? 'Guardando...' : editando ? 'Guardar cambios' : 'Guardar';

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
                    <button
                      type="button"
                      className="btn btn-outline"
                      onClick={() => abrirRenombrar(c)}
                      disabled={ocupado}
                    >
                      Renombrar
                    </button>
                    {c.estado === 'Activa' ? (
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => confirmarDeshabilitar(c)}
                        disabled={ocupado || c.sesion_abierta}
                        title={c.sesion_abierta ? 'Cierre la sesión de caja antes de deshabilitarla.' : undefined}
                      >
                        {confirmBusy && accionId === c.id_caja ? 'Procesando...' : 'Deshabilitar'}
                      </button>
                    ) : (
                      <button
                        type="button"
                        className="btn btn-outline"
                        onClick={() => confirmarHabilitar(c)}
                        disabled={ocupado}
                      >
                        {confirmBusy && accionId === c.id_caja ? 'Procesando...' : 'Habilitar'}
                      </button>
                    )}
                    <button
                      type="button"
                      className="btn btn-outline"
                      onClick={() => confirmarEliminar(c)}
                      disabled={ocupado}
                    >
                      {confirmBusy && accionId === c.id_caja ? 'Procesando...' : 'Eliminar'}
                    </button>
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
            <h2>{tituloModal}</h2>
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
                  {etiquetaGuardar}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      <ConfirmDialog
        open={confirm !== null}
        title={confirm?.title}
        message={confirm?.message}
        confirmLabel={confirm?.confirmLabel}
        confirmTone={confirm?.confirmTone || 'danger'}
        onCancel={() => !confirmBusy && setConfirm(null)}
        onConfirm={ejecutarConfirmado}
        busy={confirmBusy}
      />
    </div>
  );
}
