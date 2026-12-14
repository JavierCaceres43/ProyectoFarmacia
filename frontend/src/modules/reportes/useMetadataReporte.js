import { useAuth } from '../../services/AuthProvider.jsx'
import { crearMetadata } from './metadata.js'

// Construye la metadata del reporte con el usuario de la sesión autenticada.
export function useMetadataReporte(opciones = {}) {
  const { usuario } = useAuth()
  return crearMetadata({ ...opciones, usuario })
}
