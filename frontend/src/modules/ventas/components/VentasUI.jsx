const formatoBs = (valor) => {
  const numero = Number(valor || 0)
  return `Bs ${numero.toLocaleString('es-BO', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
}

export function Money({ valor, className = '' }) {
  return <span className={className}>{formatoBs(valor)}</span>
}

export function EstadoBadge({ estado }) {
  const clave = String(estado || '').toLowerCase()
  const tono = clave === 'confirmada' || clave === 'pagada' ? 'ok'
    : clave === 'pendiente' ? 'aviso'
      : clave === 'anulada' || clave === 'vencida' ? 'peligro'
        : 'neutro'
  return <span className={`ventas-badge ventas-badge--${tono}`}>{estado || '—'}</span>
}

export function ResumenCard({ titulo, valor, detalle, tono = 'neutro' }) {
  return (
    <div className={`ventas-resumen-card ventas-resumen-card--${tono}`}>
      <span className="ventas-resumen-titulo">{titulo}</span>
      <strong className="ventas-resumen-valor">{valor}</strong>
      {detalle && <span className="ventas-resumen-detalle">{detalle}</span>}
    </div>
  )
}

export function SeccionVacia({ titulo, mensaje }) {
  return (
    <div className="ventas-empty">
      <span className="ventas-empty-icon" aria-hidden="true">◇</span>
      <strong>{titulo}</strong>
      <span>{mensaje}</span>
    </div>
  )
}

export function BarraProgreso({ valor, maximo }) {
  const total = Number(maximo || 0)
  const actual = Number(valor || 0)
  const porcentaje = total > 0 ? Math.min(100, Math.max(0, (actual / total) * 100)) : 0
  return (
    <div className="ventas-progreso" role="progressbar" aria-valuenow={porcentaje} aria-valuemin="0" aria-valuemax="100">
      <div className="ventas-progreso-barra" style={{ width: `${porcentaje}%` }} />
      <span className="ventas-progreso-texto">{porcentaje.toFixed(0)}%</span>
    </div>
  )
}

export function ConfirmDialog({ titulo, mensaje, confirmLabel = 'Confirmar', onConfirm, onCancel, peligro = false }) {
  return (
    <div className="ventas-modal" role="dialog" aria-modal="true" aria-label={titulo}>
      <div className="card ventas-confirm-card">
        <h2>{titulo}</h2>
        <p>{mensaje}</p>
        <div className="modal-actions">
          <button type="button" className="btn btn-outline" onClick={onCancel}>Volver</button>
          <button
            type="button"
            className={`btn ${peligro ? 'btn-danger' : 'btn-primary'}`}
            onClick={onConfirm}
          >
            {confirmLabel}
          </button>
        </div>
      </div>
    </div>
  )
}

export { formatoBs }
