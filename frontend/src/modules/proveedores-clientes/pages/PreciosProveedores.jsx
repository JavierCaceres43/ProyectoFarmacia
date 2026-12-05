import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  buscarProductosPrecio,
  listarPreciosProveedor,
  listarTodosProveedores,
  registrarPrecioProveedor,
} from '../services/proveedoresClientesService.js'
import '../proveedores-clientes.css'

const TAMANO_PAGINA = 20
const COSTO_MAX = 99999999.9999

const formatoMoneda = new Intl.NumberFormat('es-BO', {
  style: 'currency',
  currency: 'BOB',
})

const formatoFecha = new Intl.DateTimeFormat('es-BO', {
  day: '2-digit',
  month: '2-digit',
  year: 'numeric',
})

function formatearFecha(valor) {
  if (!valor) return '—'
  const fecha = new Date(valor)
  if (Number.isNaN(fecha.getTime())) return '—'
  return formatoFecha.format(fecha)
}

function esMejor(valor) {
  return valor === true || valor === 1
}

const FORMULARIO_VACIO = {
  id_producto: '',
  id_proveedor: '',
  ultimo_costo: '',
}

export default function PreciosProveedores() {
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

  const [mensaje, setMensaje] = useState('')
  const [errorAccion, setErrorAccion] = useState('')

  const [modal, setModal] = useState(false)
  const [formulario, setFormulario] = useState(FORMULARIO_VACIO)
  const [errores, setErrores] = useState({})
  const [errorModal, setErrorModal] = useState('')
  const [guardando, setGuardando] = useState(false)

  const [productos, setProductos] = useState([])
  const [cargandoProductos, setCargandoProductos] = useState(false)
  const [busquedaProducto, setBusquedaProducto] = useState('')

  const [proveedores, setProveedores] = useState([])
  const [cargandoProveedores, setCargandoProveedores] = useState(false)

  const modalRef = useRef(null)
  const focoAnterior = useRef(null)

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
    listarPreciosProveedor({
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
        setError(err?.message || 'No se pudieron cargar los precios.')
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

  // Busqueda de productos dentro del modal
  useEffect(() => {
    if (!modal) return undefined
    let activo = true
    setCargandoProductos(true)
    const timer = setTimeout(() => {
      buscarProductosPrecio({ texto: busquedaProducto.trim() || undefined, tamano: 50 })
        .then((data) => {
          if (!activo) return
          const lista = Array.isArray(data?.items) ? data.items : []
          setProductos(lista)
          setFormulario((actual) => {
            if (!actual.id_producto) return actual
            const sigue = lista.some((p) => String(p.id_producto) === String(actual.id_producto))
            return sigue ? actual : { ...actual, id_producto: '' }
          })
        })
        .catch((err) => {
          if (!activo) return
          setProductos([])
          setErrorModal(err?.message || 'No se pudieron cargar los productos.')
        })
        .finally(() => {
          if (!activo) return
          setCargandoProductos(false)
        })
    }, 400)
    return () => {
      activo = false
      clearTimeout(timer)
    }
  }, [modal, busquedaProducto])

  useEffect(() => {
    if (!modal) return undefined
    let activo = true
    setCargandoProveedores(true)
    listarTodosProveedores()
      .then((lista) => {
        if (!activo) return
        setProveedores(Array.isArray(lista) ? lista : [])
      })
      .catch((err) => {
        if (!activo) return
        setProveedores([])
        setErrorModal(err?.message || 'No se pudieron cargar los proveedores.')
      })
      .finally(() => {
        if (!activo) return
        setCargandoProveedores(false)
      })
    return () => {
      activo = false
    }
  }, [modal])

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
    setModal(false)
    setFormulario(FORMULARIO_VACIO)
    setErrores({})
    setErrorModal('')
    setBusquedaProducto('')
  }

  function abrirModal() {
    focoAnterior.current = document.activeElement
    setFormulario(FORMULARIO_VACIO)
    setErrores({})
    setErrorModal('')
    setBusquedaProducto('')
    setModal(true)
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

  function validarFormulario() {
    const nuevos = {}
    if (!formulario.id_producto) nuevos.id_producto = 'Seleccione un producto.'
    if (!formulario.id_proveedor) nuevos.id_proveedor = 'Seleccione un proveedor.'
    const costoTexto = formulario.ultimo_costo.trim()
    if (costoTexto === '') {
      nuevos.ultimo_costo = 'El costo es obligatorio.'
    } else {
      const numero = Number(costoTexto)
      if (!Number.isFinite(numero) || numero < 0) {
        nuevos.ultimo_costo = 'El costo debe ser un número mayor o igual a 0.'
      } else if (numero > COSTO_MAX) {
        nuevos.ultimo_costo = 'El costo está fuera del rango permitido.'
      }
    }
    return nuevos
  }

  async function guardar(event) {
    if (event) event.preventDefault()
    if (guardando) return

    const nuevos = validarFormulario()
    if (Object.keys(nuevos).length > 0) {
      setErrores(nuevos)
      return
    }
    setErrores({})
    setErrorModal('')
    setGuardando(true)

    try {
      await registrarPrecioProveedor({
        id_producto: Number(formulario.id_producto),
        id_proveedor: Number(formulario.id_proveedor),
        ultimo_costo: Number(formulario.ultimo_costo.trim()),
      })
      setModal(false)
      setFormulario(FORMULARIO_VACIO)
      setMensaje('Precio guardado correctamente.')
      setErrorAccion('')
      setPrimeraCarga(false)
      setRecargaToken((t) => t + 1)
    } catch (err) {
      setErrorModal(err?.message || 'No se pudo guardar el precio.')
    } finally {
      setGuardando(false)
    }
  }

  function recargar() {
    setPrimeraCarga(false)
    setRecargaToken((t) => t + 1)
  }

  const ocupado = guardando
  const totalPaginas = Math.max(1, Math.ceil(total / tamano))
  const desde = total === 0 ? 0 : (pagina - 1) * tamano + 1
  const hasta = Math.min(pagina * tamano, total)

  if (cargando) {
    return (
      <div className="module-page">
        <div className="loading-state" role="status">Cargando precios por proveedor...</div>
      </div>
    )
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Proveedores y clientes</p>
          <h1>Precios por proveedor</h1>
          <p className="module-subtitle">
            Compara el último costo de cada producto entre proveedores.
          </p>
        </div>
        {puedeGestionar && (
          <button type="button" className="btn btn-primary" onClick={abrirModal} disabled={ocupado}>
            Registrar precio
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
            <label htmlFor="busqueda-precio">Buscar</label>
            <input
              id="busqueda-precio"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Producto, marca o presentación"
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
              Mostrar productos deshabilitados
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
        <div className="empty-state">No hay precios registrados con esos filtros</div>
      )}

      {!error && items.length > 0 && (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Precios por proveedor</caption>
              <thead>
                <tr>
                  <th scope="col">Producto</th>
                  <th scope="col">Marca</th>
                  <th scope="col">Proveedor</th>
                  <th scope="col" className="pc-num">Último costo</th>
                  <th scope="col">Fecha</th>
                  <th scope="col">Comparación</th>
                </tr>
              </thead>
              <tbody>
                {items.map((fila) => {
                  const mejor = esMejor(fila.es_mejor)
                  return (
                    <tr key={`${fila.id_producto}-${fila.id_proveedor}`}>
                      <td>{fila.producto}</td>
                      <td>{fila.marca || '—'}</td>
                      <td>{fila.proveedor}</td>
                      <td className={`pc-num${mejor ? ' pc-saldo-alto' : ''}`}>
                        {formatoMoneda.format(Number(fila.ultimo_costo || 0))}
                      </td>
                      <td>{formatearFecha(fila.fecha)}</td>
                      <td>
                        {mejor ? (
                          <span className="badge badge-success">Mejor precio</span>
                        ) : (
                          <span className="field-help">
                            Mejor: {formatoMoneda.format(Number(fila.mejor_costo || 0))}
                          </span>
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
            aria-labelledby="precio-modal-titulo"
            aria-describedby="precio-modal-descripcion"
          >
            <div className="modal-header">
              <div>
                <h2 id="precio-modal-titulo">Registrar o actualizar precio</h2>
                <p id="precio-modal-descripcion">
                  Si el producto ya tiene precio con ese proveedor, se actualiza el último costo.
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

            <form onSubmit={guardar}>
              {errorModal && (
                <div className="alert alert-error" role="alert" aria-live="assertive">
                  {errorModal}
                </div>
              )}

              <div className="form-grid">
                <div className="form-group">
                  <label htmlFor="precio-buscar-producto">Buscar producto</label>
                  <input
                    id="precio-buscar-producto"
                    type="text"
                    value={busquedaProducto}
                    onChange={(e) => setBusquedaProducto(e.target.value)}
                    placeholder="Nombre, marca o presentación"
                    disabled={guardando}
                  />
                </div>

                <div className="form-group">
                  <label htmlFor="precio-producto">Producto *</label>
                  <select
                    id="precio-producto"
                    name="id_producto"
                    value={formulario.id_producto}
                    onChange={cambiarCampo}
                    disabled={guardando || cargandoProductos}
                    required
                  >
                    <option value="">
                      {cargandoProductos ? 'Cargando productos...' : 'Seleccione un producto'}
                    </option>
                    {productos.map((p) => (
                      <option key={p.id_producto} value={p.id_producto}>
                        {`${p.nombre}${p.marca ? ` — ${p.marca}` : ''}${p.presentacion ? ` (${p.presentacion})` : ''}`}
                      </option>
                    ))}
                  </select>
                  {errores.id_producto && (
                    <span className="field-help" role="alert" style={{ color: 'red' }}>
                      {errores.id_producto}
                    </span>
                  )}
                </div>

                <div className="form-group">
                  <label htmlFor="precio-proveedor">Proveedor *</label>
                  <select
                    id="precio-proveedor"
                    name="id_proveedor"
                    value={formulario.id_proveedor}
                    onChange={cambiarCampo}
                    disabled={guardando || cargandoProveedores}
                    required
                  >
                    <option value="">
                      {cargandoProveedores ? 'Cargando proveedores...' : 'Seleccione un proveedor'}
                    </option>
                    {proveedores.map((p) => (
                      <option key={p.id_proveedor} value={p.id_proveedor}>
                        {p.nombre}
                      </option>
                    ))}
                  </select>
                  {errores.id_proveedor && (
                    <span className="field-help" role="alert" style={{ color: 'red' }}>
                      {errores.id_proveedor}
                    </span>
                  )}
                </div>

                <div className="form-group">
                  <label htmlFor="precio-costo">Último costo (Bs) *</label>
                  <input
                    id="precio-costo"
                    name="ultimo_costo"
                    type="number"
                    min={0}
                    step="0.0001"
                    max={COSTO_MAX}
                    value={formulario.ultimo_costo}
                    onChange={cambiarCampo}
                    disabled={guardando}
                    required
                  />
                  {errores.ultimo_costo && (
                    <span className="field-help" role="alert" style={{ color: 'red' }}>
                      {errores.ultimo_costo}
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
          </section>
        </div>
      )}
    </div>
  )
}
