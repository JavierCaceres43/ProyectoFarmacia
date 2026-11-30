import { useEffect, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  listarLotes,
  listarProductos,
  registrarAjuste,
} from '../services/inventarioService.js'
import { formatearFecha, hoyISO } from '../utils.js'
import '../inventario.css'

const TIPOS = [
  { valor: 'AjusteEntrada', etiqueta: 'Entrada' },
  { valor: 'AjusteSalida', etiqueta: 'Salida' },
]

export default function Ajustes() {
  const { usuario } = useAuth()
  const [productos, setProductos] = useState([])
  const [lotes, setLotes] = useState([])
  const [formulario, setFormulario] = useState({
    idProducto: '',
    idLote: '',
    tipo: 'AjusteSalida',
    cantidad: '1',
    motivo: '',
    idAprobador: usuario?.id_usuario ? String(usuario.id_usuario) : '',
  })
  const [cargandoLotes, setCargandoLotes] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [mensaje, setMensaje] = useState('')

  useEffect(() => {
    let activo = true
    listarProductos()
      .then((data) => {
        if (activo) setProductos(Array.isArray(data) ? data : [])
      })
      .catch(() => {
        if (activo) setProductos([])
      })
    return () => {
      activo = false
    }
  }, [])

  useEffect(() => {
    if (usuario?.id_usuario && !formulario.idAprobador) {
      setFormulario((prev) => ({ ...prev, idAprobador: String(usuario.id_usuario) }))
    }
  }, [usuario, formulario.idAprobador])

  useEffect(() => {
    setLotes([])
    setFormulario((prev) => ({ ...prev, idLote: '' }))
    if (!formulario.idProducto) return undefined
    let activo = true
    setCargandoLotes(true)
    listarLotes(formulario.idProducto, false)
      .then((data) => {
        if (activo) setLotes(Array.isArray(data) ? data : [])
      })
      .catch(() => {
        if (activo) setLotes([])
      })
      .finally(() => {
        if (activo) setCargandoLotes(false)
      })
    return () => {
      activo = false
    }
  }, [formulario.idProducto])

  function setCampo(campo, valor) {
    setFormulario((prev) => ({ ...prev, [campo]: valor }))
  }

  async function guardar(event) {
    if (event) event.preventDefault()
    setError('')
    setMensaje('')
    setGuardando(true)
    try {
      await registrarAjuste({
        id_lote: Number(formulario.idLote),
        tipo: formulario.tipo,
        cantidad: Number(formulario.cantidad),
        motivo: formulario.motivo,
        id_aprobador: Number(formulario.idAprobador),
      })
      setMensaje('Ajuste registrado correctamente.')
      setFormulario((prev) => ({ ...prev, cantidad: '1', motivo: '' }))
      const data = await listarLotes(formulario.idProducto, false)
      setLotes(Array.isArray(data) ? data : [])
    } catch (err) {
      setError(err?.message || 'No se pudo registrar el ajuste.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Inventario</p>
          <h1>Ajustes</h1>
          <p className="module-subtitle">Entradas y salidas de stock con motivo y aprobación.</p>
        </div>
      </div>

      {error && <p className="inventario-nota inventario-nota-error">Error: {error}</p>}
      {mensaje && <p className="inventario-msg inventario-msg-ok">{mensaje}</p>}

      <div className="card">
        <form onSubmit={guardar}>
          <div className="inventario-grid">
            <div className="form-group">
              <label htmlFor="inv-aj-producto">Producto *</label>
              <select
                id="inv-aj-producto"
                value={formulario.idProducto}
                onChange={(e) => setCampo('idProducto', e.target.value)}
                disabled={guardando}
              >
                <option value="">Seleccionar...</option>
                {productos.map((producto) => (
                  <option key={producto.id_producto} value={producto.id_producto}>
                    {producto.nombre}
                  </option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="inv-aj-lote">Lote *</label>
              <select
                id="inv-aj-lote"
                value={formulario.idLote}
                onChange={(e) => setCampo('idLote', e.target.value)}
                disabled={guardando || cargandoLotes || !formulario.idProducto}
              >
                <option value="">Seleccionar...</option>
                {lotes.map((lote) => (
                  <option key={lote.id_lote} value={lote.id_lote}>
                    {lote.numero_lote} — {formatearFecha(lote.fecha_vencimiento)} — {lote.cantidad} u.
                  </option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="inv-aj-tipo">Tipo *</label>
              <select
                id="inv-aj-tipo"
                value={formulario.tipo}
                onChange={(e) => setCampo('tipo', e.target.value)}
                disabled={guardando}
              >
                {TIPOS.map((tipo) => (
                  <option key={tipo.valor} value={tipo.valor}>{tipo.etiqueta}</option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="inv-aj-cantidad">Cantidad *</label>
              <input
                id="inv-aj-cantidad"
                type="number"
                min="1"
                step="1"
                value={formulario.cantidad}
                onChange={(e) => setCampo('cantidad', e.target.value)}
                disabled={guardando}
              />
            </div>
            <div className="form-group">
              <label htmlFor="inv-aj-aprobador">Aprobado por (ID usuario) *</label>
              <input
                id="inv-aj-aprobador"
                type="number"
                min="1"
                value={formulario.idAprobador}
                onChange={(e) => setCampo('idAprobador', e.target.value)}
                disabled={guardando}
              />
            </div>
            <div className="form-group">
              <label htmlFor="inv-aj-motivo">Motivo *</label>
              <input
                id="inv-aj-motivo"
                type="text"
                maxLength={200}
                value={formulario.motivo}
                onChange={(e) => setCampo('motivo', e.target.value)}
                disabled={guardando}
                placeholder="Ej.: merma por humedad"
              />
            </div>
          </div>

          <div className="inventario-acciones">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Guardando...' : 'Registrar ajuste'}
            </button>
          </div>
        </form>
      </div>

      <p className="inventario-nota">
        Hoy {formatearFecha(hoyISO())}. La autoaprobación solo está permitida para la Administradora y
        hasta el tope configurado; para montos mayores indique otro usuario con permiso de
        aprobación de ajustes.
      </p>
    </div>
  )
}
