import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  actualizarCliente,
  crearCliente,
  deshabilitarCliente,
  habilitarCliente,
  listarClientes,
} from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const NOMBRE_MAX = 120
const DOCUMENTO_MAX = 20
const TIPO_DOCUMENTO_MAX = 12
const COMPLEMENTO_MAX = 5
const RAZON_SOCIAL_MAX = 150
const TELEFONO_MAX = 30
const DIRECCION_MAX = 200
const CORREO_MAX = 100
const TAMANO_PAGINA = 20

const TIPOS_DOCUMENTO = [
  { valor: '', etiqueta: 'Sin tipo' },
  { valor: 'CI', etiqueta: 'CI - Cédula de identidad' },
  { valor: 'NIT', etiqueta: 'NIT - Número de identificación tributaria' },
  { valor: 'CEX', etiqueta: 'CEX - Cédula de extranjería' },
  { valor: 'PAS', etiqueta: 'PAS - Pasaporte' },
  { valor: 'OTRO', etiqueta: 'OTRO - Otro documento' },
]

const FORMULARIO_VACIO = {
  nombre: '',
  documento: '',
  tipo_documento: '',
  complemento: '',
  razon_social: '',
  telefono: '',
  direccion: '',
  correo: '',
  limite_credito: '',
  dias_credito: '',
}

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

function correoValido(valor) {
  if (!valor) return true
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(valor)
}

function formatearPlazo(valor) {
  if (valor == null || valor === '') return '—'
  const n = Number(valor)
  if (Number.isNaN(n)) return '—'
  if (n === 0) return 'Contado'
  return `${n} días`
}

