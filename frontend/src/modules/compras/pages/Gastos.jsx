import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { listarProveedores } from '../../proveedores-clientes/services/proveedoresClientesService.js'
import { listarMediosPago, obtenerCajaAbierta, registrarGasto } from '../services/comprasService.js'
import { formatoMoneda, hoyISO, numero } from '../utils.js'
import '../compras.css'

const VACIO = {
  tipo: 'Operativo',
  clasificacion: '',
  importe: '',
  fecha: hoyISO(),
  respaldo: '',
  id_proveedor: '',
  id_medio: '',
}

export default function Gastos() {
  const navigate = useNavigate()
  const [formulario, setFormulario] = useState(VACIO)
  const [proveedores, setProveedores] = useState([])
  const [medios, setMedios] = useState([])
  const [caja, setCaja] = useState(null)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [guardando, setGuardando] = useState(false)

  useEffect(() => {
    let activo = true
    Promise.allSettled([
      listarProveedores({ pagina: 1, tamano: 100 }),
      listarMediosPago(),
      obtenerCajaAbierta(),
    ]).then(([resProveedores, resMedios, resCaja]) => {
      if (!activo) return
      if (resProveedores.status === 'fulfilled') {
        setProveedores(Array.isArray(resProveedores.value?.items) ? resProveedores.value.items : [])
      }
      if (resMedios.status === 'fulfilled') setMedios(Array.isArray(resMedios.value) ? resMedios.value : [])
      if (resCaja.status === 'fulfilled') setCaja(resCaja.value || null)
    })
    return () => {
      activo = false
    }
  }, [])

  const medio = medios.find((m) => String(m.id_medio) === String(formulario.id_medio))
  const requiereCaja = medio?.tipo === 'Efectivo'

  function cambiar(event) {
    const { name, value } = event.target
    setFormulario((actual) => ({ ...actual, [name]: value }))
    setError('')
  }

  function validar() {
    if (!formulario.clasificacion.trim()) return 'Indique la clasificación del gasto.'
    if (numero(formulario.importe) <= 0) return 'El importe debe ser mayor que cero.'
    if (!formulario.fecha) return 'Indique la fecha del gasto.'
    if (!formulario.respaldo.trim()) return 'Todo gasto debe tener un respaldo (factura, recibo o comprobante).'
    if (!formulario.id_medio) return 'Seleccione el medio de pago.'
    if (requiereCaja && !caja) return 'El gasto en efectivo requiere una caja abierta.'
    return ''
  }

  async function guardar(event) {
    event.preventDefault()
    if (guardando) return
    const mensaje = validar()
    if (mensaje) {
      setError(mensaje)
      return
    }
    setGuardando(true)
    setError('')
    setAviso('')
    try {
      const datos = {
        tipo: formulario.tipo,
        clasificacion: formulario.clasificacion.trim(),
        importe: numero(formulario.importe),
        fecha: formulario.fecha,
        respaldo: formulario.respaldo.trim(),
        id_medio: Number(formulario.id_medio),
      }
      if (formulario.id_proveedor) datos.id_proveedor = Number(formulario.id_proveedor)
      if (requiereCaja && caja) datos.id_sesion = caja.id_sesion
      const creado = await registrarGasto(datos)
      setAviso(`Gasto N.º ${creado?.id_gasto ?? ''} registrado por ${formatoMoneda.format(numero(formulario.importe))}.`)
      setFormulario({ ...VACIO, fecha: hoyISO() })
    } catch (err) {
      setError(err?.message || 'No se pudo registrar el gasto.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page module-page-narrow">
      <div className="module-header">
        <div>
          <p className="module-kicker">Compras y gastos</p>
          <h1>Registrar gasto</h1>
          <p className="module-subtitle">Gastos operativos y compras internas pagadas en el momento.</p>
        </div>
        <button type="button" className="btn btn-outline" onClick={() => navigate('/dashboard/compras/consultar')}>
          Volver al listado
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {aviso && <div className="alert alert-success" role="status">{aviso}</div>}

      <form onSubmit={guardar}>
        <section className="card form-card">
          <h2 className="compras-titulo">Datos del gasto</h2>
          <div className="form-grid" style={{ marginTop: 12 }}>
            <div className="form-group">
              <label htmlFor="gasto-tipo">Tipo *</label>
              <select id="gasto-tipo" name="tipo" value={formulario.tipo} onChange={cambiar}>
                <option value="Operativo">Operativo</option>
                <option value="CompraInterna">Compra interna</option>
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="gasto-clasificacion">Clasificación *</label>
              <input id="gasto-clasificacion" name="clasificacion" maxLength={80} required value={formulario.clasificacion} onChange={cambiar} placeholder="Ej.: energía eléctrica, transporte" />
            </div>
            <div className="form-group">
              <label htmlFor="gasto-importe">Importe (Bs) *</label>
              <input id="gasto-importe" name="importe" type="number" min="0.01" step="0.01" required value={formulario.importe} onChange={cambiar} />
            </div>
            <div className="form-group">
              <label htmlFor="gasto-fecha">Fecha *</label>
              <input id="gasto-fecha" name="fecha" type="date" required value={formulario.fecha} onChange={cambiar} />
            </div>
            <div className="form-group form-group-full">
              <label htmlFor="gasto-respaldo">Respaldo *</label>
              <input id="gasto-respaldo" name="respaldo" maxLength={100} required value={formulario.respaldo} onChange={cambiar} placeholder="Número de factura, recibo o comprobante" />
            </div>
            <div className="form-group">
              <label htmlFor="gasto-proveedor">Proveedor (opcional)</label>
              <select id="gasto-proveedor" name="id_proveedor" value={formulario.id_proveedor} onChange={cambiar}>
                <option value="">Ninguno</option>
                {proveedores.map((proveedor) => (
                  <option key={proveedor.id_proveedor} value={proveedor.id_proveedor}>{proveedor.nombre}</option>
                ))}
              </select>
            </div>
            <div className="form-group">
              <label htmlFor="gasto-medio">Medio de pago *</label>
              <select id="gasto-medio" name="id_medio" required value={formulario.id_medio} onChange={cambiar}>
                <option value="">Seleccione un medio</option>
                {medios.map((medioItem) => (
                  <option key={medioItem.id_medio} value={medioItem.id_medio}>{medioItem.nombre}</option>
                ))}
              </select>
            </div>
          </div>
          {requiereCaja && (
            <p className={`compras-nota ${caja ? '' : 'compras-nota-error'}`}>
              {caja ? `El egreso se registrará en la caja ${caja.caja}.` : 'No hay una caja abierta para este usuario.'}
            </p>
          )}
          <div className="compras-acciones">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Guardando...' : 'Registrar gasto'}
            </button>
          </div>
        </section>
      </form>
    </div>
  )
}
