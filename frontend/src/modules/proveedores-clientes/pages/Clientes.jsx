import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  actualizarCliente,
  crearCliente,
  deshabilitarCliente,
  listarClientes,
} from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const NOMBRE_MAX = 120
const DOCUMENTO_MAX = 20

const FORMULARIO_VACIO = {
  nombre: '',
  documento: '',
  limite_credito: '',
}

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

function formatearEstado(valor) {
  return valor === 'Habilitado' ? 'Habilitado' : 'Deshabilitado'
}

function correoValido(valor) {
  if (!valor) return true
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(valor)
}

export default function Clientes() {
  const { tienePermiso } = useAuth()
  const puedeGestionar = tienePermiso('CLIENTES_GESTIONAR')

  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [recargando, setRecargando] = useState(false)
  const [primeraCarga, setPrimeraCarga] = useState(true)
  const [recargaToken, setRecargaToken] = useState(0)
  const [error, setError] = useState('')

  const [busqueda, setBusqueda] = useState('')
  const [busquedaAplicada, setBusquedaAplicada] = useState('')
  const [mostrarDeshabilitados, setMostrarDeshabilitados] = useState(false)

  const [modal, setModal] = useState(null) // 'crear' | 'editar' | 'ver' | null
  const [seleccionado, setSeleccionado] = useState(null)
  const [formulario, setFormulario] = useState(FORMULARIO_VACIO)
  const [errores, setErrores] = useState({})
  const [errorModal, setErrorModal] = useState('')
  const [guardando, setGuardando] = useState(false)

  const [accionId, setAccionId] = useState(null)
  const [mensaje, setMensaje] = useState('')
  const [errorAccion, setErrorAccion] = useState('')

  const modalRef = useRef(null)
  const focoAnterior = useRef(null)
  const primerCampoRef = useRef(null)

  useEffect(() => {
    const timer = setTimeout(() => {
      setBusquedaAplicada(busqueda)
    }, 400)
    return () => clearTimeout(timer)
  }, [busqueda])

  useEffect(() => {
    let activo = true
    if (primeraCarga && recargaToken === 0) setCargando(true)
    else setRecargando(true)
    setError('')
    listarClientes({
      texto: busquedaAplicada.trim() || undefined,
      incluirDeshabilitados: mostrarDeshabilitados,
    })
      .then((data) => {
        if (!activo) return
        setItems(Array.isArray(data) ? data : [])
      })
      .catch((err) => {
        if (!activo) return
        setError(err?.message || 'No se pudieron cargar los clientes.')
      })
      .finally(() => {
        if (!activo) return
        setCargando(false)
        setRecargando(false)
        setPrimeraCarga(false)
      })
    return () => {
      activo = false
    }
  }, [busquedaAplicada, mostrarDeshabilitados, recargaToken])

  useEffect(() => {
    if (!modal) {
      if (focoAnterior.current?.isConnected) focoAnterior.current.focus()
      focoAnterior.current = null
      return undefined
    }
    const contenedor = modalRef.current
    if (!contenedor) return undefined
    const obtenerEnfocables = () =>
      Array.from(
        contenedor.querySelectorAll(
          'button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), a[href], [tabindex]:not([tabindex="-1"])',
        ),
      )
    if (!contenedor.contains(document.activeElement)) obtenerEnfocables()[0]?.focus()
    const contenerFoco = (event) => {
      if (event.key !== 'Tab') return
      const enfocables = obtenerEnfocables()
      const primero = enfocables[0]
      const ultimo = enfocables.at(-1)
      if (!primero || !ultimo) return
      if (event.shiftKey && (document.activeElement === primero || !contenedor.contains(document.activeElement))) {
        event.preventDefault()
        ultimo.focus()
      } else if (!event.shiftKey && (document.activeElement === ultimo || !contenedor.contains(document.activeElement))) {
        event.preventDefault()
        primero.focus()
      }
    }
    document.addEventListener('keydown', contenerFoco)
    return () => document.removeEventListener('keydown', contenerFoco)
  }, [modal])

  useEffect(() => {
    if (!modal) return undefined
    const cerrarConEscape = (event) => {
      if (event.key === 'Escape' && !guardando) cerrarModal()
    }
    document.addEventListener('keydown', cerrarConEscape)
    return () => document.removeEventListener('keydown', cerrarConEscape)
  }, [modal, guardando])

  function cerrarModal() {
    if (guardando) return
    setModal(null)
    setSeleccionado(null)
    setFormulario(FORMULARIO_VACIO)
    setErrores({})
    setErrorModal('')
  }

  function abrirNueva() {
    focoAnterior.current = document.activeElement
    setSeleccionado(null)
    setFormulario(FORMULARIO_VACIO)
    setErrores({})
    setErrorModal('')
    setModal('crear')
  }

  function abrirEditar(cliente) {
    focoAnterior.current = document.activeElement
    setSeleccionado(cliente)
    setFormulario({
      nombre: cliente.nombre || '',
      documento: cliente.documento || '',
      limite_credito: cliente.limite_credito == null ? '' : String(cliente.limite_credito),
    })
    setErrores({})
    setErrorModal('')
    setModal('editar')
  }

  function abrirVer(cliente) {
    focoAnterior.current = document.activeElement
    setSeleccionado(cliente)
    setModal('ver')
  }

  function cambiarCampo(event) {
    const { name, value } = event.target
    setFormulario((actual) => ({ ...actual, [name]: value }))
    setErrores((actual) => {
      if (!actual[name]) return actual
      const siguiente = { ...actual }
      delete siguiente[name]
      return siguiente
    })
    setErrorModal('')
  }

  function validarFormulario(editando) {
    const nuevosErrores = {}
    const nombreLimpio = formulario.nombre.trim()
    if (!nombreLimpio) nuevosErrores.nombre = 'El nombre es obligatorio.'
    else if (nombreLimpio.length > NOMBRE_MAX) nuevosErrores.nombre = `El nombre no puede superar ${NOMBRE_MAX} caracteres.`

    const documentoLimpio = formulario.documento.trim()
    if (!documentoLimpio) nuevosErrores.documento = 'El documento es obligatorio.'
    else if (documentoLimpio.length > DOCUMENTO_MAX)
      nuevosErrores.documento = `El documento no puede superar ${DOCUMENTO_MAX} caracteres.`

    const limiteTexto = formulario.limite_credito.trim()
    if (limiteTexto !== '') {
      const n = Number(limiteTexto)
      if (!Number.isFinite(n) || n < 0) {
        nuevosErrores.limite_credito = 'El límite de crédito debe ser un número mayor o igual a 0.'
      }
    }

    return nuevosErrores
  }

  async function guardar(event) {
    if (event) event.preventDefault()
    if (guardando) return

    const editando = modal === 'editar'
    const nuevosErrores = validarFormulario(editando)
    if (Object.keys(nuevosErrores).length > 0) {
      setErrores(nuevosErrores)
      return
    }
    setErrores({})
    setErrorModal('')
    setGuardando(true)

    try {
      const payload = {
        nombre: formulario.nombre.trim(),
        documento: formulario.documento.trim(),
        limite_credito: Number(formulario.limite_credito.trim() || 0),
      }
      if (editando) {
        await actualizarCliente(seleccionado.id_cliente, payload)
      } else {
        await crearCliente(payload)
      }
      setModal(null)
      setSeleccionado(null)
      setFormulario(FORMULARIO_VACIO)
      setMensaje('Cliente guardado')
      setPrimeraCarga(false)
      setRecargaToken((t) => t + 1)
    } catch (err) {
      setErrorModal(err?.message || 'No se pudo guardar el cliente.')
    } finally {
      setGuardando(false)
    }
  }

  async function deshabilitar(cliente) {
    const ok = window.confirm(
      `¿Deshabilitar a «${cliente.nombre}»? Ya no podrá usarse en ventas nuevas; el historial se conserva.`,
    )
    if (!ok) return
    setAccionId(cliente.id_cliente)
    setErrorAccion('')
    setMensaje('')
    try {
      await deshabilitarCliente(cliente.id_cliente)
      setMensaje(`El cliente ${cliente.nombre} se deshabilitó correctamente.`)
      recargar()
    } catch (err) {
      setErrorAccion(err?.message || 'No se pudo deshabilitar el cliente.')
    } finally {
      setAccionId(null)
    }
  }

  function recargar() {
    setPrimeraCarga(false)
    setRecargaToken((t) => t + 1)
  }

  const ocupado = guardando || accionId !== null

  if (cargando) {
    return (
      <div className="module-page">
        <div className="loading-state" role="status">Cargando clientes...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Proveedores y clientes</p>
          <h1>Clientes</h1>
          <p className="module-subtitle">Gestiona los clientes y sus datos de contacto.</p>
        </div>
        {puedeGestionar && (
          <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado}>
            Nuevo cliente
          </button>
        )}
      </div>

      {!puedeGestionar && (
        <div className="alert alert-warning" role="alert" aria-live="polite">
          Solo lectura
        </div>
      )}

      {mensaje && <div className="alert alert-success" role="status" aria-live="polite">{mensaje}</div>}
      {errorAccion && <div className="alert alert-error" role="alert" aria-live="assertive">{errorAccion}</div>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="busqueda-cliente">Buscar</label>
            <input
              id="busqueda-cliente"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Nombre o documento del cliente"
              disabled={ocupado}
            />
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={mostrarDeshabilitados}
                onChange={(e) => setMostrarDeshabilitados(e.target.checked)}
                disabled={ocupado}
              />{' '}
              Mostrar deshabilitados
            </label>
          </div>
        </div>
      </div>

      {error && (
        <div className="alert alert-error" role="alert">
          <p>{error}</p>
          <button type="button" className="btn btn-outline" onClick={() => recargar()}>
            Reintentar
          </button>
        </div>
      )}

      {recargando && <p style={{ color: '#8a5a44' }} aria-live="polite">Actualizando...</p>}

      {!error && items.length === 0 && (
        <div className="empty-state">No hay clientes con esos filtros</div>
      )}

      {!error && items.length > 0 && (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Clientes registrados</caption>
              <thead>
                <tr>
                  <th scope="col">Nombre</th>
                  <th scope="col">Documento</th>
                  <th scope="col" className="pc-num">Límite de crédito</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {items.map((c) => {
                  const habilitado = c.estado === 'Habilitado'
                  const limite = Number(c.limite_credito || 0)
                  return (
                    <tr key={c.id_cliente}>
                      <td>{c.nombre}</td>
                      <td>{c.documento}</td>
                      <td className="pc-num">{formatoMoneda.format(limite)}</td>
                      <td>
                        <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
                          {c.estado || 'Sin estado'}
                        </span>
                      </td>
                      <td className="cell-actions">
                        <button
                          type="button"
                          className="btn btn-outline btn-small"
                          onClick={() => abrirVer(c)}
                          disabled={ocupado}
                        >
                          Ver
                        </button>
                        {puedeGestionar && (
                          <>
                            <button
                              type="button"
                              className="btn btn-outline btn-small"
                              onClick={() => abrirEditar(c)}
                              disabled={ocupado}
                            >
                              Editar
                            </button>
                            {habilitado ? (
                              <button
                                type="button"
                                className="btn btn-outline btn-small"
                                onClick={() => deshabilitar(c)}
                                disabled={ocupado}
                              >
                                {accionId === c.id_cliente ? 'Procesando...' : 'Deshabilitar'}
                              </button>
                            ) : null}
                          </>
                        )}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modal && (
        <div
          className="modal-backdrop"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget && !guardando) cerrarModal()
          }}
        >
          <section
            ref={modalRef}
            className="modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="cliente-modal-titulo"
            aria-describedby="cliente-modal-descripcion"
          >
            <div className="modal-header">
              <div>
                <h2 id="cliente-modal-titulo">
                  {modal === 'crear'
                    ? 'Nuevo cliente'
                    : modal === 'editar'
                      ? 'Editar cliente'
                      : 'Detalle del cliente'}
                </h2>
                <p id="cliente-modal-descripcion">
                  {modal === 'ver'
                    ? 'Datos del cliente en solo lectura.'
                    : 'Complete la información del cliente.'}
                </p>
              </div>
              <button
                type="button"
                className="modal-close"
                aria-label="Cerrar"
                onClick={cerrarModal}
                disabled={guardando}
              >
                ×
              </button>
            </div>

            {modal !== 'ver' && (
              <form onSubmit={guardar}>
                {errorModal && (
                  <div className="alert alert-error" role="alert" aria-live="assertive">
                    {errorModal}
                  </div>
                )}

                <div className="form-grid">
                  <div className="form-group">
                    <label htmlFor="cli-nombre">Nombre *</label>
                    <input
                      ref={primerCampoRef}
                      id="cli-nombre"
                      name="nombre"
                      type="text"
                      maxLength={NOMBRE_MAX}
                      value={formulario.nombre}
                      onChange={cambiarCampo}
                      disabled={guardando}
                      required
                    />
                    {errores.nombre && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.nombre}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-documento">Documento *</label>
                    <input
                      id="cli-documento"
                      name="documento"
                      type="text"
                      maxLength={DOCUMENTO_MAX}
                      value={formulario.documento}
                      onChange={cambiarCampo}
                      disabled={guardando}
                      required
                    />
                    {errores.documento && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.documento}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-limite">Límite de crédito</label>
                    <input
                      id="cli-limite"
                      name="limite_credito"
                      type="number"
                      min={0}
                      step={0.01}
                      value={formulario.limite_credito}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    <small className="field-help">Valor en BOB. Vacío = 0.</small>
                    {errores.limite_credito && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.limite_credito}
                      </span>
                    )}
                  </div>
                </div>

                <div className="modal-actions">
                  <button type="button" className="btn btn-outline" onClick={cerrarModal} disabled={guardando}>
                    Cancelar
                  </button>
                  <button type="submit" className="btn btn-primary" disabled={guardando}>
                    {guardando ? 'Guardando...' : 'Guardar'}
                  </button>
                </div>
              </form>
            )}

            {modal === 'ver' && seleccionado && (
              <div>
                <dl className="detail-list">
                  <dt>Nombre</dt>
                  <dd>{seleccionado.nombre}</dd>
                  <dt>Documento</dt>
                  <dd>{seleccionado.documento}</dd>
                  <dt>Límite de crédito</dt>
                  <dd className="pc-num">{formatoMoneda.format(Number(seleccionado.limite_credito || 0))}</dd>
                  <dt>Estado</dt>
                  <dd>
                    <span
                      className={`badge ${
                        seleccionado.estado === 'Habilitado' ? 'badge-success' : 'badge-danger'
                      }`}
                    >
                      {seleccionado.estado}
                    </span>
                  </dd>
                </dl>
                <div className="modal-actions">
                  <button type="button" className="btn btn-outline" onClick={cerrarModal}>
                    Cerrar
                  </button>
                </div>
              </div>
            )}
          </section>
        </div>
      )}
    </div>
  )
}