export default function Clientes() {
  const { tienePermiso } = useAuth()
  const puedeGestionar = tienePermiso('CLIENTES_GESTIONAR')
  const puedeLimite = tienePermiso('CLIENTES_LIMITE_CREDITO')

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

  useEffect(() => {
    const timer = setTimeout(() => {
      setBusquedaAplicada(busqueda)
      setPagina(1)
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
  }, [busquedaAplicada, mostrarDeshabilitados, pagina, tamano, recargaToken])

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
      tipo_documento: cliente.tipo_documento || '',
      complemento: cliente.complemento || '',
      razon_social: cliente.razon_social || '',
      telefono: cliente.telefono || '',
      direccion: cliente.direccion || '',
      correo: cliente.correo || '',
      limite_credito: cliente.limite_credito == null ? '' : String(cliente.limite_credito),
      dias_credito: cliente.dias_credito == null ? '' : String(cliente.dias_credito),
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
    if (documentoLimpio.length > DOCUMENTO_MAX)
      nuevosErrores.documento = `El documento no puede superar ${DOCUMENTO_MAX} caracteres.`

    if (formulario.tipo_documento.length > TIPO_DOCUMENTO_MAX)
      nuevosErrores.tipo_documento = `El tipo de documento no puede superar ${TIPO_DOCUMENTO_MAX} caracteres.`
    if (formulario.complemento.trim().length > COMPLEMENTO_MAX)
      nuevosErrores.complemento = `El complemento no puede superar ${COMPLEMENTO_MAX} caracteres.`
    if (formulario.razon_social.trim().length > RAZON_SOCIAL_MAX)
      nuevosErrores.razon_social = `La razón social no puede superar ${RAZON_SOCIAL_MAX} caracteres.`
    if (formulario.telefono.trim().length > TELEFONO_MAX)
      nuevosErrores.telefono = `El teléfono no puede superar ${TELEFONO_MAX} caracteres.`
    if (formulario.direccion.trim().length > DIRECCION_MAX)
      nuevosErrores.direccion = `La dirección no puede superar ${DIRECCION_MAX} caracteres.`
    if (formulario.correo.trim().length > CORREO_MAX)
      nuevosErrores.correo = `El correo no puede superar ${CORREO_MAX} caracteres.`
    else if (formulario.correo.trim() && !correoValido(formulario.correo.trim()))
      nuevosErrores.correo = 'El correo electrónico no tiene un formato válido.'

    const limiteTexto = formulario.limite_credito.trim()
    if (puedeLimite && limiteTexto !== '') {
      const n = Number(limiteTexto)
      if (!Number.isFinite(n) || n < 0) {
        nuevosErrores.limite_credito = 'El límite de crédito debe ser un número mayor o igual a 0.'
      }
    }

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
      const plazoTexto = formulario.dias_credito.trim()
      const base = {
        nombre: formulario.nombre.trim(),
        documento: formulario.documento.trim() || null,
      }
      // PRC-01: solo quien tiene CLIENTES_LIMITE_CREDITO envia el limite.
      if (puedeLimite) {
        base.limite_credito = Number(formulario.limite_credito.trim() || 0)
      }

      let payload
      if (editando) {
        payload = {
          ...base,
          tipo_documento: formulario.tipo_documento,
          complemento: formulario.complemento.trim(),
          razon_social: formulario.razon_social.trim(),
          telefono: formulario.telefono.trim(),
          direccion: formulario.direccion.trim(),
          correo: formulario.correo.trim(),
        }
        if (plazoTexto !== '') payload.dias_credito = Number(plazoTexto)
      } else {
        payload = { ...base }
        if (formulario.tipo_documento) payload.tipo_documento = formulario.tipo_documento
        if (formulario.complemento.trim()) payload.complemento = formulario.complemento.trim()
        if (formulario.razon_social.trim()) payload.razon_social = formulario.razon_social.trim()
        if (formulario.telefono.trim()) payload.telefono = formulario.telefono.trim()
        if (formulario.direccion.trim()) payload.direccion = formulario.direccion.trim()
        if (formulario.correo.trim()) payload.correo = formulario.correo.trim()
        if (plazoTexto !== '') payload.dias_credito = Number(plazoTexto)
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

  async function habilitar(cliente) {
    const ok = window.confirm(
      `¿Habilitar a «${cliente.nombre}»? Podrá volver a usarse en ventas nuevas.`,
    )
    if (!ok) return
    setAccionId(cliente.id_cliente)
    setErrorAccion('')
    setMensaje('')
    try {
      await habilitarCliente(cliente.id_cliente)
      setMensaje(`El cliente ${cliente.nombre} se habilitó correctamente.`)
      recargar()
    } catch (err) {
      setErrorAccion(err?.message || 'No se pudo habilitar el cliente.')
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
                  <th scope="col">Tipo</th>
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
                      <td>
                        {c.documento
                          ? `${c.documento}${c.complemento ? ` - ${c.complemento}` : ''}`
                          : '—'}
                      </td>
                      <td>{c.tipo_documento || '—'}</td>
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
                            ) : (
                              <button
                                type="button"
                                className="btn btn-outline btn-small"
                                onClick={() => habilitar(c)}
                                disabled={ocupado}
                              >
                                {accionId === c.id_cliente ? 'Procesando...' : 'Habilitar'}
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

      {!error && total > 0 && (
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
                    <label htmlFor="cli-documento">Documento (opcional)</label>
                    <input
                      id="cli-documento"
                      name="documento"
                      type="text"
                      maxLength={DOCUMENTO_MAX}
                      value={formulario.documento}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.documento && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.documento}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-tipo">Tipo de documento</label>
                    <select
                      id="cli-tipo"
                      name="tipo_documento"
                      value={formulario.tipo_documento}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    >
                      {TIPOS_DOCUMENTO.map((tipo) => (
                        <option key={tipo.valor || 'sin-tipo'} value={tipo.valor}>
                          {tipo.etiqueta}
                        </option>
                      ))}
                    </select>
                    {errores.tipo_documento && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.tipo_documento}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-complemento">Complemento</label>
                    <input
                      id="cli-complemento"
                      name="complemento"
                      type="text"
                      maxLength={COMPLEMENTO_MAX}
                      value={formulario.complemento}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    <small className="field-help">Ej.: 1A, 2B.</small>
                    {errores.complemento && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.complemento}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-razon">Razón social</label>
                    <input
                      id="cli-razon"
                      name="razon_social"
                      type="text"
                      maxLength={RAZON_SOCIAL_MAX}
                      value={formulario.razon_social}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    {errores.razon_social && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.razon_social}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-telefono">Teléfono</label>
                    <input
                      id="cli-telefono"
                      name="telefono"
                      type="tel"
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
                    <label htmlFor="cli-correo">Correo electrónico</label>
                    <input
                      id="cli-correo"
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
                    <label htmlFor="cli-direccion">Dirección</label>
                    <input
                      id="cli-direccion"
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
                    <label htmlFor="cli-limite">Límite de crédito</label>
                    <input
                      id="cli-limite"
                      name="limite_credito"
                      type="number"
                      min={0}
                      step={0.01}
                      value={formulario.limite_credito}
                      onChange={cambiarCampo}
                      disabled={guardando || !puedeLimite}
                    />
                    <small className="field-help">
                      {puedeLimite
                        ? 'Valor en BOB. Vacío = 0.'
                        : 'Solo Administradora puede cambiar el límite de crédito.'}
                    </small>
                    {errores.limite_credito && (
                      <span className="field-help" role="alert" style={{ color: 'red' }}>
                        {errores.limite_credito}
                      </span>
                    )}
                  </div>

                  <div className="form-group">
                    <label htmlFor="cli-plazo">Plazo de pago (días)</label>
                    <input
                      id="cli-plazo"
                      name="dias_credito"
                      type="number"
                      min={0}
                      max={365}
                      step={1}
                      value={formulario.dias_credito}
                      onChange={cambiarCampo}
                      disabled={guardando}
                    />
                    <small className="field-help">0 = Contado. Vacío = sin plazo.</small>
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
                  <dt>Documento</dt>
                  <dd>
                    {seleccionado.documento ? (
                      <>
                        {seleccionado.tipo_documento ? `${seleccionado.tipo_documento} ` : ''}
                        {seleccionado.documento}
                        {seleccionado.complemento ? ` - ${seleccionado.complemento}` : ''}
                      </>
                    ) : (
                      'Sin documento'
                    )}
                  </dd>
                  <dt>Razón social</dt>
                  <dd>{seleccionado.razon_social || '—'}</dd>
                  <dt>Teléfono</dt>
                  <dd>{seleccionado.telefono || '—'}</dd>
                  <dt>Correo</dt>
                  <dd>{seleccionado.correo || '—'}</dd>
                  <dt>Dirección</dt>
                  <dd>{seleccionado.direccion || '—'}</dd>
                  <dt>Límite de crédito</dt>
                  <dd className="pc-num">{formatoMoneda.format(Number(seleccionado.limite_credito || 0))}</dd>
                  <dt>Plazo de pago</dt>
                  <dd>{formatearPlazo(seleccionado.dias_credito)}</dd>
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
