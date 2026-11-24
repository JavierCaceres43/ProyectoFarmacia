import { useEffect, useRef, useState } from 'react'
import { useAuth } from '../../../services/AuthProvider.jsx'
import {
  actualizarUsuario,
  crearUsuario,
  deshabilitarUsuario,
  habilitarUsuario,
  listarRoles,
  listarUsuarios,
  restablecerContrasena,
} from '../services/seguridadService.js'

const FORMULARIO_VACIO = {
  nombre: '',
  usuario: '',
  id_rol: '',
  contrasena: '',
  confirmacion: '',
}

const fechaHora = new Intl.DateTimeFormat('es', {
  dateStyle: 'medium',
  timeStyle: 'short',
})

function formatearFecha(valor) {
  if (!valor) return '—'
  const fecha = new Date(valor)
  return Number.isNaN(fecha.getTime()) ? String(valor) : fechaHora.format(fecha)
}

export default function Usuarios() {
  const { usuario: usuarioActual } = useAuth()
  const [usuarios, setUsuarios] = useState([])
  const [roles, setRoles] = useState([])
  const [estadoFiltro, setEstadoFiltro] = useState('')
  const [cargandoUsuarios, setCargandoUsuarios] = useState(true)
  const [cargandoRoles, setCargandoRoles] = useState(true)
  const [errorUsuarios, setErrorUsuarios] = useState('')
  const [errorRoles, setErrorRoles] = useState('')
  const [errorAccion, setErrorAccion] = useState('')
  const [mensaje, setMensaje] = useState('')
  const [recargaUsuarios, setRecargaUsuarios] = useState(0)
  const [recargaRoles, setRecargaRoles] = useState(0)
  const [modal, setModal] = useState(null)
  const [usuarioSeleccionado, setUsuarioSeleccionado] = useState(null)
  const [formulario, setFormulario] = useState(FORMULARIO_VACIO)
  const [errorModal, setErrorModal] = useState('')
  const [guardandoModal, setGuardandoModal] = useState(false)
  const [accionPendiente, setAccionPendiente] = useState('')
  const modalRef = useRef(null)
  const focoAnterior = useRef(null)

  useEffect(() => {
    let activo = true
    listarRoles()
      .then((datos) => {
        if (activo) setRoles(Array.isArray(datos) ? datos : [])
      })
      .catch((err) => {
        if (activo) setErrorRoles(err.message || 'No se pudieron cargar los roles.')
      })
      .finally(() => {
        if (activo) setCargandoRoles(false)
      })
    return () => { activo = false }
  }, [recargaRoles])

  useEffect(() => {
    let activo = true
    listarUsuarios(estadoFiltro)
      .then((datos) => {
        if (activo) setUsuarios(Array.isArray(datos) ? datos : [])
      })
      .catch((err) => {
        if (activo) setErrorUsuarios(err.message || 'No se pudieron cargar los usuarios.')
      })
      .finally(() => {
        if (activo) setCargandoUsuarios(false)
      })
    return () => { activo = false }
  }, [estadoFiltro, recargaUsuarios])

  useEffect(() => {
    if (!modal) {
      if (focoAnterior.current?.isConnected) focoAnterior.current.focus()
      focoAnterior.current = null
      return undefined
    }

    const contenedor = modalRef.current
    if (!contenedor) return undefined

    const obtenerEnfocables = () => Array.from(contenedor.querySelectorAll(
      'button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), a[href], [tabindex]:not([tabindex="-1"])',
    ))

    if (!contenedor.contains(document.activeElement)) obtenerEnfocables()[0]?.focus()

    const contenerFoco = (event) => {
      if (event.key !== 'Tab') return
      const enfocables = obtenerEnfocables()
      const primero = enfocables[0]
      const ultimo = enfocables.at(-1)
      if (!primero || !ultimo) return

      if (event.shiftKey && (document.activeElement === primero || !contenedor.contains(document.activeElement))) {
        event.preventDefault()
        ultimo.focus()
      } else if (!event.shiftKey && (document.activeElement === ultimo || !contenedor.contains(document.activeElement))) {
        event.preventDefault()
        primero.focus()
      }
    }

    document.addEventListener('keydown', contenerFoco)
    return () => document.removeEventListener('keydown', contenerFoco)
  }, [modal])

  useEffect(() => {
    if (!modal) return undefined
    const cerrarConEscape = (event) => {
      if (event.key === 'Escape' && !guardandoModal) setModal(null)
    }
    document.addEventListener('keydown', cerrarConEscape)
    return () => document.removeEventListener('keydown', cerrarConEscape)
  }, [modal, guardandoModal])

  const recargarUsuarios = () => {
    setCargandoUsuarios(true)
    setErrorUsuarios('')
    setRecargaUsuarios((valor) => valor + 1)
  }

  const cambiarCampo = (event) => {
    const { name, value } = event.target
    setFormulario((actual) => ({ ...actual, [name]: value }))
    setErrorModal('')
  }

  const abrirCrear = () => {
    focoAnterior.current = document.activeElement
    setUsuarioSeleccionado(null)
    setFormulario(FORMULARIO_VACIO)
    setErrorModal('')
    setModal('crear')
  }

  const abrirEditar = (usuario) => {
    focoAnterior.current = document.activeElement
    const rolActual = roles.find((rol) => rol.nombre === usuario.rol)
    setUsuarioSeleccionado(usuario)
    setFormulario({
      ...FORMULARIO_VACIO,
      nombre: usuario.nombre || '',
      id_rol: String(rolActual?.id_rol ?? usuario.id_rol ?? ''),
    })
    setErrorModal('')
    setModal('editar')
  }

  const abrirContrasena = (usuario) => {
    focoAnterior.current = document.activeElement
    setUsuarioSeleccionado(usuario)
    setFormulario(FORMULARIO_VACIO)
    setErrorModal('')
    setModal('contrasena')
  }

  const guardarModal = async (event) => {
    event.preventDefault()
    setErrorModal('')
    if (formulario.contrasena !== formulario.confirmacion) {
      setErrorModal('La confirmación no coincide con la nueva contraseña.')
      return
    }

    setGuardandoModal(true)
    try {
      if (modal === 'crear') {
        await crearUsuario({
          nombre: formulario.nombre,
          usuario: formulario.usuario,
          contrasena: formulario.contrasena,
          id_rol: Number(formulario.id_rol),
        })
        setMensaje('El usuario se creó correctamente.')
      } else if (modal === 'editar') {
        await actualizarUsuario(usuarioSeleccionado.id_usuario, {
          nombre: formulario.nombre,
          id_rol: Number(formulario.id_rol),
        })
        setMensaje('El usuario se actualizó correctamente.')
      } else if (modal === 'contrasena') {
        if (!window.confirm(`¿Restablecer la contraseña de ${usuarioSeleccionado.usuario}?`)) return
        await restablecerContrasena(usuarioSeleccionado.id_usuario, formulario.contrasena)
        setMensaje('La contraseña se restableció correctamente.')
      }
      setErrorAccion('')
      setModal(null)
      recargarUsuarios()
    } catch (err) {
      setErrorModal(err.message || 'No se pudo completar la acción.')
    } finally {
      setGuardandoModal(false)
    }
  }

  const cambiarEstado = async (usuario) => {
    const deshabilitando = usuario.estado === 'Habilitado'
    const esPropia = Number(usuario.id_usuario) === Number(usuarioActual?.id_usuario)
    let confirmacion = `¿${deshabilitando ? 'Deshabilitar' : 'Habilitar'} a ${usuario.usuario}?`
    if (deshabilitando && esPropia) {
      confirmacion = 'Está a punto de deshabilitar su propia cuenta. La sesión puede finalizar y necesitará que otra persona la habilite. ¿Desea continuar?'
    }
    if (!window.confirm(confirmacion)) return

    setAccionPendiente(String(usuario.id_usuario))
    setErrorAccion('')
    setMensaje('')
    try {
      if (deshabilitando) await deshabilitarUsuario(usuario.id_usuario)
      else await habilitarUsuario(usuario.id_usuario)
      setMensaje(`El usuario ${usuario.usuario} se ${deshabilitando ? 'deshabilitó' : 'habilitó'} correctamente.`)
      recargarUsuarios()
    } catch (err) {
      setErrorAccion(err.message || 'No se pudo cambiar el estado del usuario.')
    } finally {
      setAccionPendiente('')
    }
  }

  const tituloModal = modal === 'crear'
    ? 'Nuevo usuario'
    : modal === 'editar'
      ? 'Editar usuario'
      : 'Restablecer contraseña'

  const rolesNoDisponibles = cargandoRoles || Boolean(errorRoles) || roles.length === 0

  return (
    <div className="module-page seguridad-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Seguridad</p>
          <h1>Usuarios</h1>
          <p className="module-subtitle">Administre las cuentas de acceso al sistema.</p>
        </div>
        <button
          type="button"
          className="btn btn-primary"
          onClick={abrirCrear}
          disabled={rolesNoDisponibles || guardandoModal}
        >
          Nuevo usuario
        </button>
      </div>

      {errorRoles && (
        <div className="alert alert-error" role="alert">
          <p>No se pudieron cargar los roles necesarios para crear o editar usuarios: {errorRoles}</p>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => {
              setCargandoRoles(true)
              setErrorRoles('')
              setRecargaRoles((valor) => valor + 1)
            }}
          >
            Reintentar roles
          </button>
        </div>
      )}
      {mensaje && <div className="alert alert-success" role="status">{mensaje}</div>}
      {errorAccion && <div className="alert alert-error" role="alert">{errorAccion}</div>}

      <div className="toolbar">
        <div className="toolbar-group">
          <div className="form-group filter-field">
            <label htmlFor="filtro-estado-usuario">Estado</label>
            <select
              id="filtro-estado-usuario"
              value={estadoFiltro}
              onChange={(event) => {
                setCargandoUsuarios(true)
                setErrorUsuarios('')
                setEstadoFiltro(event.target.value)
              }}
            >
              <option value="">Todos los estados</option>
              <option value="Habilitado">Habilitado</option>
              <option value="Deshabilitado">Deshabilitado</option>
            </select>
          </div>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => recargarUsuarios()}
            disabled={cargandoUsuarios}
          >
            Actualizar
          </button>
        </div>
      </div>

      {cargandoUsuarios ? (
        <div className="loading-state" role="status">Cargando usuarios...</div>
      ) : errorUsuarios ? (
        <div className="alert alert-error" role="alert">
          <p>{errorUsuarios}</p>
          <button type="button" className="btn btn-outline" onClick={() => recargarUsuarios()}>
            Reintentar
          </button>
        </div>
      ) : usuarios.length === 0 ? (
        <div className="empty-state">No hay usuarios para el filtro seleccionado.</div>
      ) : (
        <div className="table-card">
          <div className="table-scroll">
            <table className="data-table">
              <caption className="module-sr-only">Cuentas de usuario registradas</caption>
              <thead>
                <tr>
                  <th scope="col">Usuario</th>
                  <th scope="col">Nombre</th>
                  <th scope="col">Rol</th>
                  <th scope="col">Estado</th>
                  <th scope="col">Bloqueo temporal</th>
                  <th scope="col">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {usuarios.map((usuario) => {
                  const habilitado = usuario.estado === 'Habilitado'
                  const esPropia = Number(usuario.id_usuario) === Number(usuarioActual?.id_usuario)
                  return (
                    <tr key={usuario.id_usuario}>
                      <td>
                        <strong>{usuario.usuario}</strong>
                        {esPropia && <small className="account-current">Esta sesión</small>}
                      </td>
                      <td>{usuario.nombre}</td>
                      <td>{usuario.rol || 'Sin rol'}</td>
                      <td>
                        <span className={`badge ${habilitado ? 'badge-success' : 'badge-danger'}`}>
                          {usuario.estado || 'Sin estado'}
                        </span>
                      </td>
                      <td>
                        {usuario.bloqueado_hasta ? (
                          <div className="lock-status">
                            <span className="badge badge-warning">Bloqueado</span>
                            <small>Hasta {formatearFecha(usuario.bloqueado_hasta)}</small>
                          </div>
                        ) : '—'}
                      </td>
                      <td>
                        <div className="actions user-actions">
                          <button
                            type="button"
                            className="btn btn-outline btn-small"
                            onClick={() => abrirEditar(usuario)}
                            disabled={rolesNoDisponibles || guardandoModal || Boolean(accionPendiente)}
                          >
                            Editar
                          </button>
                          <button
                            type="button"
                            className="btn btn-outline btn-small"
                            onClick={() => cambiarEstado(usuario)}
                            disabled={guardandoModal || Boolean(accionPendiente)}
                          >
                            {accionPendiente === String(usuario.id_usuario) ? 'Procesando...' : habilitado ? 'Deshabilitar' : 'Habilitar'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-outline btn-small"
                            onClick={() => abrirContrasena(usuario)}
                            disabled={guardandoModal || Boolean(accionPendiente)}
                          >
                            Restablecer contraseña
                          </button>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {modal && (
        <div
          className="modal-backdrop"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget && !guardandoModal) setModal(null)
          }}
        >
          <section
            ref={modalRef}
            className="modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="usuario-modal-titulo"
            aria-describedby="usuario-modal-descripcion"
          >
            <div className="modal-header">
              <div>
                <h2 id="usuario-modal-titulo">{tituloModal}</h2>
                <p id="usuario-modal-descripcion">
                  {modal === 'contrasena' ? 'Defina una contraseña temporal para esta cuenta.' : 'Complete la información de la cuenta.'}
                </p>
              </div>
              <button type="button" className="modal-close" aria-label="Cerrar" onClick={() => setModal(null)} disabled={guardandoModal}>
                ×
              </button>
            </div>
            <form onSubmit={guardarModal}>
              {errorModal && <div className="alert alert-error" role="alert">{errorModal}</div>}
              {modal === 'crear' && (
                <>
                  <div className="form-group">
                    <label htmlFor="nuevo-usuario-nombre">Nombre completo</label>
                    <input id="nuevo-usuario-nombre" name="nombre" type="text" value={formulario.nombre} onChange={cambiarCampo} autoComplete="name" maxLength={100} required autoFocus />
                  </div>
                  <div className="form-group">
                    <label htmlFor="nuevo-usuario-login">Usuario</label>
                    <input id="nuevo-usuario-login" name="usuario" type="text" value={formulario.usuario} onChange={cambiarCampo} autoComplete="off" maxLength={50} required />
                  </div>
                  <div className="form-group">
                    <label htmlFor="nuevo-usuario-rol">Rol</label>
                    <select id="nuevo-usuario-rol" name="id_rol" value={formulario.id_rol} onChange={cambiarCampo} required>
                      <option value="">Seleccione un rol</option>
                      {roles.map((rol) => <option key={rol.id_rol} value={rol.id_rol}>{rol.nombre}</option>)}
                    </select>
                  </div>
                </>
              )}
              {modal === 'editar' && (
                <>
                  <p className="field-help">Usuario: <strong>{usuarioSeleccionado?.usuario}</strong></p>
                  <div className="form-group">
                    <label htmlFor="editar-usuario-nombre">Nombre completo</label>
                    <input id="editar-usuario-nombre" name="nombre" type="text" value={formulario.nombre} onChange={cambiarCampo} autoComplete="name" maxLength={100} required autoFocus />
                  </div>
                  <div className="form-group">
                    <label htmlFor="editar-usuario-rol">Rol</label>
                    <select id="editar-usuario-rol" name="id_rol" value={formulario.id_rol} onChange={cambiarCampo} required>
                      <option value="">Seleccione un rol</option>
                      {roles.map((rol) => <option key={rol.id_rol} value={rol.id_rol}>{rol.nombre}</option>)}
                    </select>
                  </div>
                </>
              )}
              {modal === 'contrasena' && (
                <>
                  <p className="field-help">Usuario: <strong>{usuarioSeleccionado?.usuario}</strong></p>
                  <div className="form-group">
                    <label htmlFor="restablecer-contrasena">Nueva contraseña</label>
                    <input id="restablecer-contrasena" name="contrasena" type="password" value={formulario.contrasena} onChange={cambiarCampo} autoComplete="new-password" minLength={8} maxLength={128} required autoFocus />
                    <small className="field-help">Use entre 8 y 128 caracteres.</small>
                  </div>
                  <div className="form-group">
                    <label htmlFor="restablecer-contrasena-confirmacion">Confirmar contraseña</label>
                    <input id="restablecer-contrasena-confirmacion" name="confirmacion" type="password" value={formulario.confirmacion} onChange={cambiarCampo} autoComplete="new-password" minLength={8} maxLength={128} required />
                  </div>
                </>
              )}
              {modal === 'crear' && (
                <>
                  <div className="form-group">
                    <label htmlFor="nuevo-usuario-contrasena">Contraseña</label>
                    <input id="nuevo-usuario-contrasena" name="contrasena" type="password" value={formulario.contrasena} onChange={cambiarCampo} autoComplete="new-password" minLength={8} maxLength={128} required />
                    <small className="field-help">Use entre 8 y 128 caracteres.</small>
                  </div>
                  <div className="form-group">
                    <label htmlFor="nuevo-usuario-confirmacion">Confirmar contraseña</label>
                    <input id="nuevo-usuario-confirmacion" name="confirmacion" type="password" value={formulario.confirmacion} onChange={cambiarCampo} autoComplete="new-password" minLength={8} maxLength={128} required />
                  </div>
                </>
              )}
              <div className="modal-actions">
                <button type="button" className="btn btn-outline" onClick={() => setModal(null)} disabled={guardandoModal}>Cancelar</button>
                <button type="submit" className="btn btn-primary" disabled={guardandoModal}>
                  {guardandoModal ? 'Guardando...' : modal === 'contrasena' ? 'Restablecer contraseña' : 'Guardar usuario'}
                </button>
              </div>
            </form>
          </section>
        </div>
      )}
    </div>
  )
}
