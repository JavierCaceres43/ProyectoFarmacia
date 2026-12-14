import { useEffect, useRef, useState } from 'react';
import { productosApi } from '../services/productosApi.js';
import { categoriasApi } from '../services/categoriasApi.js';

const NOMBRE_MAX = 150;

function normalizar(texto) {
  return String(texto || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase();
}

const TIPOS_DISPENSACION = ['OTC', 'RecetaSimple', 'Psicotropico', 'Estupefaciente'];

export default function Productos() {
  const [productos, setProductos] = useState([]);
  const [categorias, setCategorias] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [recargando, setRecargando] = useState(false);
  const [primeraCarga, setPrimeraCarga] = useState(true);
  const [error, setError] = useState('');
  const [busqueda, setBusqueda] = useState('');
  const [idCategoriaFiltro, setIdCategoriaFiltro] = useState('');
  const [mostrarDeshabilitados, setMostrarDeshabilitados] = useState(false);
  const [modalAbierto, setModalAbierto] = useState(false);
  const [editando, setEditando] = useState(null);
  const [guardando, setGuardando] = useState(false);
  const [accionId, setAccionId] = useState(null);
  const inputNombreRef = useRef(null);

  // Form state
  const [form, setForm] = useState({
    nombre: '', marca: '', presentacion: '', precio_costo: '', precio_venta: '',
    controla_lote: false, stock_minimo: '0', id_categoria: '',
    precio_minimo_venta: '', es_fraccionable: false, unidad_base: '',
    tipo_dispensacion: 'OTC', principio_activo: '', concentracion: '',
    forma_farmaceutica: '', laboratorio: '', registro_sanitario: '',
    cadena_frio: false, es_medicamento: true,
  });
  const [errorForm, setErrorForm] = useState('');
  const [costoEditable, setCostoEditable] = useState(true);

  async function cargar() {
    if (primeraCarga) setCargando(true);
    else setRecargando(true);
    setError('');
    try {
      const res = await productosApi.listar({
        texto: busqueda.trim() || undefined,
        idCategoria: idCategoriaFiltro || undefined,
        soloHabilitados: mostrarDeshabilitados ? false : true,
      });
      setProductos(res?.data || []);
    } catch (err) {
      setError(err.message || 'Error al consultar productos');
    } finally {
      setCargando(false);
      setRecargando(false);
      setPrimeraCarga(false);
    }
  }

  async function cargarCategorias() {
    try {
      const res = await categoriasApi.listar({ todas: false });
      setCategorias(res?.data || []);
    } catch {
      // silently fail
    }
  }

  useEffect(() => {
    cargarCategorias();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    cargar();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mostrarDeshabilitados, idCategoriaFiltro]);

  useEffect(() => {
    if (!modalAbierto) return;
    const timer = setTimeout(() => inputNombreRef.current?.focus(), 0);
    function onKeyDown(event) {
      if (event.key === 'Escape' && !guardando) cerrarModal();
    }
    window.addEventListener('keydown', onKeyDown);
    return () => { clearTimeout(timer); window.removeEventListener('keydown', onKeyDown); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [modalAbierto, guardando]);

  function resetForm() {
    setForm({
      nombre: '', marca: '', presentacion: '', precio_costo: '', precio_venta: '',
      controla_lote: false, stock_minimo: '0', id_categoria: '',
      precio_minimo_venta: '', es_fraccionable: false, unidad_base: '',
      tipo_dispensacion: 'OTC', principio_activo: '', concentracion: '',
      forma_farmaceutica: '', laboratorio: '', registro_sanitario: '',
      cadena_frio: false, es_medicamento: true,
    });
    setErrorForm('');
    setCostoEditable(true);
  }

  function abrirNueva() {
    resetForm();
    setEditando(null);
    setModalAbierto(true);
  }

  async function abrirEditar(producto) {
    resetForm();
    setEditando(producto);
    // Load full product detail
    try {
      const res = await productosApi.obtener(producto.id_producto);
      const p = res?.data || producto;
      setForm({
        nombre: p.nombre || '',
        marca: p.marca || '',
        presentacion: p.presentacion || '',
        precio_costo: p.precio_costo != null ? String(p.precio_costo) : '',
        precio_venta: p.precio_venta != null ? String(p.precio_venta) : '',
        controla_lote: !!p.controla_lote,
        stock_minimo: p.stock_minimo != null ? String(p.stock_minimo) : '0',
        id_categoria: p.id_categoria != null ? String(p.id_categoria) : '',
        precio_minimo_venta: p.precio_minimo_venta != null ? String(p.precio_minimo_venta) : '',
        es_fraccionable: !!p.es_fraccionable,
        unidad_base: p.unidad_base || '',
        tipo_dispensacion: p.tipo_dispensacion || 'OTC',
        principio_activo: p.principio_activo || '',
        concentracion: p.concentracion || '',
        forma_farmaceutica: p.forma_farmaceutica || '',
        laboratorio: p.laboratorio || '',
        registro_sanitario: p.registro_sanitario || '',
        cadena_frio: !!p.cadena_frio,
        es_medicamento: p.es_medicamento !== false,
      });
      setCostoEditable(p.costo_editable !== false);
    } catch (err) {
      setError(err.message || 'Error al cargar el producto');
      return;
    }
    setModalAbierto(true);
  }

  function cerrarModal() {
    if (guardando) return;
    setModalAbierto(false);
    setEditando(null);
    resetForm();
  }

  function setField(campo, valor) {
    setForm((prev) => ({ ...prev, [campo]: valor }));
  }

  async function guardar(event) {
    if (event) event.preventDefault();
    if (guardando) return;
    // Basic validation
    if (!form.nombre.trim()) { setErrorForm('El nombre es obligatorio.'); return; }
    if (!form.marca.trim()) { setErrorForm('La marca es obligatoria.'); return; }
    if (!form.presentacion.trim()) { setErrorForm('La presentación es obligatoria.'); return; }
    if (!form.precio_venta || Number(form.precio_venta) <= 0) { setErrorForm('El precio de venta debe ser mayor que cero.'); return; }
    if (!form.id_categoria) { setErrorForm('La categoría es obligatoria.'); return; }

    setGuardando(true);
    setErrorForm('');
    try {
      const payload = {
        nombre: form.nombre.trim(),
        marca: form.marca.trim(),
        presentacion: form.presentacion.trim(),
        precio_costo: form.precio_costo === '' ? 0 : Number(form.precio_costo),
        precio_venta: Number(form.precio_venta),
        controla_lote: form.controla_lote,
        stock_minimo: Number(form.stock_minimo) || 0,
        id_categoria: Number(form.id_categoria),
        precio_minimo_venta: form.precio_minimo_venta === '' ? null : Number(form.precio_minimo_venta),
        es_fraccionable: form.es_fraccionable,
        unidad_base: form.unidad_base.trim() || null,
        tipo_dispensacion: form.tipo_dispensacion,
        principio_activo: form.principio_activo.trim() || null,
        concentracion: form.concentracion.trim() || null,
        forma_farmaceutica: form.forma_farmaceutica.trim() || null,
        laboratorio: form.laboratorio.trim() || null,
        registro_sanitario: form.registro_sanitario.trim() || null,
        cadena_frio: form.cadena_frio,
        es_medicamento: form.es_medicamento,
      };
      if (editando) {
        await productosApi.modificar(editando.id_producto, payload);
      } else {
        await productosApi.crear(payload);
      }
      setModalAbierto(false);
      setEditando(null);
      resetForm();
      await cargar();
    } catch (err) {
      setErrorForm(err.message || 'Error al guardar el producto');
    } finally {
      setGuardando(false);
    }
  }

  async function deshabilitar(producto) {
    if (!window.confirm('¿Deseas deshabilitar este producto?')) return;
    setAccionId(producto.id_producto);
    try {
      await productosApi.deshabilitar(producto.id_producto, false);
      await cargar();
    } catch (err) {
      if (err.status === 409 && err.codigo === 50002) {
        if (window.confirm(err.message)) {
          try {
            await productosApi.deshabilitar(producto.id_producto, true);
            await cargar();
          } catch (err2) {
            setError(err2.message || 'Error al deshabilitar el producto');
          }
        }
      } else {
        setError(err.message || 'Error al deshabilitar el producto');
      }
    } finally {
      setAccionId(null);
    }
  }

  async function habilitar(producto) {
    setAccionId(producto.id_producto);
    try {
      await productosApi.habilitar(producto.id_producto);
      await cargar();
    } catch (err) {
      setError(err.message || 'Error al habilitar el producto');
    } finally {
      setAccionId(null);
    }
  }

  // Los deshabilitados aparecen primero para poder habilitarlos o corregirlos
  const filtrados = productos
    .filter((p) =>
      normalizar(p.nombre).includes(normalizar(busqueda.trim())) ||
      normalizar(p.marca || '').includes(normalizar(busqueda.trim())) ||
      normalizar(p.principio_activo || '').includes(normalizar(busqueda.trim()))
    )
    .sort((a, b) => {
      const da = a.estado === 'Habilitado' ? 1 : 0;
      const db = b.estado === 'Habilitado' ? 1 : 0;
      if (da !== db) return da - db;
      return normalizar(a.nombre).localeCompare(normalizar(b.nombre));
    });

  const ocupado = guardando || accionId !== null;

  if (cargando) return <p>Cargando productos...</p>;

  let mensajeVacio = 'No hay productos registrados.';
  if (filtrados.length === 0) {
    if (busqueda.trim()) mensajeVacio = 'Ningún producto coincide con la búsqueda.';
    else if (!mostrarDeshabilitados) mensajeVacio = 'No hay productos habilitados.';
  }

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Catálogo</p>
          <h1>Productos</h1>
          <p className="module-subtitle">Gestiona los productos del catálogo.</p>
        </div>
        <button type="button" className="btn btn-primary" onClick={abrirNueva} disabled={ocupado}>
          Nuevo producto
        </button>
      </div>

      {error && <p style={{ color: 'red' }}>Error: {error}</p>}
      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="busqueda">Buscar</label>
            <input
              id="busqueda"
              type="text"
              value={busqueda}
              onChange={(e) => setBusqueda(e.target.value)}
              placeholder="Nombre, marca o principio activo"
            />
          </div>
          <div className="form-group">
            <label htmlFor="filtro-categoria">Categoría</label>
            <select
              id="filtro-categoria"
              value={idCategoriaFiltro}
              onChange={(e) => setIdCategoriaFiltro(e.target.value)}
              disabled={ocupado}
            >
              <option value="">Todas</option>
              {categorias.map((c) => (
                <option key={c.id_categoria} value={c.id_categoria}>{c.nombre}</option>
              ))}
            </select>
          </div>
          <div className="form-group">
            <label>
              <input
                type="checkbox"
                checked={mostrarDeshabilitados}
                onChange={(e) => setMostrarDeshabilitados(e.target.checked)}
                disabled={ocupado}
              />{' '}
              Mostrar deshabilitados
            </label>
          </div>
          <button type="button" className="btn btn-outline" onClick={cargar} disabled={ocupado}>
            Buscar
          </button>
        </div>
      </div>

      <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
        <div className="table-scroll">
          <table className="data-table">
            <thead>
              <tr>
                <th>Nombre</th>
                <th>Marca</th>
                <th>Categoría</th>
                <th>Precio venta</th>
                <th>Stock disponible</th>
                <th>Estado</th>
                <th>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {filtrados.length === 0 && (
                <tr>
                  <td colSpan={7}>{mensajeVacio}</td>
                </tr>
              )}
              {filtrados.map((p) => (
                <tr
                  key={p.id_producto}
                  style={p.estado === 'Habilitado' ? undefined : { background: '#f6f2f0', color: '#8f8580' }}
                >
                  <td>{p.nombre}</td>
                  <td>{p.marca}</td>
                  <td>{p.categoria}</td>
                  <td>{p.precio_venta}</td>
                  <td>{p.stock_disponible}</td>
                  <td>
                    <span style={{ fontWeight: 700, color: p.estado === 'Habilitado' ? '#1a7f37' : '#b3261e' }}>
                      {p.estado}
                    </span>
                  </td>
                  <td className="cell-actions">
                    <button type="button" className="btn btn-outline" onClick={() => abrirEditar(p)} disabled={ocupado}>
                      Editar
                    </button>
                    {p.estado === 'Habilitado' ? (
                      <button type="button" className="btn btn-outline" onClick={() => deshabilitar(p)} disabled={ocupado}>
                        {accionId === p.id_producto ? 'Procesando...' : 'Deshabilitar'}
                      </button>
                    ) : (
                      <button type="button" className="btn btn-outline" onClick={() => habilitar(p)} disabled={ocupado}>
                        {accionId === p.id_producto ? 'Procesando...' : 'Habilitar'}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {modalAbierto && (
        <div
          role="dialog"
          aria-modal="true"
          style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)', display: 'flex', alignItems: 'center', justifyContent: 'center', overflowY: 'auto' }}
        >
          <div className="card" style={{ width: '100%', maxWidth: 720, maxHeight: '90vh', overflowY: 'auto', margin: '2rem 1rem' }}>
            <h2>{editando ? 'Editar producto' : 'Nuevo producto'}</h2>
            <form onSubmit={guardar}>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0.75rem' }}>
                <div className="form-group">
                  <label htmlFor="nombre">Nombre *</label>
                  <input id="nombre" ref={inputNombreRef} type="text" maxLength={NOMBRE_MAX} value={form.nombre} onChange={(e) => setField('nombre', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="marca">Marca *</label>
                  <input id="marca" type="text" maxLength={100} value={form.marca} onChange={(e) => setField('marca', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="presentacion">Presentación *</label>
                  <input id="presentacion" type="text" maxLength={100} value={form.presentacion} onChange={(e) => setField('presentacion', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="id_categoria">Categoría *</label>
                  <select id="id_categoria" value={form.id_categoria} onChange={(e) => setField('id_categoria', e.target.value)} disabled={guardando}>
                    <option value="">Seleccionar...</option>
                    {categorias.map((c) => (
                      <option key={c.id_categoria} value={c.id_categoria}>{c.nombre}</option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="precio_costo">Precio costo</label>
                  <input id="precio_costo" type="number" step="0.0001" min="0" value={form.precio_costo} onChange={(e) => setField('precio_costo', e.target.value)} disabled={guardando || (editando && !costoEditable)} />
                  {editando && !costoEditable && <span className="field-help" style={{ color: '#8a5a44' }}>No editable: el producto tiene recepciones.</span>}
                </div>
                <div className="form-group">
                  <label htmlFor="precio_venta">Precio venta *</label>
                  <input id="precio_venta" type="number" step="0.01" min="0.01" value={form.precio_venta} onChange={(e) => setField('precio_venta', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="precio_minimo_venta">Precio mínimo venta</label>
                  <input id="precio_minimo_venta" type="number" step="0.01" min="0" value={form.precio_minimo_venta} onChange={(e) => setField('precio_minimo_venta', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="stock_minimo">Stock mínimo</label>
                  <input id="stock_minimo" type="number" step="1" min="0" value={form.stock_minimo} onChange={(e) => setField('stock_minimo', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="tipo_dispensacion">Tipo dispensación</label>
                  <select id="tipo_dispensacion" value={form.tipo_dispensacion} onChange={(e) => setField('tipo_dispensacion', e.target.value)} disabled={guardando}>
                    {TIPOS_DISPENSACION.map((t) => (
                      <option key={t} value={t}>{t}</option>
                    ))}
                  </select>
                </div>
                <div className="form-group">
                  <label htmlFor="unidad_base">Unidad base</label>
                  <input id="unidad_base" type="text" maxLength={30} value={form.unidad_base} onChange={(e) => setField('unidad_base', e.target.value)} disabled={guardando || !form.es_fraccionable} />
                </div>
              </div>

              <div style={{ display: 'flex', gap: '1rem', flexWrap: 'wrap', marginTop: '0.75rem' }}>
                <label>
                  <input type="checkbox" checked={form.controla_lote} onChange={(e) => setField('controla_lote', e.target.checked)} disabled={guardando} />{' '}
                  Controla lote
                </label>
                <label>
                  <input type="checkbox" checked={form.es_fraccionable} onChange={(e) => setField('es_fraccionable', e.target.checked)} disabled={guardando} />{' '}
                  Fraccionable
                </label>
                <label>
                  <input type="checkbox" checked={form.cadena_frio} onChange={(e) => setField('cadena_frio', e.target.checked)} disabled={guardando} />{' '}
                  Cadena de frío
                </label>
                <label>
                  <input type="checkbox" checked={form.es_medicamento} onChange={(e) => setField('es_medicamento', e.target.checked)} disabled={guardando} />{' '}
                  Es medicamento
                </label>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '0.75rem', marginTop: '0.75rem' }}>
                <div className="form-group">
                  <label htmlFor="principio_activo">Principio activo</label>
                  <input id="principio_activo" type="text" maxLength={120} value={form.principio_activo} onChange={(e) => setField('principio_activo', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="concentracion">Concentración</label>
                  <input id="concentracion" type="text" maxLength={60} value={form.concentracion} onChange={(e) => setField('concentracion', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="forma_farmaceutica">Forma farmacéutica</label>
                  <input id="forma_farmaceutica" type="text" maxLength={60} value={form.forma_farmaceutica} onChange={(e) => setField('forma_farmaceutica', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="laboratorio">Laboratorio</label>
                  <input id="laboratorio" type="text" maxLength={100} value={form.laboratorio} onChange={(e) => setField('laboratorio', e.target.value)} disabled={guardando} />
                </div>
                <div className="form-group">
                  <label htmlFor="registro_sanitario">Registro sanitario</label>
                  <input id="registro_sanitario" type="text" maxLength={40} value={form.registro_sanitario} onChange={(e) => setField('registro_sanitario', e.target.value)} disabled={guardando} />
                </div>
              </div>

              {errorForm && <p style={{ color: 'red', marginTop: 8 }}>{errorForm}</p>}

              <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 12 }}>
                <button type="button" className="btn btn-outline" onClick={cerrarModal} disabled={guardando}>
                  Cancelar
                </button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>
                  {guardando ? 'Guardando...' : 'Guardar'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
