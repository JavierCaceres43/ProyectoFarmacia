import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { listarProveedores } from '../../proveedores-clientes/services/proveedoresClientesService.js'
import { listarCompras } from '../services/comprasService.js'
import { claseEstado, ESTADOS_COMPRA, formatearFecha, formatoMoneda, numero } from '../utils.js'
import '../compras.css'

const MODOS = {
  todas: {
    kicker: 'Compras y gastos',
    titulo: 'Consultar compras',
    subtitulo: 'Historial de compras registradas, con su estado y saldo por pagar.',
    estadoInicial: '',
    accion: null,
  },
  costos: {
    kicker: 'Compras y gastos',
    titulo: 'Costos adicionales',
    subtitulo: 'Compras registradas a las que se les puede sumar flete, encomienda u otros costos.',
    estadoInicial: 'Registrada',
    accion: { etiqueta: 'Costos', hash: 'costos' },
  },
  recepcion: {
    kicker: 'Compras y gastos',
    titulo: 'Recepción de mercadería',
    subtitulo: 'Compras pendientes de recibir. Al confirmar la recepción se crean los lotes.',
    estadoInicial: '',
    accion: { etiqueta: 'Recibir', hash: 'recepcion' },
  },
  pagos: {
    kicker: 'Compras y gastos',
    titulo: 'Pagos a proveedor',
    subtitulo: 'Compras con saldo pendiente. Registre pagos parciales o totales.',
    estadoInicial: '',
    accion: { etiqueta: 'Pagar', hash: 'pagos' },
  },
  devolucion: {
    kicker: 'Compras y gastos',
    titulo: 'Devolución a proveedor',
    subtitulo: 'Compras recibidas desde las que se puede devolver mercadería por lote.',
    estadoInicial: '',
    accion: { etiqueta: 'Devolver', hash: 'devolucion' },
  },
}

function aplicarFiltroModo(modo, filas) {
  if (modo === 'pagos') return filas.filter((fila) => numero(fila.saldo_por_pagar) > 0.009)
  if (modo === 'recepcion') return filas.filter((fila) => ['Registrada', 'Recibida parcial'].includes(fila.estado))
  if (modo === 'devolucion') return filas.filter((fila) => ['Recibida', 'Recibida parcial'].includes(fila.estado))
  return filas
}

