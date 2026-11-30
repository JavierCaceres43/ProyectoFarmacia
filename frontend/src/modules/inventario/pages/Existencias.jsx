import { useEffect, useMemo, useState } from 'react'
import {
  listarCategorias,
  listarExistencias,
  listarProductos,
} from '../services/inventarioService.js'
import { claseEstado, numero } from '../utils.js'
import '../inventario.css'

function normalizar(texto) {
  return String(texto || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
}

export default function Existencias() {
  const [productos, setProductos] = useState([])
  const [categorias, setCategorias] = useState([])
  const [filtros, setFiltros] = useState({
    texto: '',
    idProducto: '',
    idCategoria: '',
    soloBajoStock: false,
  })
  const [aplicados, setAplicados] = useState({
    idProducto: '',
    idCategoria: '',
    soloBajoStock: false,
  })
  const [items, setItems] = useState([])
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let activo = true
    Promise.allSettled([listarProductos(), listarCategorias()]).then(
      ([resProductos, resCategorias]) => {
        if (!activo) return
        if (resProductos.status === 'fulfilled') {
          setProductos(Array.isArray(resProductos.value) ? resProductos.value : [])
        }
        if (resCategorias.status === 'fulfilled') {
          setCategorias(Array.isArray(resCategorias.value) ? resCategorias.value : [])
        }
      },
    )
    return () => {
      activo = false
    }
  }, [])

  useEffect(() => {
    let activo = true
    setCargando(true)
    setError('')
    listarExistencias({
      id_producto: aplicados.idProducto,
      id_categoria: aplicados.idCategoria,
      solo_bajo_stock: aplicados.soloBajoStock ? '1' : undefined,
    })
      .then((data) => {
        if (activo) setItems(Array.isArray(data) ? data : [])
      })
      .catch((err) => {
        if (activo) {
          setItems([])
          setError(err?.message || 'No se pudieron cargar las existencias.')
        }
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => {
      activo = false
    }
  }, [aplicados])

  const filtrados = useMemo(() => {
    const texto = normalizar(filtros.texto.trim())
    if (!texto) return items
    return items.filter(
      (fila) =>
        normalizar(fila.nombre).includes(texto) ||
        normalizar(fila.marca).includes(texto) ||
        normalizar(fila.categoria).includes(texto),
    )
  }, [items, filtros.texto])

  function buscar(event) {
    if (event) event.preventDefault()
    setAplicados({
      idProducto: filtros.idProducto,
      idCategoria: filtros.idCategoria,
      soloBajoStock: filtros.soloBajoStock,
    })
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Inventario</p>
          <h1>Existencias</h1>
          <p className="module-subtitle">Stock disponible, reservado y no vendible por producto.</p>
        </div>
      </div>

      {error && <p className="inventario-nota inventario-nota-error">Error: {error}</p>}

      <form className="toolbar" onSubmit={buscar}>
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="inv-buscar">Buscar</label>
            <input
              id="inv-buscar"
              type="text"
              value={filtros.texto}
              onChange={(e) => setFiltros({ ...filtros, texto: e.target.value })}
              placeholder="Nombre, marca o categoría"
            />
          </div>
          <div className="form-group">
            <label htmlFor="inv-producto">Producto</label>
            <select
              id="inv-producto"
              value={filtros.idProducto}
              onChange={(e) => setFiltros({ ...filtros, idProducto: e.target.value })}
            >
              <option value="">Todos</option>
              {productos.map((producto) => (
                <option key={producto.id_producto} value={producto.id_producto}>
                  {producto.nombre}
                </option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label htmlFor="inv-categoria">Categoría</label>
            <select
              id="inv-categoria"
              value={filtros.idCategoria}
              onChange={(e) => setFiltros({ ...filtros, idCategoria: e.target.value })}
            >
              <option value="">Todas</option>
              {categorias.map((categoria) => (
                <option key={categoria.id_categoria} value={categoria.id_categoria}>
                  {categoria.nombre}
                </option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={filtros.soloBajoStock}
                onChange={(e) => setFiltros({ ...filtros, soloBajoStock: e.target.checked })}
              />{' '}
              Solo bajo stock
            </label>
          </div>
          <button type="submit" className="btn btn-outline">Buscar</button>
        </div>
      </form>

      <div className="card table-card" style={{ opacity: cargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Producto</th>
                <th>Marca</th>
                <th>Categoría</th>
                <th className="inventario-num">Disponible</th>
                <th className="inventario-num">Reservado</th>
                <th className="inventario-num">No vendible</th>
                <th className="inventario-num">Mínimo</th>
                <th>Estado</th>
              </tr>
            </thead>
            <tbody>
              {!cargando && filtrados.length === 0 && (
                <tr>
                  <td colSpan={8}>No hay productos para los filtros seleccionados.</td>
                </tr>
              )}
              {filtrados.map((fila) => {
                const bajo = numero(fila.stock_disponible) <= numero(fila.stock_minimo)
                return (
                  <tr key={fila.id_producto}>
                    <td>{fila.nombre}</td>
                    <td>{fila.marca}</td>
                    <td>{fila.categoria}</td>
                    <td className={`inventario-num${bajo ? ' inventario-bajo' : ''}`}>
                      {fila.stock_disponible}
                    </td>
                    <td className="inventario-num">{fila.stock_reservado}</td>
                    <td className="inventario-num">{fila.stock_no_vendible}</td>
                    <td className="inventario-num">{fila.stock_minimo}</td>
                    <td>
                      <span className={bajo ? 'badge badge-warning' : claseEstado('Disponible')}>
                        {bajo ? 'Bajo stock' : 'Normal'}
                      </span>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      </div>
      <p className="inventario-nota">
        «No vendible» incluye lotes bloqueados, vencidos o con fecha ya pasada. Las unidades
        reservadas por ventas pendientes no cuentan como disponibles.
      </p>
    </div>
  )
}
