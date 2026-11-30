import { useState } from 'react'
import { registrarVenta } from '../services/ventasService.js'

export default function NuevaVenta() {
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [idSesion, setIdSesion] = useState('')
  const [idCliente, setIdCliente] = useState('')
  const [items, setItems] = useState([{ id_producto: '', cantidad: 1, precio: '' }])

  const agregarItem = () => {
    setItems((actual) => [...actual, { id_producto: '', cantidad: 1, precio: '' }])
  }

  const cambiarItem = (index, campo, valor) => {
    setItems((actual) => actual.map((item, i) => i === index ? { ...item, [campo]: valor } : item))
  }

  const eliminarItem = (index) => {
    setItems((actual) => actual.filter((_, i) => i !== index))
  }

  const guardar = async (e) => {
    e.preventDefault()
    setGuardando(true)
    setError('')
    setExito('')
    try {
      const detalle = items.map((item) => ({
        id_producto: Number(item.id_producto),
        cantidad: Number(item.cantidad),
        precio: Number(item.precio),
      }))
      const resultado = await registrarVenta({
        id_sesion: Number(idSesion),
        id_cliente: idCliente ? Number(idCliente) : null,
        detalle,
      })
      setExito(`Venta registrada. ID: ${resultado?.id_venta || '—'}`)
      setItems([{ id_producto: '', cantidad: 1, precio: '' }])
    } catch (err) {
      setError(err.message || 'No se pudo registrar la venta.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Ventas y crédito</p>
          <h1>Nueva venta</h1>
          <p className="module-subtitle">Registre una nueva venta en el sistema.</p>
        </div>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}
      {exito && <div className="alert alert-success" role="alert">{exito}</div>}

      <div className="card form-card">
        <form onSubmit={guardar}>
          <div className="form-grid">
            <div className="form-group">
              <label htmlFor="id_sesion">ID Sesión de caja</label>
              <input id="id_sesion" type="number" value={idSesion} onChange={(e) => setIdSesion(e.target.value)} required />
            </div>
            <div className="form-group">
              <label htmlFor="id_cliente">ID Cliente (opcional)</label>
              <input id="id_cliente" type="number" value={idCliente} onChange={(e) => setIdCliente(e.target.value)} />
            </div>
          </div>

          <h3 style={{ marginTop: '16px', marginBottom: '8px' }}>Detalle</h3>
          {items.map((item, index) => (
            <div key={index} className="form-grid" style={{ marginBottom: '8px' }}>
              <div className="form-group">
                <label>ID Producto</label>
                <input type="number" value={item.id_producto} onChange={(e) => cambiarItem(index, 'id_producto', e.target.value)} required />
              </div>
              <div className="form-group">
                <label>Cantidad</label>
                <input type="number" value={item.cantidad} onChange={(e) => cambiarItem(index, 'cantidad', e.target.value)} required min="1" />
              </div>
              <div className="form-group">
                <label>Precio</label>
                <input type="number" step="0.01" value={item.precio} onChange={(e) => cambiarItem(index, 'precio', e.target.value)} required />
              </div>
              <div className="form-group" style={{ display: 'flex', alignItems: 'flex-end' }}>
                <button type="button" className="btn btn-small btn-danger" onClick={() => eliminarItem(index)} disabled={items.length === 1}>Eliminar</button>
              </div>
            </div>
          ))}
          <button type="button" className="btn btn-outline" onClick={agregarItem} style={{ marginBottom: '16px' }}>Agregar item</button>

          <div className="modal-actions">
            <button type="submit" className="btn btn-primary" disabled={guardando}>
              {guardando ? 'Registrando...' : 'Registrar venta'}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}