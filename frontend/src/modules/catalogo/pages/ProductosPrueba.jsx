import { useEffect, useState } from 'react';
import { productosApi } from '../../../services/api.js';

export default function ProductosPrueba() {
  const [productos, setProductos] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    let activo = true;
    setLoading(true);
    setError('');
    productosApi
      .listar()
      .then((res) => {
        if (!activo) return;
        setProductos(res?.data || []);
      })
      .catch((err) => {
        if (!activo) return;
        setError(err.message || 'Error al consultar productos');
      })
      .finally(() => {
        if (activo) setLoading(false);
      });
    return () => {
      activo = false;
    };
  }, []);

  if (loading) return <p>Cargando productos...</p>;
  if (error) return <p style={{ color: 'red' }}>Error: {error}</p>;
  if (!productos.length) return <p>No hay productos registrados.</p>;

  return (
    <div style={{ padding: '1rem' }}>
      <h2>Productos (prueba de conexion)</h2>
      <table border="1" cellPadding="6" style={{ borderCollapse: 'collapse', width: '100%' }}>
        <thead>
          <tr>
            <th>ID</th>
            <th>Nombre</th>
            <th>Marca</th>
            <th>Categoria</th>
            <th>Precio venta</th>
            <th>Stock disponible</th>
            <th>Estado</th>
          </tr>
        </thead>
        <tbody>
          {productos.map((p) => (
            <tr key={p.id_producto}>
              <td>{p.id_producto}</td>
              <td>{p.nombre}</td>
              <td>{p.marca}</td>
              <td>{p.categoria}</td>
              <td>{p.precio_venta}</td>
              <td>{p.stock_disponible}</td>
              <td>{p.estado}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
