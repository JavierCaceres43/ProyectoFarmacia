import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  actualizarProveedor,
  crearProveedor,
  deshabilitarProveedor,
  habilitarProveedor,
  listarProveedores,
} from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const TAMANO_PAGINA = 20
const NOMBRE_MAX = 120
const NIT_MAX = 20
const CONTACTO_MAX = 100
const TELEFONO_MAX = 30
const CORREO_MAX = 100
const DIRECCION_MAX = 200

const FORMULARIO_VACIO = {
  nombre: '',
  nit: '',
  contacto: '',
  telefono: '',
  correo: '',
  direccion: '',
  dias_credito: '',
}

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

function formatearPlazo(valor) {
  if (valor == null || valor === '') return '—'
  const n = Number(valor)
  if (Number.isNaN(n)) return '—'
  if (n === 0) return 'Contado'
  return `${n} días`
}

function correoValido(valor) {
  if (!valor) return true
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(valor)
}

export default function Proveedores() {
  const { tienePermiso } = useAuth()
  const puedeGestionar = tienePermiso('PROVEEDORES_GESTIONAR')

  const [items, setItems] = useState([])
  const [total, setTotal] = useState(0)
  const [pagina, setPagina] = useState(1)
  const [tamano] = useState(TAMANO_PAGINA)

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

  // Debounce de búsqueda (400 ms) y vuelta a página 1.
  useEffect(() => {
    const timer = setTimeout(() => {
      setBusquedaAplicada(busqueda)
      setPagina(1)
    }, 400)
    return () => clearTimeout(timer)
  }, [busqueda])

  // Carga de datos.
  useEffect(() => {
    let activo = true
    if (primeraCarga && recargaToken === 0) setCargando(true)
    else setRecargando(true)
    setError('')
    listarProveedores({
      texto: busquedaAplicada.trim() || undefined,
      pagina,
      tamano,
      incluirDeshabilitados: mostrarDeshabilitados,
    })
      .then((data) => {
        if (!activo) return
        const respuesta = data || {}
        setItems(Array.isArray(respuesta.items) ? respuesta.items : [])
        setTotal(Number.isFinite(respuesta.total) ? respuesta.total : 0)
      })
      .catch((err) => {
        if (!activo) return
        setError(err?.message || 'No se pudieron cargar los proveedores.')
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
  }, [busquedaAplicada, mostrarDeshabilitados, pagina, tamano, recargaToken])

  // Accesibilidad del modal.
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

  function abrirEditar(proveedor) {
    focoAnterior.current = document.activeElement
    setSeleccionado(proveedor)
    setFormulario({
      nombre: proveedor.nombre || '',
      nit: proveedor.nit || '',
      contacto: proveedor.contacto || '',
      telefono: proveedor.telefono || '',
      correo: proveedor.correo || '',
      direccion: proveedor.direccion || '',
      dias_credito: proveedor.dias_credito == null ? '' : String(proveedor.dias_credito),
    })
    setErrores({})
    setErrorModal('')
    setModal('editar')
  }

  function abrirVer(proveedor) {
    focoAnterior.current = document.activeElement
    setSeleccionado(proveedor)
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

    const nitLimpio = formulario.nit.trim()
    if (!nitLimpio) nuevosErrores.nit = 'El NIT es obligatorio.'
    else if (nitLimpio.length > NIT_MAX) nuevosErrores.nit = `El NIT no puede superar ${NIT_MAX} caracteres.`

    if (formulario.contacto.trim().length > CONTACTO_MAX)
      nuevosErrores.contacto = `El contacto no puede superar ${CONTACTO_MAX} caracteres.`
    if (formulario.telefono.trim().length > TELEFONO_MAX)
      nuevosErrores.telefono = `El teléfono no puede superar ${TELEFONO_MAX} caracteres.`
    if (formulario.correo.trim().length > CORREO_MAX)
      nuevosErrores.correo = `El correo no puede superar ${CORREO_MAX} caracteres.`
    else if (formulario.correo.trim() && !correoValido(formulario.correo.trim()))
      nuevosErrores.correo = 'El correo electrónico no tiene un formato válido.'

    if (formulario.direccion.trim().length > DIRECCION_MAX)
      nuevosErrores.direccion = `La dirección no puede superar ${DIRECCION_MAX} caracteres.`

    const plazoTexto = formulario.dias_credito.trim()
    if (plazoTexto !== '') {
      if (!/^-?\d+$/.test(plazoTexto)) {
        nuevosErrores.dias_credito = 'El plazo debe ser un número entero.'
      } else {
        const n = Number(plazoTexto)
        if (n < 0 || n > 365) nuevosErrores.dias_credito = 'El plazo debe estar entre 0 y 365.'
      }
    } else if (editando && seleccionado?.dias_credito != null) {
      nuevosErrores.dias_credito = 'Indica 0 para Contado: el plazo no se puede dejar en blanco.'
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
      if (editando) {
        const payload = {
          nombre: formulario.nombre.trim(),
          nit: formulario.nit.trim(),
          contacto: formulario.contacto.trim(),
          telefono: formulario.telefono.trim(),
          correo: formulario.correo.trim(),
          direccion: formulario.direccion.trim(),
        }
        const plazoTexto = formulario.dias_credito.trim()
        if (plazoTexto !== '') payload.dias_credito = Number(plazoTexto)
        await actualizarProveedor(seleccionado.id_proveedor, payload)
      } else {
        const payload = {
          nombre: formulario.nombre.trim(),
          nit: formulario.nit.trim(),
        }
        if (formulario.contacto.trim()) payload.contacto = formulario.contacto.trim()
        if (formulario.telefono.trim()) payload.telefono = formulario.telefono.trim()
        if (formulario.correo.trim()) payload.correo = formulario.correo.trim()
        if (formulario.direccion.trim()) payload.direccion = formulario.direccion.trim()
        const plazoTexto = formulario.dias_credito.trim()
        if (plazoTexto !== '') payload.dias_credito = Number(plazoTexto)
        await crearProveedor(payload)
      }
      setModal(null)
      setSeleccionado(null)
      setFormulario(FORMULARIO_VACIO)
      setMensaje('Proveedor guardado')
      setPrimeraCarga(false)
      setRecargaToken((t) => t + 1)
    } catch (err) {
      const status = err?.status
      if (status === 422 || status === 403 || status === 400) {
        setErrorModal(err?.message || 'No se pudo guardar el proveedor.')
      } else {
        setErrorModal(err?.message || 'No se pudo guardar el proveedor.')
      }
    } finally {
      setGuardando(false)
    }
  }

  async function deshabilitar(proveedor) {
    const ok = window.confirm(
      `¿Deshabilitar a «${proveedor.nombre}»? Ya no podrá usarse en compras nuevas; el historial se conserva.`,
    )
    if (!ok) return
    setAccionId(proveedor.id_proveedor)
    setErrorAccion('')
    setMensaje('')
    try {
      await deshabilitarProveedor(proveedor.id_proveedor)
      setMensaje(`El proveedor ${proveedor.nombre} se deshabilitó correctamente.`)
      recargar()
    } catch (err) {
      setErrorAccion(err?.message || 'No se pudo deshabilitar el proveedor.')
    } finally {
      setAccionId(null)
    }
  }

  async function habilitar(proveedor) {
    const ok = window.confirm(`¿Habilitar a «${proveedor.nombre}»?`)
    if (!ok) return
    setAccionId(proveedor.id_proveedor)
    setErrorAccion('')
    setMensaje('')
    try {
      await habilitarProveedor(proveedor.id_proveedor)
      setMensaje(`El proveedor ${proveedor.nombre} se habilitó correctamente.`)
      recargar()
    } catch (err) {
      setErrorAccion(err?.message || 'No se pudo habilitar el proveedor.')
    } finally {
      setAccionId(null)
    }
  }

  function recargar() {
    setPrimeraCarga(false)
    setRecargaToken((t) => t + 1)
  }

  const ocupado = guardando || accionId !== null
  const totalPaginas = Math.max(1, Math.ceil(total / tamano))
  const desde = total === 0 ? 0 : (pagina - 1) * tamano + 1
  const hasta = Math.min(pagina * tamano, total)

  if (cargando) {
    return (
      <div className="module-page">
        <div className="loading-state" role="status">Cargando proveedores...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Proveedores y clientes</p>
          <h1>Proveedores</h1>
          <p className="module-subtitle">Gestiona los proveedores y sus datos de contacto.</p>
        </div>
        {puedeGestionar && (
          <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado}>
            Nuevo proveedor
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
            <label htmlFor="busqueda-proveedor">Buscar</label>
            <input
              id="busqueda-proveedor"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Nombre o NIT del proveedor"
              disabled={ocupado}
            />
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={mostrarDeshabilitados}
                onChange={(e) => {
                  setMostrarDeshabilitados(e.target.checked)
                  setPagina(1)
                }}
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
        <div className="empty-state">No hay proveedores con esos filtros</div>
      )}

      {!error && items.length > 0 && (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Proveedores registrados</caption>
              <thead>
                <tr>
                  <th scope="col">Nombre</th>
                  <th scope="col">NIT</th>
                  <th scope="col">Contacto</th>
                  <th scope="col">Teléfono</th>
                  <th scope="col">Plazo</th>
                  <th scope="col" className="pc-num">Saldo por pagar</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {items.map((p) => {
                  const habilitado = p.estado === 'Habilitado'
                  const saldo = Number(p.saldo_por_pagar || 0)
                  return (
                    <tr key={p.id_proveedor}>
                      <td>{p.nombre}</td>
                      <td>{p.nit}</td>
                      <td>{p.contacto || '—'}</td>
                      <td>{p.telefono || '—'}</td>
                      <td>{formatearPlazo(p.dias_credito)}</td>
                      <td className={`pc-num ${saldo > 0 ? 'pc-saldo-alto' : ''}`}>
                        {formatoMoneda.format(saldo)}
                      </td>
                      <td>
                        <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
                          {p.estado || 'Sin estado'}
                        </span>
                      </td>
                      <td className="cell-actions">
                        <button
                          type="button"
                          className="btn btn-outline btn-small"
                          onClick={() => abrirVer(p)}
                          disabled={ocupado}
                        >
                          Ver
                        </button>
                        {puedeGestionar && (
                          <>
                            <button
                              type="button"
                              className="btn btn-outline btn-small"
                              onClick={() => abrirEditar(p)}
                              disabled={ocupado}
                            >
                              Editar
                            </button>
                            {habilitado ? (
                              <button
                                type="button"
                                className="btn btn-outline btn-small"
                                onClick={() => deshabilitar(p)}
                                disabled={ocupado}
                              >
                                {accionId === p.id_proveedor ? 'Procesando...' : 'Deshabilitar'}
                              </button>
                            ) : (
                              <button
                                type="button"
                                className="btn btn-outline btn-small"
                                onClick={() => habilitar(p)}
                                disabled={ocupado}
                              >
                                {accionId === p.id_proveedor ? 'Procesando...' : 'Habilitar'}
                              </button>
                            )}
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

      {!error && items.length > 0 && (
        <div className="pc-pagination">
          <span className="pc-pagination-info">
            Mostrando {desde}–{hasta} de {total}
          </span>
          <div className="pc-pagination-buttons">
            <button
              type="button"
              className="btn btn-outline btn-small"
              onClick={() => setPagina((p) => Math.max(1, p - 1))}
              disabled={ocupado || pagina <= 1}
            >
              Anterior
            </button>
            <button
              type="button"
              className="btn btn-outline btn-small"
              onClick={() => setPagina((p) => Math.min(totalPaginas, p + 1))}
              disabled={ocupado || pagina >= totalPaginas}
            >
              Siguiente
            </button>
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
            aria-labelledby="proveedor-modal-titulo"
            aria-describedby="proveedor-modal-descripcion"
          >
            <div className="modal-header">
              <div>
                <h2 id="proveedor-modal-titulo">
                  {modal === 'crear'
                    ? 'Nuevo proveedor'
                    : modal === 'editar'
                      ? 'Editar proveedor'
                      : 'Detalle del proveedor'}
                </h2>
                <p id="proveedor-modal-descripcion">
                  {modal === 'ver'
                    ? 'Datos del proveedor en solo lectura.'
                    : 'Complete la información del proveedor.'}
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
                    <label htmlFor="prov-nombre">Nombre *</label>
                    <input
                      ref={primerCampoRef}
                      id="prov-nombre"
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
                    <label htmlFor="prov-nit">NIT *</label>
                    <input
                      id="prov-nit"
                      name="nit"
                      type="text"
                      maxLength={NIT_MAX}
                      value={formulario.nit}
                      onChange={cambiarCampo}
                      disabled={guardando}
                      required
                    />
                    {errores.nit && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.nit}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="prov-contacto">Contacto</label>
                    <input
                      id="prov-contacto"
                      name="contacto"
                      type="text"
                      maxLength={CONTACTO_MAX}
                      value={formulario.contacto}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.contacto && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.contacto}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="prov-telefono">Teléfono</label>
                    <input
                      id="prov-telefono"
                      name="telefono"
                      type="text"
                      maxLength={TELEFONO_MAX}
                      value={formulario.telefono}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.telefono && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.telefono}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="prov-correo">Correo</label>
                    <input
                      id="prov-correo"
                      name="correo"
                      type="email"
                      maxLength={CORREO_MAX}
                      value={formulario.correo}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.correo && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.correo}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="prov-direccion">Dirección</label>
                    <input
                      id="prov-direccion"
                      name="direccion"
                      type="text"
                      maxLength={DIRECCION_MAX}
                      value={formulario.direccion}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.direccion && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.direccion}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="prov-plazo">Plazo de pago (días)</label>
                    <input
                      id="prov-plazo"
                      name="dias_credito"
                      type="number"
                      min={0}
                      max={365}
                      step={1}
                      value={formulario.dias_credito}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    <small className="field-help">
                      0 = Contado. Vacío = sin dato (solo al crear o si no tenía plazo).
                    </small>
                    {errores.dias_credito && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.dias_credito}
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
                  <dt>NIT</dt>
                  <dd>{seleccionado.nit}</dd>
                  <dt>Contacto</dt>
                  <dd>{seleccionado.contacto || '—'}</dd>
                  <dt>Teléfono</dt>
                  <dd>{seleccionado.telefono || '—'}</dd>
                  <dt>Correo</dt>
                  <dd>{seleccionado.correo || '—'}</dd>
                  <dt>Dirección</dt>
                  <dd>{seleccionado.direccion || '—'}</dd>
                  <dt>Plazo</dt>
                  <dd>{formatearPlazo(seleccionado.dias_credito)}</dd>
                  <dt>Saldo por pagar</dt>
                  <dd className={Number(seleccionado.saldo_por_pagar || 0) > 0 ? 'pc-saldo-alto' : ''}>
                    {formatoMoneda.format(Number(seleccionado.saldo_por_pagar || 0))}
                  </dd>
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
