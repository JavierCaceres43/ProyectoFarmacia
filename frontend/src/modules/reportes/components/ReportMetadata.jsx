import { useMemo } from 'react'
import { formatearFechaHoraReporte, nombreUsuarioReporte, rangoReporte } from '../metadata.js'

// Ficha del reporte: usuario que lo generó, rango de fechas y filtros aplicados.
export default function ReportMetadata({ metadata }) {
  const filtros = metadata?.filtros ?? []
  const clave = [
    metadata?.desde,
    metadata?.hasta,
    metadata?.rango,
    filtros.map((filtro) => `${filtro.etiqueta}=${filtro.valor}`).join('&'),
  ].join('|')
  // La hora se fija al cambiar el rango o los filtros, no en cada tecla.
  const generadoEn = useMemo(() => new Date(), [clave])

  if (!metadata) return null

  return (
    <section className="reporte-meta" aria-label="Datos del reporte">
      <div className="reporte-meta-cabecera">
        <h2 className="reporte-meta-titulo">Datos del reporte</h2>
        <span className="reporte-meta-generado">Generado: {formatearFechaHoraReporte(generadoEn)}</span>
      </div>
      <dl className="reporte-meta-datos">
        <div className="reporte-meta-item">
          <dt>Usuario</dt>
          <dd>{nombreUsuarioReporte(metadata.usuario)}</dd>
        </div>
        <div className="reporte-meta-item">
          <dt>Rango de fechas</dt>
          <dd>{rangoReporte(metadata)}</dd>
        </div>
        {filtros.length > 0 && (
          <div className="reporte-meta-item reporte-meta-item-ancho">
            <dt>Filtros aplicados</dt>
            <dd className="reporte-meta-filtros">
              {filtros.map((filtro) => (
                <span key={filtro.etiqueta} className="badge">{filtro.etiqueta}: {filtro.valor}</span>
              ))}
            </dd>
          </div>
        )}
      </dl>
    </section>
  )
}