export default function ConsultarCompras({ modo = 'todas' }) {
  const config = MODOS[modo] || MODOS.todas
  const navigate = useNavigate()
  const { tienePermiso } = useAuth()
  const puedeRegistrar = tienePermiso('COMPRAS_REGISTRAR')

  const [filtros, setFiltros] = useState({
    idProveedor: '',
    desde: '',
    hasta: '',
    estado: config.estadoInicial,
  })
  const [aplicados, setAplicados] = useState({
    idProveedor: '',
    desde: '',
    hasta: '',
    estado: config.estadoInicial,
  })
  const [proveedores, setProveedores] = useState([])
  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    listarProveedores({ pagina: 1, tamano: 100 })
      .then((data) => {
        if (activo) setProveedores(Array.isArray(data?.items) ? data.items : [])
      })
      .catch(() => {
        if (activo) setProveedores([])
      })
    return () => {
      activo = false
    }
  }, [])

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarCompras(aplicados)
      .then((data) => {
        if (!activo) return
        const filas = Array.isArray(data) ? data : []
        setItems(aplicarFiltroModo(modo, filas))
      })
      .catch((err) => {
        if (!activo) return
        setItems([])
        setError(err?.message || 'No se pudieron cargar las compras.')
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => {
      activo = false
    }
  }, [aplicados, modo])

  function cambiarCampo(event) {
    const { name, value } = event.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  function buscar(event) {
    event.preventDefault()
    setAplicados({ ...filtros })
  }

  function limpiar() {
    const vacio = { idProveedor: '', desde: '', hasta: '', estado: config.estadoInicial }
    setFiltros(vacio)
    setAplicados(vacio)
  }

  function abrirDetalle(id, hash) {
    navigate(`/dashboard/compras/${id}${hash ? `#${hash}` : ''}`)
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">{config.kicker}</p>
          <h1>{config.titulo}</h1>
          <p className="module-subtitle">{config.subtitulo}</p>
        </div>
        {puedeRegistrar && (
          <button
            type="button"
            className="btn btn-primary"
            onClick={() => navigate('/dashboard/compras/registrar')}
          >
            Nueva compra
          </button>
        )}
      </div>

      <form className="toolbar" onSubmit={buscar}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="filtro-proveedor">Proveedor</label>
            <select
              id="filtro-proveedor"
              name="idProveedor"
              value={filtros.idProveedor}
              onChange={cambiarCampo}
            >
              <option value="">Todos</option>
              {proveedores.map((proveedor) => (
                <option key={proveedor.id_proveedor} value={proveedor.id_proveedor}>
                  {proveedor.nombre}
                </option>
              ))}
            </select>
          </div>

          <div className="form-group">
            <label htmlFor="filtro-desde">Desde</label>
            <input id="filtro-desde" type="date" name="desde" value={filtros.desde} onChange={cambiarCampo} />
          </div>

          <div className="form-group">
            <label htmlFor="filtro-hasta">Hasta</label>
            <input id="filtro-hasta" type="date" name="hasta" value={filtros.hasta} onChange={cambiarCampo} />
          </div>

          <div className="form-group">
            <label htmlFor="filtro-estado">Estado</label>
            <select id="filtro-estado" name="estado" value={filtros.estado} onChange={cambiarCampo}>
              <option value="">Todos</option>
              {ESTADOS_COMPRA.map((estado) => (
                <option key={estado} value={estado}>
                  {estado}
                </option>
              ))}
            </select>
          </div>

          <button type="submit" className="btn btn-primary" disabled={cargando}>
            Buscar
          </button>
          <button type="button" className="btn btn-outline" onClick={limpiar} disabled={cargando}>
            Limpiar
          </button>
        </div>
      </form>

      {error && (
        <div className="alert alert-error" role="alert">
          {error}
        </div>
      )}

      {cargando ? (
        <div className="loading-state" role="status">Cargando compras...</div>
      ) : items.length === 0 ? (
        <div className="empty-state">No hay compras con esos filtros.</div>
      ) : (
        <div className="card table-card">
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Compras registradas</caption>
              <thead>
                <tr>
                  <th scope="col">N.º</th>
                  <th scope="col">Fecha</th>
                  <th scope="col">Proveedor</th>
                  <th scope="col">Documento</th>
                  <th scope="col">Condición</th>
                  <th scope="col" className="compras-num">Total</th>
                  <th scope="col" className="compras-num">Saldo</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {items.map((compra) => (
                  <tr key={compra.id_compra}>
                    <td>{compra.id_compra}</td>
                    <td>{formatearFecha(compra.fecha)}</td>
                    <td>{compra.proveedor}</td>
                    <td>{compra.documento_ref}</td>
                    <td>{compra.condicion_pago}</td>
                    <td className="compras-num">{formatoMoneda.format(numero(compra.total))}</td>
                    <td className={`compras-num ${numero(compra.saldo_por_pagar) > 0 ? 'compras-saldo' : ''}`}>
                      {formatoMoneda.format(numero(compra.saldo_por_pagar))}
                    </td>
                    <td>
                      <span className={claseEstado(compra.estado)}>{compra.estado}</span>
                    </td>
                    <td className="cell-actions">
                      <button
                        type="button"
                        className="btn btn-outline btn-small"
                        onClick={() => abrirDetalle(compra.id_compra)}
                      >
                        Ver
                      </button>
                      {config.accion && compra.estado !== 'Anulada' && (
                        <button
                          type="button"
                          className="btn btn-outline btn-small"
                          onClick={() => abrirDetalle(compra.id_compra, config.accion.hash)}
                        >
                          {config.accion.etiqueta}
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
    </div>
  )
}
