import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react'
import { authApi } from './api.js'

const AuthContext = createContext(null)

export function AuthProvider({ children }) {
  const [usuario, setUsuario] = useState(null)
  const [permisos, setPermisos] = useState([])
  const [minutosInactividad, setMinutosInactividad] = useState(15)
  const [loading, setLoading] = useState(true)
  const ultimaRenovacion = useRef(0)
  const ultimoEvento = useRef(0)

  const aplicarSesion = useCallback((datos) => {
    setUsuario(datos.usuario)
    setPermisos(datos.permisos || [])
    setMinutosInactividad(Number(datos.minutos_inactividad || 15))
    ultimaRenovacion.current = Date.now()
    setLoading(false)
  }, [])

  const limpiarSesion = useCallback(() => {
    setUsuario(null)
    setPermisos([])
    setLoading(false)
  }, [])

  useEffect(() => {
    let activo = true
    authApi.session()
      .then((res) => {
        if (activo) aplicarSesion(res.data)
      })
      .catch(() => {
        if (activo) limpiarSesion()
      })
    return () => {
      activo = false
    }
  }, [aplicarSesion, limpiarSesion])

  useEffect(() => {
    const expirar = () => limpiarSesion()
    window.addEventListener('farmacia:session-expired', expirar)
    return () => window.removeEventListener('farmacia:session-expired', expirar)
  }, [limpiarSesion])

  const login = useCallback(async (nombreUsuario, contrasena) => {
    const res = await authApi.login(nombreUsuario, contrasena)
    aplicarSesion(res.data)
    return res.data
  }, [aplicarSesion])

  const renovarSesion = useCallback(async () => {
    try {
      const res = await authApi.session()
      aplicarSesion(res.data)
    } catch {
      limpiarSesion()
    }
  }, [aplicarSesion, limpiarSesion])

  const logout = useCallback(async () => {
    try {
      await authApi.logout()
    } catch {
      // La cookie local se limpia incluso si el servidor no está disponible.
    } finally {
      limpiarSesion()
    }
  }, [limpiarSesion])

  useEffect(() => {
    if (!usuario) return undefined

    let temporizador = null
    const reprogramar = () => {
      if (temporizador) window.clearTimeout(temporizador)
      temporizador = window.setTimeout(logout, minutosInactividad * 60 * 1000)
    }

    const registrarActividad = () => {
      const ahora = Date.now()
      if (ahora - ultimoEvento.current < 1000) return
      ultimoEvento.current = ahora
      reprogramar()
      if (ahora - ultimaRenovacion.current >= 60_000) {
        ultimaRenovacion.current = ahora
        renovarSesion()
      }
    }

    const eventos = ['pointerdown', 'keydown', 'touchstart', 'mousemove']
    eventos.forEach((evento) => window.addEventListener(evento, registrarActividad, { passive: true }))
    reprogramar()

    return () => {
      if (temporizador) window.clearTimeout(temporizador)
      eventos.forEach((evento) => window.removeEventListener(evento, registrarActividad))
    }
  }, [usuario, minutosInactividad, logout, renovarSesion])

  const tienePermiso = useCallback((permiso) => !permiso || permisos.includes(permiso), [permisos])

  return (
    <AuthContext.Provider value={{ usuario, permisos, loading, login, logout, renovarSesion, aplicarSesion, tienePermiso }}>
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth() {
  const contexto = useContext(AuthContext)
  if (!contexto) throw new Error('useAuth debe usarse dentro de AuthProvider')
  return contexto
}
