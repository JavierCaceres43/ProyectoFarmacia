import { useEffect, useState } from 'react'
import { listarFiltrosHistorial, listarHistorial } from '../services/administracionService.js'

const FILTROS_VACIOS = { desde: '', hasta: '', id_usuario: '', modulo: '' }
const formatoFecha = new Intl.DateTimeFormat('es', {
  dateStyle: 'medium',
  timeStyle: 'medium',
})

function formatearFecha(valor) {
  if (!valor) return '—'
  const fecha = new Date(valor)
  return Number.isNaN(fecha.getTime()) ? String(valor) : formatoFecha.format(fecha)
}

function fechaIso(valor) {
  if (!valor) return ''
  const fecha = new Date(valor)
  return Number.isNaN(fecha.getTime()) ? valor : fecha.toISOString()
}

export default function Historial() {
  const [filtros, setFiltros] = useState(FILTROS_VACIOS)
  const [filtrosAplicados, setFiltrosAplicados] = useState(FILTROS_VACIOS)
  const [opciones, setOpciones] = useState([])
  const [registros, setRegistros] = useState([])
  const [cargandoRegistros, setCargandoRegistros] = useState(true)
  const [cargandoOpciones, setCargandoOpciones] = useState(true)
  const [errorRegistros, setErrorRegistros] = useState('')
  const [errorOpciones, setErrorOpciones] = useState('')
  const [recargaRegistros, setRecargaRegistros] = useState(0)
  const [recargaOpciones, setRecargaOpciones] = useState(0)

  useEffect(() => {
    let activo = true
    listarFiltrosHistorial()
      .then((datos) => {
        if (activo) setOpciones(Array.isArray(datos) ? datos : [])
      })
      .catch((err) => {
        if (activo) setErrorOpciones(err.message || 'No se pudieron cargar los filtros.')
      })
      .finally(() => {
        if (activo) setCargandoOpciones(false)
      })
    return () => { activo = false }
  }, [recargaOpciones])

  useEffect(() => {
    let activo = true
    listarHistorial(filtrosAplicados)
      .then((datos) => {
        if (activo) setRegistros(Array.isArray(datos) ? datos : [])
      })
      .catch((err) => {
        if (activo) setErrorRegistros(err.message || 'No se pudo consultar el historial.')
      })
      .finally(() => {
        if (activo) setCargandoRegistros(false)
      })
    return () => { activo = false }
  }, [filtrosAplicados, recargaRegistros])

  const cambiarFiltro = (event) => {
    const { name, value } = event.target
    setFiltros((actual) => ({ ...actual, [name]: value }))
  }

  const consultar = (event) => {
    event.preventDefault()
    setCargandoRegistros(true)
    setErrorRegistros('')
    setFiltrosAplicados({
      ...filtros,
      desde: fechaIso(filtros.desde),
      hasta: fechaIso(filtros.hasta),
    })
    setRecargaRegistros((valor) => valor + 1)
  }

  const limpiar = () => {
    setCargandoRegistros(true)
    setErrorRegistros('')
    setFiltros(FILTROS_VACIOS)
    setFiltrosAplicados(FILTROS_VACIOS)
    setRecargaRegistros((valor) => valor + 1)
  }

  const filtrosUsuario = opciones.filter((opcion) => opcion.tipo === 'usuario')
  const filtrosModulo = opciones.filter((opcion) => opcion.tipo === 'modulo')

  return (
    <div className="module-page administracion-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Administración</p>
          <h1>Historial de actividad</h1>
          <p className="module-subtitle">Consulte las acciones registradas en el sistema.</p>
        </div>
      </div>

      <form className="card form-card history-filters" onSubmit={consultar}>
        <div className="form-grid">
          <div className="form-group">
            <label htmlFor="historial-desde">Desde</label>
            <input id="historial-desde" name="desde" type="datetime-local" value={filtros.desde} onChange={cambiarFiltro} />
          </div>
          <div className="form-group">
            <label htmlFor="historial-hasta">Hasta</label>
            <input id="historial-hasta" name="hasta" type="datetime-local" value={filtros.hasta} onChange={cambiarFiltro} aria-describedby="historial-hasta-ayuda" />
            <small className="field-help" id="historial-hasta-ayuda">La fecha final es exclusiva.</small>
          </div>
          <div className="form-group">
            <label htmlFor="historial-usuario">Usuario</label>
            <select id="historial-usuario" name="id_usuario" value={filtros.id_usuario} onChange={cambiarFiltro} disabled={cargandoOpciones || Boolean(errorOpciones)}>
              <option value="">Todos los usuarios</option>
              {filtrosUsuario.map((opcion) => (
                <option key={opcion.id_usuario} value={opcion.id_usuario}>{opcion.valor}</option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="historial-modulo">Módulo</label>
            <select id="historial-modulo" name="modulo" value={filtros.modulo} onChange={cambiarFiltro} disabled={cargandoOpciones || Boolean(errorOpciones)}>
              <option value="">Todos los módulos</option>
              {filtrosModulo.map((opcion) => <option key={opcion.modulo} value={opcion.modulo}>{opcion.valor}</option>)}
            </select>
          </div>
        </div>
        <div className="toolbar history-filter-actions">
          <div className="toolbar-group">
            <button type="submit" className="btn btn-primary" disabled={cargandoRegistros}>Consultar</button>
            <button type="button" className="btn btn-outline" onClick={limpiar} disabled={cargandoRegistros}>Limpiar</button>
          </div>
          {cargandoOpciones && <small className="field-help" role="status">Cargando filtros...</small>}
        </div>
        {errorOpciones && (
          <div className="alert alert-error" role="alert">
            <p>No se pudieron cargar las opciones de filtro: {errorOpciones}</p>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => {
                setCargandoOpciones(true)
                setErrorOpciones('')
                setRecargaOpciones((valor) => valor + 1)
              }}
            >
              Reintentar filtros
            </button>
          </div>
        )}
      </form>

      {cargandoRegistros ? (
        <div className="loading-state" role="status">Cargando registros...</div>
      ) : errorRegistros ? (
        <div className="alert alert-error" role="alert">
          <p>{errorRegistros}</p>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => {
              setCargandoRegistros(true)
              setErrorRegistros('')
              setRecargaRegistros((valor) => valor + 1)
            }}
          >
            Reintentar
          </button>
        </div>
      ) : registros.length === 0 ? (
        <div className="empty-state">No hay registros para los filtros seleccionados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Registros del historial de actividad</caption>
              <thead>
                <tr>
                  <th scope="col">Fecha y hora</th>
                  <th scope="col">Usuario</th>
                  <th scope="col">Módulo</th>
                  <th scope="col">Acción</th>
                  <th scope="col">Referencia</th>
                </tr>
              </thead>
              <tbody>
                {registros.map((registro) => (
                  <tr key={registro.id_historial}>
                    <td className="date-cell">{formatearFecha(registro.fecha_hora)}</td>
                    <td>{registro.usuario || '—'}</td>
                    <td><span className="badge badge-warning">{registro.modulo || 'Sin módulo'}</span></td>
                    <td>{registro.accion || '—'}</td>
                    <td>{registro.referencia || '—'}</td>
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
