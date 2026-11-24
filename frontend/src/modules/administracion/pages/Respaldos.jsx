import { useEffect, useState } from 'react'
import { generarRespaldo, obtenerConfiguracionRespaldo } from '../services/administracionService.js'

export default function Respaldos() {
  const [configuracion, setConfiguracion] = useState(null)
  const [archivo, setArchivo] = useState('')
  const [cargando, setCargando] = useState(true)
  const [generando, setGenerando] = useState(false)
  const [error, setError] = useState('')
  const [exito, setExito] = useState('')
  const [recarga, setRecarga] = useState(0)

  useEffect(() => {
    let activo = true
    obtenerConfiguracionRespaldo()
      .then((datos) => {
        if (activo) setConfiguracion(datos)
      })
      .catch((err) => {
        if (activo) setError(err.message || 'No se pudo cargar la configuración de respaldos.')
      })
      .finally(() => {
        if (activo) setCargando(false)
      })
    return () => { activo = false }
  }, [recarga])

  const generar = async () => {
    const carpeta = configuracion?.carpeta || 'la carpeta configurada'
    if (!window.confirm(`¿Generar un respaldo de la base de datos? El archivo quedará en ${carpeta}.`)) return
    setGenerando(true)
    setError('')
    setExito('')
    setArchivo('')
    try {
      const datos = await generarRespaldo()
      setArchivo(datos?.archivo || '')
      setExito('El respaldo se generó correctamente.')
    } catch (err) {
      setError(err.message || 'No se pudo generar el respaldo.')
    } finally {
      setGenerando(false)
    }
  }

  return (
    <div className="module-page module-page-narrow administracion-module">
      <div className="module-header">
        <div>
          <p className="module-kicker">Administración</p>
          <h1>Respaldos</h1>
          <p className="module-subtitle">Genere una copia de seguridad de la base de datos.</p>
        </div>
      </div>

      {cargando ? (
        <div className="loading-state" role="status">Cargando configuración...</div>
      ) : error && !configuracion ? (
        <div className="alert alert-error" role="alert">
          <p>{error}</p>
          <button
            type="button"
            className="btn btn-outline"
            onClick={() => {
              setCargando(true)
              setError('')
              setRecarga((valor) => valor + 1)
            }}
          >
            Reintentar
          </button>
        </div>
      ) : !configuracion?.carpeta ? (
        <div className="empty-state">No hay una carpeta de respaldos configurada.</div>
      ) : (
        <>
          {error && <div className="alert alert-error" role="alert">{error}</div>}
          {exito && <div className="alert alert-success" role="status">{exito}</div>}
          <section className="card form-card backup-card" aria-labelledby="configuracion-respaldo">
            <h2 id="configuracion-respaldo">Configuración de respaldo</h2>
            <dl className="detail-list">
              <div>
                <dt>Carpeta configurada</dt>
                <dd><code className="backup-path">{configuracion.carpeta}</code></dd>
              </div>
            </dl>
            <div className="alert alert-warning" role="note">
              El respaldo lo genera el servicio SQL Server. El archivo queda guardado en la ruta indicada, no se descarga al navegador.
            </div>
            <button type="button" className="btn btn-primary" onClick={generar} disabled={generando}>
              {generando ? 'Generando respaldo...' : 'Generar respaldo'}
            </button>
          </section>
          {archivo && (
            <section className="card backup-result" aria-labelledby="archivo-generado">
              <h2 id="archivo-generado">Archivo generado</h2>
              <p className="module-subtitle">El servicio SQL Server creó el siguiente archivo:</p>
              <code className="backup-path">{archivo}</code>
            </section>
          )}
        </>
      )}
    </div>
  )
}
