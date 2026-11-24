import { apiFetch } from '../../../services/api.js'

async function solicitar(path, options = {}) {
  const respuesta = await apiFetch(path, options)
  return respuesta?.data ?? null
}

function cuerpo(method, data) {
  return { method, body: JSON.stringify(data) }
}

export const obtenerPerfil = () => solicitar('/seguridad/perfil')

export const actualizarPerfil = (nombre) => solicitar(
  '/seguridad/perfil',
  cuerpo('PUT', { nombre }),
)

export const listarUsuarios = (estado = '') => {
  const query = new URLSearchParams()
  if (estado) query.set('estado', estado)
  const sufijo = query.toString()
  return solicitar(`/seguridad/usuarios${sufijo ? `?${sufijo}` : ''}`)
}

export const crearUsuario = (datos) => solicitar(
  '/seguridad/usuarios',
  cuerpo('POST', datos),
)

export const actualizarUsuario = (id, datos) => solicitar(
  `/seguridad/usuarios/${encodeURIComponent(id)}`,
  cuerpo('PUT', datos),
)

export const habilitarUsuario = (id) => solicitar(
  `/seguridad/usuarios/${encodeURIComponent(id)}/habilitar`,
  { method: 'POST' },
)

export const deshabilitarUsuario = (id) => solicitar(
  `/seguridad/usuarios/${encodeURIComponent(id)}/deshabilitar`,
  { method: 'POST' },
)

export const restablecerContrasena = (id, contrasena) => solicitar(
  `/seguridad/usuarios/${encodeURIComponent(id)}/contrasena`,
  cuerpo('POST', { contrasena }),
)

export const listarRoles = () => solicitar('/seguridad/roles')

export const crearRol = (nombre) => solicitar(
  '/seguridad/roles',
  cuerpo('POST', { nombre }),
)

export const listarPermisos = () => solicitar('/seguridad/permisos')

export const listarPermisosRol = (id) => solicitar(
  `/seguridad/roles/${encodeURIComponent(id)}/permisos`,
)

export const guardarPermisosRol = (id, idsPermisos) => solicitar(
  `/seguridad/roles/${encodeURIComponent(id)}/permisos`,
  cuerpo('PUT', { ids_permisos: idsPermisos }),
)
