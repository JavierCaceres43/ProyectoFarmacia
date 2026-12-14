import { useEffect, useRef, useState } from 'react'
import {
  activarCampana,
  finalizarCampana,
  listarCampanas,
  modificarCampana,
  registrarCampana,
} from '../services/promocionesService.js'

const NOMBRE_MAX = 100
const TIPO_MAX = 40
const MOTIVO_MAX = 200

const ESTADOS = ['Pendiente', 'Vigente', 'Finalizada', 'Desactivada']

const formularioVacio = {
  nombre: '',
  tipo: 'Descuento',
  fecha_inicio: '',
  fecha_fin: '',
}

function claseEstado(estado) {
  if (estado === 'Vigente') return 'badge badge-success'
  if (estado === 'Pendiente') return 'badge badge-warning'
  if (estado === 'Desactivada') return 'badge badge-danger'
  return 'badge'
}

function fechaCorta(valor) {
  if (!valor) return '—'
  const iso = String(valor).slice(0, 10)
  const [anio, mes, dia] = iso.split('-')
  return dia && mes && anio ? `${dia}/${mes}/${anio}` : iso
}

function fechaISO(valor) {
  if (!valor) return ''
  return String(valor).slice(0, 10)
}

export default function Campanas() {
  const [campanas, setCampanas] = useState([])
  const [filtroEstado, setFiltroEstado] = useState('')
  const [cargando, setCargando] = useState(true)
  const [recargando, setRecargando] = useState(false)
  const [error, setError] = useState('')
  const [mostrarFormulario, setMostrarFormulario] = useState(false)
  const [form, setForm] = useState(formularioVacio)
  const [guardando, setGuardando] = useState(false)
  const [formError, setFormError] = useState('')
  const [modal, setModal] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [errorModal, setErrorModal] = useState('')
  const [accionId, setAccionId] = useState(null)
  const [editando, setEditando] = useState(null)
  const [editForm, setEditForm] = useState(formularioVacio)
  const [editError, setEditError] = useState('')
  const primerCampoRef = useRef(null)
  const primeraCarga = useRef(true)

  const cargar = async (primera = false) => {
    if (primera) setCargando(true)
    else setRecargando(true)
    setError('')
    try {
      const datos = await listarCampanas({ estado: filtroEstado })
      setCampanas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err.message || 'No se pudieron cargar las campañas.')
    } finally {
      setCargando(false)
      setRecargando(false)
    }
  }

  useEffect(() => {
    cargar(primeraCarga.current)
    primeraCarga.current = false
  }, [filtroEstado])

  useEffect(() => {
    if (!modal && !mostrarFormulario && !editando) return undefined
    const timer = setTimeout(() => primerCampoRef.current?.focus(), 0)
    const alPresionar = (event) => {
      if (event.key === 'Escape' && !guardando) cerrarTodo()
    }
    window.addEventListener('keydown', alPresionar)
    return () => {
      clearTimeout(timer)
      window.removeEventListener('keydown', alPresionar)
    }
  }, [modal, mostrarFormulario, editando, guardando])

  function cerrarTodo() {
    if (guardando) return
    setModal(null)
    setMotivo('')
    setErrorModal('')
    setMostrarFormulario(false)
    setForm(formularioVacio)
    setFormError('')
    setAccionId(null)
    setEditando(null)
    setEditForm(formularioVacio)
    setEditError('')
  }

  const cambiarCampo = (e) => {
    const { name, value } = e.target
    setForm((actual) => ({ ...actual, [name]: value }))
    setFormError('')
  }

  const crear = async (e) => {
    e.preventDefault()
    if (guardando) return
    setFormError('')
    if (!form.fecha_inicio || !form.fecha_fin) {
      setFormError('Las fechas de inicio y fin son obligatorias.')
      return
    }
    if (form.fecha_fin < form.fecha_inicio) {
      setFormError('La fecha de fin no puede ser anterior a la de inicio.')
      return
    }
    setGuardando(true)
    try {
      await registrarCampana({
        nombre: form.nombre.trim(),
        tipo: form.tipo.trim(),
        fecha_inicio: form.fecha_inicio,
        fecha_fin: form.fecha_fin,
      })
      setForm(formularioVacio)
      setMostrarFormulario(false)
      await cargar()
    } catch (err) {
      setFormError(err.message || 'No se pudo registrar la campaña.')
    } finally {
      setGuardando(false)
    }
  }

  const activar = async (campana) => {
    const aviso = campana.productos_asignados === 0
      ? '\n\nAtención: la campaña todavía no tiene productos asignados y la activación puede rechazarse.'
      : ''
    if (!window.confirm(`¿Activar la campaña "${campana.nombre}"?${aviso}`)) return
    setAccionId(campana.id_campana)
    setError('')
    try {
      await activarCampana(campana.id_campana)
      await cargar()
    } catch (err) {
      setError(err.message || 'No se pudo activar la campaña.')
    } finally {
      setAccionId(null)
    }
  }

  function abrirModal(campana, tipo) {
    setAccionId(campana.id_campana)
    setMotivo('')
    setErrorModal('')
    setModal({ tipo, campana })
  }

  const guardarModal = async (e) => {
    e.preventDefault()
    if (guardando) return
    setGuardando(true)
    setErrorModal('')
    try {
      await finalizarCampana(accionId, {
        desactivar: modal.tipo === 'desactivar',
        motivo: motivo.trim(),
      })
      setModal(null)
      setMotivo('')
      setAccionId(null)
      await cargar()
    } catch (err) {
      setErrorModal(err.message || 'No se pudo actualizar la campaña.')
    } finally {
      setGuardando(false)
    }
  }

  function abrirEditar(campana) {
    setEditando(campana)
    setEditForm({
      nombre: campana.nombre ?? '',
      tipo: campana.tipo ?? '',
      fecha_inicio: fechaISO(campana.fecha_inicio),
      fecha_fin: fechaISO(campana.fecha_fin),
    })
    setEditError('')
  }

  const cambiarCampoEdit = (e) => {
    const { name, value } = e.target
    setEditForm((actual) => ({ ...actual, [name]: value }))
    setEditError('')
  }

  const guardarEditar = async (e) => {
    e.preventDefault()
    if (guardando || !editando) return
    const vigente = editando.estado === 'Vigente'
    const nombre = editForm.nombre.trim()
    const tipo = editForm.tipo.trim()
    const fechaInicio = editForm.fecha_inicio
    const fechaFin = editForm.fecha_fin
    if (!nombre) { setEditError('El nombre de la campaña es obligatorio.'); return }
    if (!tipo) { setEditError('El tipo de campaña es obligatorio.'); return }
    if (!fechaInicio || !fechaFin) { setEditError('Las fechas de inicio y fin son obligatorias.'); return }
    if (fechaFin < fechaInicio) { setEditError('La fecha de fin no puede ser anterior a la de inicio.'); return }
    if (vigente && fechaFin < fechaISO(editando.fecha_fin)) {
      setEditError('Una campaña vigente no puede reducir su fecha de fin.')
      return
    }
    setGuardando(true)
    setEditError('')
    try {
      await modificarCampana(editando.id_campana, vigente
        ? { nombre: editando.nombre, tipo: editando.tipo, fecha_inicio: fechaISO(editando.fecha_inicio), fecha_fin: fechaFin }
        : { nombre, tipo, fecha_inicio: fechaInicio, fecha_fin: fechaFin })
      setEditando(null)
      setEditForm(formularioVacio)
      await cargar()
    } catch (err) {
      setEditError(err.message || 'No se pudo modificar la campaña.')
    } finally {
      setGuardando(false)
    }
  }

  const ocupado = guardando || accionId !== null

  return (
    <div className="module-page">
      <div className="module-header">
        <div>
          <p className="module-kicker">Promociones y descuentos</p>
          <h1>Campañas</h1>
          <p className="module-subtitle">Cree campañas, actívelas cuando estén listas y finalícelas o desactívelas.</p>
        </div>
        <button
          type="button"
          className="btn btn-primary"
          onClick={() => {
            setMostrarFormulario((v) => !v)
            setFormError('')
          }}
          disabled={ocupado}
        >
          {mostrarFormulario ? 'Cancelar' : 'Nueva campaña'}
        </button>
      </div>

      {error && <div className="alert alert-error" role="alert">{error}</div>}

      {mostrarFormulario && (
        <div className="card form-card" style={{ marginBottom: '20px' }}>
          <form onSubmit={crear}>
            <div className="form-grid">
              <div className="form-group">
                <label htmlFor="nombre">Nombre *</label>
                <input
                  ref={primerCampoRef}
                  id="nombre"
                  name="nombre"
                  type="text"
                  value={form.nombre}
                  onChange={cambiarCampo}
                  required
                  maxLength={NOMBRE_MAX}
                  disabled={guardando}
                />
              </div>
              <div className="form-group">
                <label htmlFor="tipo">Tipo *</label>
                <input
                  id="tipo"
                  name="tipo"
                  type="text"
                  value={form.tipo}
                  onChange={cambiarCampo}
                  required
                  maxLength={TIPO_MAX}
                  disabled={guardando}
                  list="tipos-campana"
                />
                <datalist id="tipos-campana">
                  <option value="Descuento" />
                  <option value="General" />
                  <option value="2x1" />
                  <option value="Combo" />
                </datalist>
              </div>
              <div className="form-group">
                <label htmlFor="fecha_inicio">Fecha inicio *</label>
                <input
                  id="fecha_inicio"
                  name="fecha_inicio"
                  type="date"
                  value={form.fecha_inicio}
                  onChange={cambiarCampo}
                  required
                  disabled={guardando}
                />
              </div>
              <div className="form-group">
                <label htmlFor="fecha_fin">Fecha fin *</label>
                <input
                  id="fecha_fin"
                  name="fecha_fin"
                  type="date"
                  value={form.fecha_fin}
                  onChange={cambiarCampo}
                  required
                  disabled={guardando}
                />
              </div>
            </div>
            {formError && <div className="alert alert-error" role="alert" style={{ marginTop: '12px' }}>{formError}</div>}
            <div className="modal-actions">
              <button type="submit" className="btn btn-primary" disabled={guardando}>
                {guardando ? 'Guardando...' : 'Registrar campaña'}
              </button>
            </div>
          </form>
        </div>
      )}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group">
            <label htmlFor="filtro-estado">Estado</label>
            <select
              id="filtro-estado"
              value={filtroEstado}
              onChange={(e) => setFiltroEstado(e.target.value)}
              disabled={cargando || recargando}
            >
              <option value="">Todos</option>
              {ESTADOS.map((estado) => (
                <option key={estado} value={estado}>{estado}</option>
              ))}
            </select>
          </div>
        </div>
      </div>

      {recargando && <p style={{ color: '#8a5a44' }}>Actualizando...</p>}

      {cargando ? (
        <div className="loading-state" role="status">Cargando campañas...</div>
      ) : campanas.length === 0 ? (
        <div className="empty-state">
          {filtroEstado ? `No hay campañas en estado ${filtroEstado}.` : 'No hay campañas registradas.'}
        </div>
      ) : (
        <div className="card table-card" style={{ opacity: recargando ? 0.6 : 1 }}>
          <div className="table-scroll">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Nombre</th>
                  <th scope="col">Tipo</th>
                  <th scope="col">Vigencia</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Promociones</th>
                  <th scope="col">Productos</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {campanas.map((c) => (
                  <tr key={c.id_campana}>
                    <td>{c.nombre}</td>
                    <td>{c.tipo}</td>
                    <td>{fechaCorta(c.fecha_inicio)} al {fechaCorta(c.fecha_fin)}</td>
                    <td><span className={claseEstado(c.estado)}>{c.estado}</span></td>
                    <td>{c.promociones} ({c.promociones_activas} activas)</td>
                    <td>{c.productos_asignados}</td>
                    <td>
                      <div className="cell-actions">
                        {c.estado === 'Pendiente' && (
                          <button
                            type="button"
                            className="btn btn-small"
                            onClick={() => activar(c)}
                            disabled={ocupado}
                          >
                            {accionId === c.id_campana && !modal ? 'Activando...' : 'Activar'}
                          </button>
                        )}
                        {(c.estado === 'Pendiente' || c.estado === 'Vigente') && (
                          <>
                            <button
                              type="button"
                              className="btn btn-small btn-outline"
                              onClick={() => abrirEditar(c)}
                              disabled={ocupado}
                            >
                              Editar
                            </button>
                            <button
                              type="button"
                              className="btn btn-small btn-outline"
                              onClick={() => abrirModal(c, 'finalizar')}
                              disabled={ocupado}
                            >
                              Finalizar
                            </button>
                            <button
                              type="button"
                              className="btn btn-small btn-danger"
                              onClick={() => abrirModal(c, 'desactivar')}
                              disabled={ocupado}
                            >
                              Desactivar
                            </button>
                          </>
                        )}
                        {(c.estado === 'Finalizada' || c.estado === 'Desactivada') && (
                          <span style={{ color: '#8a5a44' }}>Sin acciones</span>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modal && (
        <div
          className="modal-backdrop"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget && !guardando) cerrarTodo()
          }}
        >
          <section className="modal" role="dialog" aria-modal="true" aria-labelledby="campana-modal-titulo">
            <div className="modal-header">
              <div>
                <h2 id="campana-modal-titulo">
                  {modal.tipo === 'desactivar' ? 'Desactivar campaña' : 'Finalizar campaña'}
                </h2>
                <p>
                  {modal.tipo === 'desactivar'
                    ? `La campaña "${modal.campana.nombre}" se detiene antes de tiempo. Indique el motivo.`
                    : `La campaña "${modal.campana.nombre}" se marca como finalizada.`}
                </p>
              </div>
              <button
                type="button"
                className="modal-close"
                aria-label="Cerrar"
                onClick={cerrarTodo}
                disabled={guardando}
              >
                ×
              </button>
            </div>

            <form onSubmit={guardarModal}>
              {errorModal && <div className="alert alert-error" role="alert">{errorModal}</div>}
              <div className="form-group">
                <label htmlFor="motivo">
                  Motivo {modal.tipo === 'desactivar' ? '*' : '(opcional)'}
                </label>
                <textarea
                  ref={primerCampoRef}
                  id="motivo"
                  rows={3}
                  maxLength={MOTIVO_MAX}
                  value={motivo}
                  onChange={(e) => setMotivo(e.target.value)}
                  disabled={guardando}
                  required={modal.tipo === 'desactivar'}
                />
              </div>
              <div className="modal-actions">
                <button type="button" className="btn btn-outline" onClick={cerrarTodo} disabled={guardando}>
                  Cancelar
                </button>
                <button
                  type="submit"
                  className={modal.tipo === 'desactivar' ? 'btn btn-danger' : 'btn btn-primary'}
                  disabled={guardando}
                >
                  {guardando
                    ? 'Guardando...'
                    : modal.tipo === 'desactivar' ? 'Desactivar' : 'Finalizar'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}

      {editando && (
        <div
          className="modal-backdrop"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget && !guardando) cerrarTodo()
          }}
        >
          <section className="modal" role="dialog" aria-modal="true" aria-labelledby="campana-edit-titulo">
            <div className="modal-header">
              <div>
                <h2 id="campana-edit-titulo">Editar campaña</h2>
                <p>
                  {editando.estado === 'Vigente'
                    ? `Campaña vigente "${editando.nombre}". Solo puede ampliar la fecha de fin.`
                    : `Campaña pendiente "${editando.nombre}". Puede modificar sus datos.`}
                </p>
              </div>
              <button
                type="button"
                className="modal-close"
                aria-label="Cerrar"
                onClick={cerrarTodo}
                disabled={guardando}
              >
                ×
              </button>
            </div>

            <form onSubmit={guardarEditar}>
              {editError && <div className="alert alert-error" role="alert">{editError}</div>}
              <div className="form-grid">
                <div className="form-group">
                  <label htmlFor="edit-nombre">Nombre *</label>
                  <input
                    ref={primerCampoRef}
                    id="edit-nombre"
                    name="nombre"
                    type="text"
                    value={editForm.nombre}
                    onChange={cambiarCampoEdit}
                    required
                    maxLength={NOMBRE_MAX}
                    disabled={guardando || editando.estado === 'Vigente'}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="edit-tipo">Tipo *</label>
                  <input
                    id="edit-tipo"
                    name="tipo"
                    type="text"
                    value={editForm.tipo}
                    onChange={cambiarCampoEdit}
                    required
                    maxLength={TIPO_MAX}
                    disabled={guardando || editando.estado === 'Vigente'}
                    list="tipos-campana-edit"
                  />
                  <datalist id="tipos-campana-edit">
                    <option value="Descuento" />
                    <option value="General" />
                    <option value="2x1" />
                    <option value="Combo" />
                  </datalist>
                </div>
                <div className="form-group">
                  <label htmlFor="edit-fecha_inicio">Fecha inicio *</label>
                  <input
                    id="edit-fecha_inicio"
                    name="fecha_inicio"
                    type="date"
                    value={editForm.fecha_inicio}
                    onChange={cambiarCampoEdit}
                    required
                    disabled={guardando || editando.estado === 'Vigente'}
                  />
                </div>
                <div className="form-group">
                  <label htmlFor="edit-fecha_fin">Fecha fin *</label>
                  <input
                    id="edit-fecha_fin"
                    name="fecha_fin"
                    type="date"
                    value={editForm.fecha_fin}
                    onChange={cambiarCampoEdit}
                    required
                    disabled={guardando}
                    min={editando.estado === 'Vigente' ? fechaISO(editando.fecha_fin) : editForm.fecha_inicio}
                  />
                </div>
              </div>
              <div className="modal-actions">
                <button type="button" className="btn btn-outline" onClick={cerrarTodo} disabled={guardando}>
                  Cancelar
                </button>
                <button type="submit" className="btn btn-primary" disabled={guardando}>
                  {guardando ? 'Guardando...' : 'Guardar cambios'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
    </div>
  )
}
