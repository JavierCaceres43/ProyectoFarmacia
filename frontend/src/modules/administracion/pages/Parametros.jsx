import { useEffect, useState } from 'react'
import { actualizarParametro, listarParametros } from '../services/administracionService.js'

export default function Parametros() {
  const [parametros, setParametros] = useState([])
  const [valores, setValores] = useState({})
  const [errores, setErrores] = useState({})
  const [exitos, setExitos] = useState({})
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [guardando, setGuardando] = useState('')
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    listarParametros()
      .then((datos) => {
        if (!activo) return
        const lista = Array.isArray(datos) ? datos : []
        setParametros(lista)
        setValores(Object.fromEntries(lista.map((parametro) => [parametro.clave, parametro.valor ?? ''])))
        setErrores({})
        setExitos({})
      })
      .catch((err) => {
        if (activo) setError(err.message || 'No se pudieron cargar los parámetros.')
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => { activo = false }
  }, [recarga])

  const cambiarValor = (event, clave) => {
    const { value } = event.target
    setValores((actual) => ({ ...actual, [clave]: value }))
    setErrores((actual) => ({ ...actual, [clave]: '' }))
    setExitos((actual) => ({ ...actual, [clave]: '' }))
  }

  const guardarFila = async (event, parametro) => {
    event.preventDefault()
    setGuardando(parametro.clave)
    setErrores((actual) => ({ ...actual, [parametro.clave]: '' }))
    setExitos((actual) => ({ ...actual, [parametro.clave]: '' }))
    try {
      const actualizado = await actualizarParametro(parametro.clave, valores[parametro.clave] ?? '')
      if (actualizado?.valor !== undefined) {
        setValores((actual) => ({ ...actual, [parametro.clave]: actualizado.valor }))
      }
      setExitos((actual) => ({ ...actual, [parametro.clave]: 'Guardado.' }))
    } catch (err) {
      setErrores((actual) => ({
        ...actual,
        [parametro.clave]: err.message || 'No se pudo guardar el parámetro.',
      }))
    } finally {
      setGuardando('')
    }
  }

  const describirRango = (parametro) => {
    if (parametro.valor_min == null && parametro.valor_max == null) return '—'
    const minimo = parametro.valor_min ?? 'Sin mínimo'
    const maximo = parametro.valor_max ?? 'Sin máximo'
    return `${minimo} a ${maximo}${parametro.unidad ? ` ${parametro.unidad}` : ''}`
  }

  return (
    <div className="module-page administracion-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Administración</p>
          <h1>Parámetros</h1>
          <p className="module-subtitle">Edite los valores configurables del sistema.</p>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando parámetros...</div>
      ) : error ? (
        <div className="alert alert-error" role="alert">
          <p>{error}</p>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => {
              setCargando(true)
              setError('')
              setRecarga((valor) => valor + 1)
            }}
          >
            Reintentar
          </button>
        </div>
      ) : parametros.length === 0 ? (
        <div className="empty-state">No hay parámetros registrados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table parameters-table">
              <caption className="module-sr-only">Parámetros configurables del sistema</caption>
              <thead>
                <tr>
                  <th scope="col">Clave</th>
                  <th scope="col">Descripción</th>
                  <th scope="col">Valor</th>
                  <th scope="col">Tipo / unidad</th>
                  <th scope="col">Rango</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {parametros.map((parametro, indice) => {
                  const idFormulario = `parametro-form-${indice}`
                  const idValor = `parametro-valor-${indice}`
                  return (
                    <tr key={parametro.clave}>
                      <td><code className="parameter-key">{parametro.clave}</code></td>
                      <td>{parametro.descripcion || 'Sin descripción'}</td>
                      <td>
                        <form id={idFormulario} onSubmit={(event) => guardarFila(event, parametro)}>
                          <label className="module-sr-only" htmlFor={idValor}>Valor de {parametro.clave}</label>
                          <input
                            id={idValor}
                            className="parameter-input"
                            type="text"
                            value={valores[parametro.clave] ?? ''}
                            onChange={(event) => cambiarValor(event, parametro.clave)}
                            maxLength={200}
                            required
                          />
                        </form>
                      </td>
                      <td>
                        <div className="parameter-meta">
                          {parametro.tipo && <span className="badge badge-warning">{parametro.tipo}</span>}
                          {parametro.unidad && <small>{parametro.unidad}</small>}
                          {!parametro.tipo && !parametro.unidad && '—'}
                        </div>
                      </td>
                      <td>{describirRango(parametro)}</td>
                      <td>
                        <div className="parameter-row-actions">
                          <button
                            type="submit"
                            form={idFormulario}
                            className="btn btn-primary"
                            disabled={Boolean(guardando)}
                          >
                            {guardando === parametro.clave ? 'Guardando...' : 'Guardar'}
                          </button>
                          {exitos[parametro.clave] && <small className="row-success" role="status">{exitos[parametro.clave]}</small>}
                          {errores[parametro.clave] && <small className="row-error" role="alert">{errores[parametro.clave]}</small>}
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
