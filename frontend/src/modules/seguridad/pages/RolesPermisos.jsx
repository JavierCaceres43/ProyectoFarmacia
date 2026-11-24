import { useEffect, useState } from 'react'
import {
  crearRol,
  guardarPermisosRol,
  listarPermisos,
  listarPermisosRol,
  listarRoles,
} from '../services/seguridadService.js'

export default function RolesPermisos() {
  const [roles, setRoles] = useState([])
  const [permisos, setPermisos] = useState([])
  const [rolSeleccionado, setRolSeleccionado] = useState(null)
  const [seleccionados, setSeleccionados] = useState(new Set())
  const [nombreRol, setNombreRol] = useState('')
  const [cargandoRoles, setCargandoRoles] = useState(true)
  const [cargandoPermisos, setCargandoPermisos] = useState(true)
  const [cargandoAsignados, setCargandoAsignados] = useState(false)
  const [errorRoles, setErrorRoles] = useState('')
  const [errorPermisos, setErrorPermisos] = useState('')
  const [errorAsignados, setErrorAsignados] = useState('')
  const [errorGuardar, setErrorGuardar] = useState('')
  const [errorCrear, setErrorCrear] = useState('')
  const [exitoCrear, setExitoCrear] = useState('')
  const [exitoGuardar, setExitoGuardar] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [creandoRol, setCreandoRol] = useState(false)
  const [recargaRoles, setRecargaRoles] = useState(0)
  const [recargaPermisos, setRecargaPermisos] = useState(0)
  const [recargaAsignados, setRecargaAsignados] = useState(0)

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
    listarPermisos()
      .then((datos) => {
        if (activo) setPermisos(Array.isArray(datos) ? datos : [])
      })
      .catch((err) => {
        if (activo) setErrorPermisos(err.message || 'No se pudieron cargar los permisos.')
      })
      .finally(() => {
        if (activo) setCargandoPermisos(false)
      })
    return () => { activo = false }
  }, [recargaPermisos])

  useEffect(() => {
    if (!rolSeleccionado) return undefined
    let activo = true
    listarPermisosRol(rolSeleccionado)
      .then((datos) => {
        if (!activo) return
        const lista = Array.isArray(datos) ? datos : []
        setSeleccionados(new Set(lista.map((permiso) => Number(permiso.id_permiso))))
      })
      .catch((err) => {
        if (activo) {
          setSeleccionados(new Set())
          setErrorAsignados(err.message || 'No se pudieron cargar los permisos asignados.')
        }
      })
      .finally(() => {
        if (activo) setCargandoAsignados(false)
      })
    return () => { activo = false }
  }, [rolSeleccionado, recargaAsignados])

  const seleccionarRol = (id) => {
    setRolSeleccionado(id)
    setCargandoAsignados(Boolean(id))
    setErrorAsignados('')
    setErrorGuardar('')
    setExitoGuardar('')
    if (!id) setSeleccionados(new Set())
  }

  const registrarRol = async (event) => {
    event.preventDefault()
    setCreandoRol(true)
    setErrorCrear('')
    setExitoCrear('')
    setExitoGuardar('')
    try {
      const rol = await crearRol(nombreRol)
      setNombreRol('')
      seleccionarRol(rol?.id_rol ?? null)
      setCargandoRoles(true)
      setErrorRoles('')
      setRecargaRoles((valor) => valor + 1)
      setExitoCrear('El rol se creó correctamente. Seleccione sus permisos y guarde la asignación.')
    } catch (err) {
      setErrorCrear(err.message || 'No se pudo crear el rol.')
    } finally {
      setCreandoRol(false)
    }
  }

  const alternarPermiso = (idPermiso) => {
    setSeleccionados((actual) => {
      const siguiente = new Set(actual)
      if (siguiente.has(idPermiso)) siguiente.delete(idPermiso)
      else siguiente.add(idPermiso)
      return siguiente
    })
    setExitoGuardar('')
    setErrorGuardar('')
  }

  const guardarAsignacion = async () => {
    setGuardando(true)
    setErrorGuardar('')
    setExitoGuardar('')
    try {
      await guardarPermisosRol(rolSeleccionado, [...seleccionados].sort((a, b) => a - b))
      setExitoGuardar('Los permisos del rol se guardaron correctamente.')
    } catch (err) {
      setErrorGuardar(err.message || 'No se pudieron guardar los permisos del rol.')
    } finally {
      setGuardando(false)
    }
  }

  const rolActual = roles.find((rol) => Number(rol.id_rol) === Number(rolSeleccionado))
  const permisosNoDisponibles = cargandoPermisos || Boolean(errorPermisos) || permisos.length === 0

  return (
    <div className="module-page seguridad-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Seguridad</p>
          <h1>Roles y permisos</h1>
          <p className="module-subtitle">Defina los roles y los accesos asociados a cada uno.</p>
        </div>
      </div>

      <div className="alert alert-warning" role="note">
        El sistema exige que al menos un usuario habilitado conserve el permiso USUARIOS_GESTIONAR. SQL Server valida esta regla al guardar.
      </div>
      {exitoCrear && <div className="alert alert-success" role="status">{exitoCrear}</div>}
      {exitoGuardar && <div className="alert alert-success" role="status">{exitoGuardar}</div>}

      <div className="roles-layout">
        <section className="card roles-card" aria-labelledby="lista-roles">
          <h2 id="lista-roles">Roles</h2>
          <form className="new-role-form" onSubmit={registrarRol}>
            <div className="form-group">
              <label htmlFor="nombre-nuevo-rol">Nuevo rol</label>
              <input
                id="nombre-nuevo-rol"
                type="text"
                value={nombreRol}
                onChange={(event) => {
                  setNombreRol(event.target.value)
                  setErrorCrear('')
                  setExitoCrear('')
                }}
                maxLength={50}
                placeholder="Nombre del rol"
                required
              />
            </div>
            <button type="submit" className="btn btn-primary" disabled={creandoRol}>
              {creandoRol ? 'Creando...' : 'Crear rol'}
            </button>
          </form>
          {errorCrear && <div className="alert alert-error" role="alert">{errorCrear}</div>}

          {cargandoRoles ? (
            <div className="loading-state" role="status">Cargando roles...</div>
          ) : errorRoles ? (
            <div className="alert alert-error" role="alert">
              <p>{errorRoles}</p>
              <button
                type="button"
                className="btn btn-outline"
                onClick={() => {
                  setCargandoRoles(true)
                  setErrorRoles('')
                  setRecargaRoles((valor) => valor + 1)
                }}
              >
                Reintentar
              </button>
            </div>
          ) : roles.length === 0 ? (
            <div className="empty-state">No hay roles registrados.</div>
          ) : (
            <div className="role-list" aria-label="Seleccione un rol">
              {roles.map((rol) => (
                <button
                  key={rol.id_rol}
                  type="button"
                  className={`role-option ${Number(rolSeleccionado) === Number(rol.id_rol) ? 'selected' : ''}`}
                  aria-pressed={Number(rolSeleccionado) === Number(rol.id_rol)}
                  onClick={() => seleccionarRol(rol.id_rol)}
                >
                  <span>{rol.nombre}</span>
                  <small>Rol #{rol.id_rol}</small>
                </button>
              ))}
            </div>
          )}
        </section>

        <section className="card permissions-card" aria-labelledby="asignacion-permisos">
          <div className="permissions-heading">
            <div>
              <h2 id="asignacion-permisos">Permisos</h2>
              <p className="module-subtitle">
                {rolSeleccionado
                  ? `Asignación para ${rolActual?.nombre || 'el rol seleccionado'}`
                  : 'Seleccione un rol para consultar y editar sus permisos.'}
              </p>
            </div>
            {rolSeleccionado && (
              <span className="badge badge-warning">{seleccionados.size} seleccionados</span>
            )}
          </div>

          {!rolSeleccionado ? (
            <div className="empty-state">Seleccione un rol de la lista para comenzar.</div>
          ) : cargandoAsignados ? (
            <div className="loading-state" role="status">Cargando permisos asignados...</div>
          ) : errorAsignados ? (
            <div className="alert alert-error" role="alert">
              <p>{errorAsignados}</p>
              <button
                type="button"
                className="btn btn-outline"
                onClick={() => {
                  setCargandoAsignados(true)
                  setErrorAsignados('')
                  setRecargaAsignados((valor) => valor + 1)
                }}
              >
                Reintentar
              </button>
            </div>
          ) : cargandoPermisos ? (
            <div className="loading-state" role="status">Cargando permisos disponibles...</div>
          ) : errorPermisos ? (
            <div className="alert alert-error" role="alert">
              <p>{errorPermisos}</p>
              <button
                type="button"
                className="btn btn-outline"
                onClick={() => {
                  setCargandoPermisos(true)
                  setErrorPermisos('')
                  setRecargaPermisos((valor) => valor + 1)
                }}
              >
                Reintentar
              </button>
            </div>
          ) : permisos.length === 0 ? (
            <div className="empty-state">No hay permisos disponibles.</div>
          ) : (
            <>
              {errorGuardar && <div className="alert alert-error" role="alert">{errorGuardar}</div>}
              <div className="permission-grid">
                {permisos.map((permiso) => {
                  const idPermiso = Number(permiso.id_permiso)
                  return (
                    <label className="permission-option" key={permiso.id_permiso} htmlFor={`permiso-${permiso.id_permiso}`}>
                      <input
                        id={`permiso-${permiso.id_permiso}`}
                        type="checkbox"
                        checked={seleccionados.has(idPermiso)}
                        onChange={() => alternarPermiso(idPermiso)}
                        disabled={guardando}
                      />
                      <span>
                        <strong>{permiso.nombre}</strong>
                        <small>Permiso #{permiso.id_permiso}</small>
                      </span>
                    </label>
                  )
                })}
              </div>
              <div className="permissions-actions">
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={guardarAsignacion}
                  disabled={guardando || permisosNoDisponibles}
                >
                  {guardando ? 'Guardando...' : 'Guardar asignación'}
                </button>
              </div>
            </>
          )}
        </section>
      </div>
    </div>
  )
}
