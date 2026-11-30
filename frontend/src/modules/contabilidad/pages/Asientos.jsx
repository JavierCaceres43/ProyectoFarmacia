import { useEffect, useState } from 'react'
import {
  consultarAsientos,
  generarPendientes,
  listarCuentas,
  registrarAjuste,
  revertirAsiento,
} from '../services/contabilidadService.js'
import { dinero, fechaCorta, rangoPorDefecto } from '../utils.js'

const TIPOS = [
  'Venta', 'Compra', 'PagoProveedor', 'Gasto', 'CobroCredito',
  'Depreciacion', 'CostoTercero', 'CostoPropio', 'Reversion', 'Ajuste',
]
const LINEA_VACIA = { id_cuenta: '', debe: '', haber: '' }

function ajusteInicial() {
  return {
    fecha: rangoPorDefecto().desde,
    glosa: '',
    lineas: [{ ...LINEA_VACIA }, { ...LINEA_VACIA }],
  }
}

export default function Asientos() {
  const [cuentas, setCuentas] = useState([])
  const [filtros, setFiltros] = useState({ ...rangoPorDefecto(), tipo_origen: '', id_cuenta: '' })
  const [asientos, setAsientos] = useState([])
  const [detalleId, setDetalleId] = useState('')
  const [detalle, setDetalle] = useState([])
  const [ajuste, setAjuste] = useState(ajusteInicial)
  const [pendientes, setPendientes] = useState(null)
  const [revertir, setRevertir] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    Promise.all([listarCuentas(), consultarAsientos(filtros)])
      .then(([resCuentas, resAsientos]) => {
        if (!activo) return
        setCuentas(Array.isArray(resCuentas) ? resCuentas : [])
        setAsientos(resAsientos?.asientos || [])
      })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los asientos.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [filtros.desde, filtros.hasta, filtros.tipo_origen, filtros.id_cuenta, recarga])

  useEffect(() => {
    if (!detalleId) {
      setDetalle([])
      return
    }
    let activo = true
    consultarAsientos({ id_asiento: detalleId })
      .then((datos) => { if (activo) setDetalle(datos?.detalle || []) })
      .catch((err) => { if (activo) setError(err.message || 'No se pudo cargar el detalle.') })
    return () => { activo = false }
  }, [detalleId])

  function cambiarLinea(indice, campo, valor) {
    setAjuste((actual) => ({
      ...actual,
      lineas: actual.lineas.map((linea, i) => (i === indice ? { ...linea, [campo]: valor } : linea)),
    }))
  }

  const totales = ajuste.lineas.reduce((acc, linea) => ({
    debe: acc.debe + (Number(linea.debe) || 0),
    haber: acc.haber + (Number(linea.haber) || 0),
  }), { debe: 0, haber: 0 })

  function validarAjuste() {
    if (!ajuste.glosa.trim()) throw new Error('La glosa es obligatoria.')
    if (ajuste.lineas.length < 2) throw new Error('Un ajuste necesita al menos dos líneas.')
    for (const linea of ajuste.lineas) {
      if (!linea.id_cuenta) throw new Error('Seleccione la cuenta de cada línea.')
      const debe = Number(linea.debe) || 0
      const haber = Number(linea.haber) || 0
      if ((debe > 0) === (haber > 0)) {
        throw new Error('Cada línea debe llevar importe solo en el debe o solo en el haber.')
      }
    }
    if (Math.abs(totales.debe - totales.haber) > 0.001) {
      throw new Error('El ajuste no cuadra: el debe debe ser igual al haber.')
    }
  }

  async function guardarAjuste(event) {
    event.preventDefault()
    if (guardando) return
    setError('')
    setMensaje('')
    try {
      validarAjuste()
      setGuardando(true)
      const datos = await registrarAjuste({
        fecha: ajuste.fecha,
        glosa: ajuste.glosa.trim(),
        lineas: ajuste.lineas.map((linea) => ({
          id_cuenta: Number(linea.id_cuenta),
          debe: Number(linea.debe) || 0,
          haber: Number(linea.haber) || 0,
        })),
      })
      setAjuste(ajusteInicial())
      setMensaje(`Ajuste ${datos?.id_asiento || ''} registrado.`)
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo registrar el ajuste.')
    } finally {
      setGuardando(false)
    }
  }

  async function generar() {
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      const datos = await generarPendientes()
      setPendientes(datos)
      setMensaje(`Se generaron ${datos?.resumen?.asientos_generados || 0} asientos.`)
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudieron generar los asientos pendientes.')
    } finally {
      setGuardando(false)
    }
  }

  async function confirmarReversion(event) {
    event.preventDefault()
    if (guardando || !revertir) return
    setGuardando(true)
    setError('')
    setMensaje('')
    try {
      await revertirAsiento(revertir.id_asiento, motivo.trim())
      setRevertir(null)
      setMotivo('')
      setMensaje('Asiento revertido.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo revertir el asiento.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Asientos contables</h1>
          <p className="module-subtitle">Consulte, genere, revierta y ajuste los asientos del periodo.</p>
        </div>
        <button type="button" className="btn btn-outline" onClick={generar} disabled={guardando}>
          {guardando ? 'Procesando...' : 'Generar pendientes'}
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}
      {pendientes && pendientes.errores?.length > 0 && (
        <div className="alert alert-error" role="alert">
          {pendientes.errores.map((item, indice) => (
            <div key={indice}>{item.tipo_origen} {item.id_origen}: {item.mensaje}</div>
          ))}
        </div>
      )}

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="as-desde">Desde</label>
          <input id="as-desde" type="date" value={filtros.desde} onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="as-hasta">Hasta</label>
          <input id="as-hasta" type="date" value={filtros.hasta} onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
        </div>
        <div className="form-group">
          <label htmlFor="as-tipo">Tipo</label>
          <select id="as-tipo" value={filtros.tipo_origen} onChange={(e) => setFiltros({ ...filtros, tipo_origen: e.target.value })}>
            <option value="">Todos</option>
            {TIPOS.map((tipo) => <option key={tipo} value={tipo}>{tipo}</option>)}
          </select>
        </div>
        <div className="form-group">
          <label htmlFor="as-cuenta">Cuenta</label>
          <select id="as-cuenta" value={filtros.id_cuenta} onChange={(e) => setFiltros({ ...filtros, id_cuenta: e.target.value })}>
            <option value="">Todas</option>
            {cuentas.map((cuenta) => <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>{cuenta.codigo} · {cuenta.nombre}</option>)}
          </select>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando asientos...</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Fecha</th>
                  <th scope="col">Asiento</th>
                  <th scope="col">Origen</th>
                  <th scope="col">Glosa</th>
                  <th scope="col">Debe</th>
                  <th scope="col">Haber</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {asientos.length === 0 ? (
                  <tr><td colSpan={8}>No hay asientos en el periodo seleccionado.</td></tr>
                ) : asientos.map((asiento) => (
                  <tr key={asiento.id_asiento}>
                    <td>{fechaCorta(asiento.fecha)}</td>
                    <td>{asiento.id_asiento}</td>
                    <td>{asiento.tipo_origen} {asiento.id_origen}</td>
                    <td>{asiento.glosa}</td>
                    <td>{dinero(asiento.total_debe)}</td>
                    <td>{dinero(asiento.total_haber)}</td>
                    <td>{asiento.estado}</td>
                    <td className="cell-actions">
                      <button type="button" className="btn btn-outline" onClick={() => setDetalleId(asiento.id_asiento)}>Ver</button>
                      {asiento.estado === 'Contabilizado' && asiento.tipo_origen !== 'Reversion' && (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => { setRevertir(asiento); setMotivo('') }}
                          disabled={guardando}
                        >
                          Revertir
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

      {detalleId && (
        <section className="card table-card">
          <h2>Detalle del asiento {detalleId}</h2>
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Código</th>
                  <th scope="col">Cuenta</th>
                  <th scope="col">Debe</th>
                  <th scope="col">Haber</th>
                </tr>
              </thead>
              <tbody>
                {detalle.length === 0 ? (
                  <tr><td colSpan={4}>Sin detalle.</td></tr>
                ) : detalle.map((linea) => (
                  <tr key={linea.id_detalle}>
                    <td>{linea.codigo}</td>
                    <td>{linea.cuenta}</td>
                    <td>{dinero(linea.debe)}</td>
                    <td>{dinero(linea.haber)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}

      <section className="card form-card">
        <h2>Asiento de ajuste</h2>
        <form onSubmit={guardarAjuste}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="aj-fecha">Fecha</label>
              <input id="aj-fecha" type="date" required value={ajuste.fecha} onChange={(e) => setAjuste({ ...ajuste, fecha: e.target.value })} />
            </div>
            <div className="form-group">
              <label htmlFor="aj-glosa">Glosa</label>
              <input id="aj-glosa" type="text" maxLength={200} required value={ajuste.glosa} onChange={(e) => setAjuste({ ...ajuste, glosa: e.target.value })} />
            </div>
          </div>

          <h3>Líneas</h3>
          {ajuste.lineas.map((linea, indice) => (
            <div className="form-grid" key={indice}>
              <div className="form-group">
                <label htmlFor={`aj-cuenta-${indice}`}>Cuenta {indice + 1}</label>
                <select id={`aj-cuenta-${indice}`} required value={linea.id_cuenta} onChange={(e) => cambiarLinea(indice, 'id_cuenta', e.target.value)}>
                  <option value="">Seleccione una cuenta</option>
                  {cuentas.map((cuenta) => (
                    <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>{cuenta.codigo} · {cuenta.nombre}</option>
                  ))}
                </select>
              </div>
              <div className="form-group">
                <label htmlFor={`aj-debe-${indice}`}>Debe</label>
                <input id={`aj-debe-${indice}`} type="number" min="0" step="0.01" value={linea.debe} onChange={(e) => cambiarLinea(indice, 'debe', e.target.value)} />
              </div>
              <div className="form-group">
                <label htmlFor={`aj-haber-${indice}`}>Haber</label>
                <input id={`aj-haber-${indice}`} type="number" min="0" step="0.01" value={linea.haber} onChange={(e) => cambiarLinea(indice, 'haber', e.target.value)} />
              </div>
              <div className="form-group">
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => setAjuste((actual) => ({ ...actual, lineas: actual.lineas.filter((_, i) => i !== indice) }))}
                  disabled={ajuste.lineas.length <= 2}
                >
                  Quitar
                </button>
              </div>
            </div>
          ))}

          <p>Totales: debe {dinero(totales.debe)} · haber {dinero(totales.haber)}</p>
          <div className="cell-actions">
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setAjuste((actual) => ({ ...actual, lineas: [...actual.lineas, { ...LINEA_VACIA }] }))}
            >
              Agregar línea
            </button>
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Guardando...' : 'Registrar ajuste'}
            </button>
          </div>
        </form>
      </section>

      {revertir && (
        <div role="dialog" aria-modal="true" style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <div className="card" style={{ width: '100%', maxWidth: 480 }}>
            <h2>Revertir asiento {revertir.id_asiento}</h2>
            <form onSubmit={confirmarReversion}>
              <div className="form-group">
                <label htmlFor="re-motivo">Motivo</label>
                <input id="re-motivo" type="text" maxLength={200} required value={motivo} onChange={(e) => setMotivo(e.target.value)} />
              </div>
              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={() => setRevertir(null)} disabled={guardando}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>Confirmar</button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  )
}
