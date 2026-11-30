import { useEffect, useState } from 'react'
import {
  activarModelo,
  configurarModelo,
  listarCuentas,
  listarModelos,
} from '../services/contabilidadService.js'

const BASES_POR_TIPO = {
  Venta: ['COBRADO', 'CREDITO', 'TOTAL', 'COSTO'],
  Compra: ['MERCADERIA', 'DURABLE', 'OTROS', 'TOTAL'],
  PagoProveedor: ['MONTO'],
  CobroCredito: ['MONTO'],
  Gasto: ['IMPORTE'],
  Depreciacion: ['DEPRECIACION'],
  CostoTercero: ['IMPORTE'],
  CostoPropio: ['IMPORTE'],
}
const CUENTA_MEDIO = ['COBRADO', 'MONTO', 'IMPORTE']

function lineaInicial(tipo) {
  return { id_cuenta: '', lado: 'D', base: BASES_POR_TIPO[tipo]?.[0] || '' }
}

export default function Modelos() {
  const [modelos, setModelos] = useState([])
  const [cuentas, setCuentas] = useState([])
  const [filtroTipo, setFiltroTipo] = useState('')
  const [nuevo, setNuevo] = useState({ tipo_operacion: 'Venta', lineas: [lineaInicial('Venta'), { ...lineaInicial('Venta'), lado: 'H' }] })
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [accionId, setAccionId] = useState(null)
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    Promise.all([listarModelos(filtroTipo), listarCuentas()])
      .then(([resModelos, resCuentas]) => {
        if (!activo) return
        setModelos(Array.isArray(resModelos) ? resModelos : [])
        setCuentas(Array.isArray(resCuentas) ? resCuentas : [])
      })
      .catch((err) => { if (activo) setError(err.message || 'No se pudieron cargar los modelos.') })
      .finally(() => { if (activo) setCargando(false) })
    return () => { activo = false }
  }, [filtroTipo, recarga])

  function cambiarTipo(tipo) {
    setNuevo({
      tipo_operacion: tipo,
      lineas: [
        { ...lineaInicial(tipo) },
        { ...lineaInicial(tipo), lado: 'H' },
      ],
    })
  }

  function cambiarLinea(indice, campo, valor) {
    setNuevo((actual) => ({
      ...actual,
      lineas: actual.lineas.map((linea, i) => (i === indice ? { ...linea, [campo]: valor } : linea)),
    }))
  }

  function validarLineas() {
    if (nuevo.lineas.length < 2) {
      throw new Error('El modelo necesita al menos una línea al debe y una al haber.')
    }
    if (!nuevo.lineas.some((linea) => linea.lado === 'D') || !nuevo.lineas.some((linea) => linea.lado === 'H')) {
      throw new Error('El modelo necesita al menos una línea al debe y una al haber.')
    }
    for (const linea of nuevo.lineas) {
      if (!linea.base || !BASES_POR_TIPO[nuevo.tipo_operacion].includes(linea.base)) {
        throw new Error(`La base ${linea.base || '(vacía)'} no corresponde a ${nuevo.tipo_operacion}.`)
      }
      if (!linea.id_cuenta && !CUENTA_MEDIO.includes(linea.base)) {
        throw new Error('Solo COBRADO, MONTO e IMPORTE pueden usar la cuenta del medio de pago.')
      }
    }
  }

  async function guardar(event) {
    event.preventDefault()
    if (guardando) return
    setError('')
    setMensaje('')
    try {
      validarLineas()
      setGuardando(true)
      await configurarModelo({
        tipo_operacion: nuevo.tipo_operacion,
        lineas: nuevo.lineas.map((linea) => ({
          id_cuenta: linea.id_cuenta ? Number(linea.id_cuenta) : null,
          lado: linea.lado,
          base: linea.base,
        })),
      })
      setMensaje('Modelo configurado. Recuerde activarlo para usarlo.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo configurar el modelo.')
    } finally {
      setGuardando(false)
    }
  }

  async function activar(id) {
    setAccionId(id)
    setError('')
    setMensaje('')
    try {
      await activarModelo(id)
      setMensaje('Modelo activado.')
      setRecarga((valor) => valor + 1)
    } catch (err) {
      setError(err.message || 'No se pudo activar el modelo.')
    } finally {
      setAccionId(null)
    }
  }

  const grupos = modelos.reduce((acumulado, fila) => {
    let grupo = acumulado.find((item) => item.id_modelo === fila.id_modelo)
    if (!grupo) {
      grupo = {
        id_modelo: fila.id_modelo,
        tipo_operacion: fila.tipo_operacion,
        version: fila.version,
        estado: fila.estado,
        lineas: [],
      }
      acumulado.push(grupo)
    }
    grupo.lineas.push(fila)
    return acumulado
  }, [])

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Contabilidad</p>
          <h1>Modelos contables</h1>
          <p className="module-subtitle">Defina el esquema de debe y haber de cada operación.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}

      <section className="card form-card">
        <h2>Nueva versión de modelo</h2>
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="mo-tipo">Tipo de operación</label>
              <select id="mo-tipo" value={nuevo.tipo_operacion} onChange={(e) => cambiarTipo(e.target.value)}>
                {Object.keys(BASES_POR_TIPO).map((tipo) => <option key={tipo} value={tipo}>{tipo}</option>)}
              </select>
            </div>
          </div>

          <h3>Líneas</h3>
          {nuevo.lineas.map((linea, indice) => (
            <div className="form-grid" key={indice}>
              <div className="form-group">
                <label htmlFor={`mo-cuenta-${indice}`}>Cuenta {indice + 1}</label>
                <select
                  id={`mo-cuenta-${indice}`}
                  value={linea.id_cuenta}
                  onChange={(e) => cambiarLinea(indice, 'id_cuenta', e.target.value)}
                >
                  <option value="">(cuenta del medio de pago)</option>
                  {cuentas.map((cuenta) => (
                    <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>{cuenta.codigo} · {cuenta.nombre}</option>
                  ))}
                </select>
              </div>
              <div className="form-group">
                <label htmlFor={`mo-lado-${indice}`}>Lado</label>
                <select id={`mo-lado-${indice}`} value={linea.lado} onChange={(e) => cambiarLinea(indice, 'lado', e.target.value)}>
                  <option value="D">Debe</option>
                  <option value="H">Haber</option>
                </select>
              </div>
              <div className="form-group">
                <label htmlFor={`mo-base-${indice}`}>Base</label>
                <select id={`mo-base-${indice}`} value={linea.base} onChange={(e) => cambiarLinea(indice, 'base', e.target.value)}>
                  {BASES_POR_TIPO[nuevo.tipo_operacion].map((base) => <option key={base} value={base}>{base}</option>)}
                </select>
              </div>
              <div className="form-group">
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={() => setNuevo((actual) => ({ ...actual, lineas: actual.lineas.filter((_, i) => i !== indice) }))}
                  disabled={nuevo.lineas.length <= 2}
                >
                  Quitar
                </button>
              </div>
            </div>
          ))}

          <div className="cell-actions" style={{ marginTop: 12 }}>
            <button
              type="button"
              className="btn btn-outline"
              onClick={() => setNuevo((actual) => ({ ...actual, lineas: [...actual.lineas, { ...lineaInicial(actual.tipo_operacion), lado: 'H' }] }))}
            >
              Agregar línea
            </button>
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Guardando...' : 'Configurar modelo'}
            </button>
          </div>
        </form>
      </section>

      <div className="toolbar">
        <div className="form-group">
          <label htmlFor="mo-filtro">Operación</label>
          <select id="mo-filtro" value={filtroTipo} onChange={(e) => setFiltroTipo(e.target.value)}>
            <option value="">Todas</option>
            {Object.keys(BASES_POR_TIPO).map((tipo) => <option key={tipo} value={tipo}>{tipo}</option>)}
          </select>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando modelos...</div>
      ) : grupos.length === 0 ? (
        <div className="empty-state">No hay modelos configurados.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Operación</th>
                  <th scope="col">Versión</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Líneas</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {grupos.map((grupo) => (
                  <tr key={grupo.id_modelo}>
                    <td>{grupo.tipo_operacion}</td>
                    <td>{grupo.version}</td>
                    <td>{grupo.estado}</td>
                    <td>
                      {grupo.lineas.map((linea, indice) => (
                        <div key={indice}>
                          {linea.lado === 'D' ? 'Debe' : 'Haber'} · {linea.base} · {linea.cuenta}
                        </div>
                      ))}
                    </td>
                    <td className="cell-actions">
                      {grupo.estado === 'Inactivo' && (
                        <button
                          type="button"
                          className="btn btn-outline"
                          onClick={() => activar(grupo.id_modelo)}
                          disabled={accionId !== null}
                        >
                          {accionId === grupo.id_modelo ? 'Procesando...' : 'Activar'}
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
