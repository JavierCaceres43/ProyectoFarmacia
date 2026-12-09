import { Fragment, useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { BASES_CON_CUENTA_MEDIO, BASES_POR_OPERACION, OPERACIONES_MODELO } from '../constantes.js'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { Aviso, Campo, Encabezado, Estado, Modal, Panel, Vacio } from '../components/Ui.jsx'

function lineaVacia(operacion) {
  return { id_cuenta: '', lado: 'D', base: BASES_POR_OPERACION[operacion][0] }
}

function normalizar(texto) {
  return String(texto ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
}

export default function ModelosContables() {
  const { tienePermiso } = useAuth()
  const puedeGestionar = tienePermiso('CONTABILIDAD_GESTIONAR')

  const [modelos, setModelos] = useState([])
  const [operacionFiltro, setOperacionFiltro] = useState('')
  const [busqueda, setBusqueda] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [formulario, setFormulario] = useState(null)
  const [cuentas, setCuentas] = useState([])
  const [guardando, setGuardando] = useState(false)

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.listarModelos({ tipo_operacion: operacionFiltro })
      setModelos(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar los modelos contables.')
      setModelos([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [operacionFiltro])

  async function abrirFormulario() {
    setError('')
    setAviso('')
    try {
      const datos = await contabilidadApi.listarCuentas({ solo_activas: 1 })
      setCuentas(Array.isArray(datos) ? datos : [])
    } catch {
      setCuentas([])
    }
    setFormulario({
      tipo_operacion: operacionFiltro || 'Venta',
      lineas: [lineaVacia(operacionFiltro || 'Venta'), { ...lineaVacia(operacionFiltro || 'Venta'), lado: 'H' }],
    })
  }

  function cambiarOperacion(tipo) {
    const base = BASES_POR_OPERACION[tipo][0]
    setFormulario({
      tipo_operacion: tipo,
      lineas: [
        { id_cuenta: '', lado: 'D', base },
        { id_cuenta: '', lado: 'H', base },
      ],
    })
  }

  function cambiarLinea(indice, cambios) {
    setFormulario((actual) => ({
      ...actual,
      lineas: actual.lineas.map((linea, i) => (i === indice ? { ...linea, ...cambios } : linea)),
    }))
  }

  async function guardar(evento) {
    evento.preventDefault()
    if (!formulario.lineas.some((linea) => linea.lado === 'D') || !formulario.lineas.some((linea) => linea.lado === 'H')) {
      setError('El modelo necesita al menos una línea al debe y una al haber.')
      return
    }
    const incompletas = formulario.lineas.some(
      (linea) => !BASES_CON_CUENTA_MEDIO.includes(linea.base) && !linea.id_cuenta,
    )
    if (incompletas) {
      setError('Seleccione la cuenta de cada línea. Solo COBRADO, MONTO e IMPORTE pueden usar la cuenta del medio de pago.')
      return
    }
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.configurarModelo({
        tipo_operacion: formulario.tipo_operacion,
        lineas: formulario.lineas.map((linea) => ({
          id_cuenta: linea.id_cuenta ? Number(linea.id_cuenta) : null,
          lado: linea.lado,
          base: linea.base,
        })),
      })
      setFormulario(null)
      setAviso(`Nueva versión del modelo ${formulario.tipo_operacion} creada en estado inactivo.`)
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo guardar el modelo.')
    } finally {
      setGuardando(false)
    }
  }

  async function activar(idModelo) {
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.activarModelo(idModelo)
      setAviso('Modelo activado. Las versiones anteriores quedaron inactivas.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo activar el modelo.')
    } finally {
      setGuardando(false)
    }
  }

  const agrupados = useMemo(() => OPERACIONES_MODELO.map((operacion) => {
    const porVersion = new Map()
    modelos.filter((modelo) => modelo.tipo_operacion === operacion).forEach((fila) => {
      if (!porVersion.has(fila.id_modelo)) {
        porVersion.set(fila.id_modelo, {
          id_modelo: fila.id_modelo,
          version: fila.version,
          estado: fila.estado,
          lineas: [],
        })
      }
      const lineas = Array.isArray(fila.lineas)
        ? fila.lineas
        : [{ lado: fila.lado, base: fila.base, cuenta: fila.cuenta }]
      porVersion.get(fila.id_modelo).lineas.push(...lineas)
    })
    return {
      operacion,
      versiones: [...porVersion.values()].sort((a, b) => b.version - a.version),
    }
  }).filter((grupo) => {
    if (grupo.versiones.length === 0) return false
    const texto = normalizar(busqueda.trim())
    if (!texto) return true
    if (normalizar(grupo.operacion).includes(texto)) return true
    return grupo.versiones.some((modelo) => (
      normalizar(modelo.estado).includes(texto)
      || String(modelo.version).includes(texto)
      || modelo.lineas.some((linea) => normalizar(
        `${linea.lado === 'D' ? 'Debe' : 'Haber'} ${linea.base} ${linea.cuenta || 'cuenta del medio de pago'}`,
      ).includes(texto))
    ))
  }), [modelos, busqueda])

  return (
    <div className="cont-page">
      <Encabezado
        titulo="Modelos contables"
        descripcion="Cada operación tiene una versión activa. Guardar un modelo crea una versión nueva; actívala cuando esté revisada."
        acciones={puedeGestionar && (
          <button type="button" className="cont-btn cont-btn-primary" onClick={abrirFormulario}>Nueva versión</button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <Panel titulo="Versiones configuradas" descripcion="Las líneas con cuenta vacía usan la cuenta contable del medio de pago." sinEspacio>
        <div className="cont-toolbar">
          <Campo etiqueta="Operación" htmlFor="cont-modelo-filtro">
            <select id="cont-modelo-filtro" className="cont-select" value={operacionFiltro} onChange={(e) => setOperacionFiltro(e.target.value)}>
              <option value="">Todas</option>
              {OPERACIONES_MODELO.map((item) => <option key={item} value={item}>{item}</option>)}
            </select>
          </Campo>
          <Campo etiqueta="Buscar" htmlFor="cont-modelo-buscar">
            <input
              id="cont-modelo-buscar"
              className="cont-input"
              type="search"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Operación, versión, estado, base o cuenta"
              aria-label="Buscar en modelos contables"
            />
          </Campo>
        </div>

        {!cargando && agrupados.length === 0 && (
          <Vacio>{busqueda.trim() ? 'No hay modelos que coincidan con la búsqueda.' : 'No hay modelos configurados.'}</Vacio>
        )}

        <div style={{ padding: 16, display: 'grid', gap: 14 }}>
          {agrupados.map(({ operacion, versiones }) => (
            <div key={operacion} className="cont-card">
              <div className="cont-card-head">
                <div>
                  <h3 className="cont-card-title">{operacion}</h3>
                  <p className="cont-card-sub">{versiones.length} versión(es) guardada(s)</p>
                </div>
              </div>
              <div className="cont-table-wrap">
                <table className="cont-table">
                  <thead>
                    <tr><th>Versión</th><th>Estado</th><th>Lado</th><th>Base</th><th>Cuenta</th>{puedeGestionar && <th className="cont-right">Acción</th>}</tr>
                  </thead>
                  <tbody>
                    {versiones.map((modelo) => (
                      <Fragment key={modelo.id_modelo}>
                        {modelo.lineas.map((linea, indice) => (
                          <tr key={indice}>
                            <td>{indice === 0 ? modelo.version : ''}</td>
                            <td>{indice === 0 && <Estado valor={modelo.estado} />}</td>
                            <td>{linea.lado === 'D' ? 'Debe' : 'Haber'}</td>
                            <td>{linea.base}</td>
                            <td>{linea.cuenta || '(cuenta del medio de pago)'}</td>
                            {puedeGestionar && (
                              <td className="cont-right">
                                {indice === 0 && modelo.estado !== 'Activo' && (
                                  <button type="button" className="cont-btn cont-btn-primary cont-btn-small" disabled={guardando} onClick={() => activar(modelo.id_modelo)}>
                                    Activar v{modelo.version}
                                  </button>
                                )}
                              </td>
                            )}
                          </tr>
                        ))}
                      </Fragment>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          ))}
        </div>
      </Panel>

      {formulario && (
        <Modal
          titulo={`Nueva versión de ${formulario.tipo_operacion}`}
          descripcion="Se guardará inactiva. Revise el equilibrio y actívela cuando corresponda."
          amplio
          onCerrar={() => setFormulario(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setFormulario(null)}>Cancelar</button>
              <button type="submit" form="cont-form-modelo" className="cont-btn cont-btn-primary" disabled={guardando}>Guardar versión</button>
            </>
          }
        >
          <form id="cont-form-modelo" onSubmit={guardar}>
            <div className="cont-form-grid">
              <Campo etiqueta="Operación" htmlFor="cont-modelo-operacion">
                <select id="cont-modelo-operacion" className="cont-select" value={formulario.tipo_operacion}
                  onChange={(e) => cambiarOperacion(e.target.value)}>
                  {OPERACIONES_MODELO.map((item) => <option key={item} value={item}>{item}</option>)}
                </select>
              </Campo>
            </div>

            <div className="cont-lines">
              {formulario.lineas.map((linea, indice) => {
                const bases = BASES_POR_OPERACION[formulario.tipo_operacion]
                const cuentaMedio = BASES_CON_CUENTA_MEDIO.includes(linea.base)
                return (
                  <div className="cont-line" key={indice}>
                    <Campo etiqueta={`Línea ${indice + 1}`} htmlFor={`cont-modelo-lado-${indice}`}>
                      <select id={`cont-modelo-lado-${indice}`} className="cont-select" value={linea.lado}
                        onChange={(e) => cambiarLinea(indice, { lado: e.target.value })}>
                        <option value="D">Debe</option>
                        <option value="H">Haber</option>
                      </select>
                    </Campo>
                    <Campo etiqueta="Base" htmlFor={`cont-modelo-base-${indice}`}>
                      <select id={`cont-modelo-base-${indice}`} className="cont-select" value={linea.base}
                        onChange={(e) => cambiarLinea(indice, { base: e.target.value })}>
                        {bases.map((base) => <option key={base} value={base}>{base}</option>)}
                      </select>
                    </Campo>
                    <Campo etiqueta="Cuenta" htmlFor={`cont-modelo-cuenta-${indice}`}>
                      <select id={`cont-modelo-cuenta-${indice}`} className="cont-select" value={linea.id_cuenta}
                        disabled={cuentaMedio}
                        onChange={(e) => cambiarLinea(indice, { id_cuenta: e.target.value })}>
                        <option value="">{cuentaMedio ? 'Cuenta del medio de pago' : 'Seleccione...'}</option>
                        {cuentas.map((cuenta) => (
                          <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>
                            {cuenta.codigo} · {cuenta.nombre}
                          </option>
                        ))}
                      </select>
                    </Campo>
                    <button type="button" className="cont-btn cont-btn-danger cont-btn-small"
                      disabled={formulario.lineas.length <= 2}
                      onClick={() => setFormulario((actual) => ({ ...actual, lineas: actual.lineas.filter((_, i) => i !== indice) }))}>
                      Quitar
                    </button>
                  </div>
                )
              })}
            </div>

            <button type="button" className="cont-btn cont-btn-ghost"
              onClick={() => setFormulario((actual) => ({ ...actual, lineas: [...actual.lineas, lineaVacia(actual.tipo_operacion)] }))}>
              + Agregar línea
            </button>

            {error && <Aviso>{error}</Aviso>}
          </form>
        </Modal>
      )}
    </div>
  )
}
