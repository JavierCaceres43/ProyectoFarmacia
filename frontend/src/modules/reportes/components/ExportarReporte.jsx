import { useState } from 'react'
import { construirCsv, descargarCsv, imprimirSecciones, nombreExportacion } from '../exportacion.js'

export default function ExportarReporte({ nombre, secciones = [], metadata }) {
  const [aviso, setAviso] = useState('')
  const seccionesConFilas = secciones.filter((seccion) => (seccion.filas ?? []).length > 0)
  const hayFilas = seccionesConFilas.length > 0

  const exportarCsv = () => {
    setAviso('')
    try {
      descargarCsv(nombreExportacion(nombre), construirCsv(seccionesConFilas, metadata))
    } catch (err) {
      setAviso(err.message || 'No se pudo exportar el CSV.')
    }
  }

  const imprimir = () => {
    setAviso('')
    try {
      imprimirSecciones(seccionesConFilas, nombre, metadata)
    } catch (err) {
      setAviso(err.message || 'No se pudo imprimir el reporte.')
    }
  }

  return (
    <>
      <button type="button" className="btn" onClick={exportarCsv} disabled={!hayFilas}>
        Exportar CSV
      </button>
      <button type="button" className="btn" onClick={imprimir} disabled={!hayFilas}>
        Imprimir / PDF
      </button>
      {aviso && <span className="alert alert-error" role="alert">{aviso}</span>}
    </>
  )
}
