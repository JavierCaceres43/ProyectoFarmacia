import { useEffect, useRef } from 'react'

export function Encabezado({ kicker = 'Contabilidad', titulo, descripcion, acciones }) {
  return (
    <div className="module-header cont-header">
      <div>
        <p className="cont-kicker">{kicker}</p>
        <h1 className="cont-title">{titulo}</h1>
        {descripcion && <p className="cont-subtitle">{descripcion}</p>}
      </div>
      {acciones && <div className="cont-actions">{acciones}</div>}
    </div>
  )
}

export function Panel({ titulo, descripcion, acciones, children, sinEspacio = false }) {
  return (
    <section className="cont-card">
      {(titulo || acciones) && (
        <div className="cont-card-head">
          <div>
            {titulo && <h2 className="cont-card-title">{titulo}</h2>}
            {descripcion && <p className="cont-card-sub">{descripcion}</p>}
          </div>
          {acciones && <div className="cont-actions">{acciones}</div>}
        </div>
      )}
      <div className={sinEspacio ? '' : 'cont-card-body'}>{children}</div>
    </section>
  )
}

export function Campo({ etiqueta, htmlFor, ayuda, children, className = '' }) {
  return (
    <div className={`cont-field ${className}`}>
      {etiqueta && <label htmlFor={htmlFor}>{etiqueta}</label>}
      {children}
      {ayuda && <small className="cont-inline-error" style={{ color: '#6b7280' }}>{ayuda}</small>}
    </div>
  )
}

export function Estado({ valor }) {
  const texto = valor || '-'
  const cls =
    ['Activa', 'Activo', 'Contabilizado', 'Abierto', 'EnUso', 'Habilitado'].includes(texto)
      ? 'cont-badge-ok'
      : ['Bloqueada', 'Inactivo', 'Pendiente'].includes(texto)
        ? 'cont-badge-warn'
        : ['Cerrado', 'Revertido', 'DadoDíaja'].includes(texto)
          ? 'cont-badge-muted'
          : 'cont-badge-info'
  return <span className={`cont-badge ${cls}`}>{texto}</span>
}

export function Aviso({ tipo = 'error', children }) {
  return <p className={tipo === 'error' ? 'cont-error' : 'cont-notice'}>{children}</p>
}

export function Vacio({ children = 'No hay registros para los filtros seleccionados.' }) {
  return <div className="cont-empty">{children}</div>
}

export function Modal({ titulo, descripcion, onCerrar, children, pie, amplio = false }) {
  const caja = useRef(null)
  const cerrar = useRef(onCerrar)

  useEffect(() => { cerrar.current = onCerrar }, [onCerrar])

  useEffect(() => {
    const anterior = document.activeElement
    const alPulsar = (evento) => {
      if (evento.key === 'Escape') cerrar.current()
    }
    document.addEventListener('keydown', alPulsar)
    caja.current?.querySelector('input, select, textarea, button')?.focus()
    return () => {
      document.removeEventListener('keydown', alPulsar)
      anterior?.focus?.()
    }
  }, [])

  return (
    <div
      className="cont-modal-backdrop"
      onMouseDown={(evento) => {
        if (evento.target === evento.currentTarget) cerrar.current()
      }}
    >
      <div className={`cont-modal${amplio ? ' cont-modal-amplio' : ''}`} role="dialog" aria-modal="true" aria-label={titulo} ref={caja}>
        <div className="cont-modal-head">
          <h2>{titulo}</h2>
          {descripcion && <p>{descripcion}</p>}
        </div>
        <div className="cont-modal-body">{children}</div>
        <div className="cont-modal-foot">{pie}</div>
      </div>
    </div>
  )
}

export function Confirmar({ titulo, mensaje, onConfirmar, onCancelar, etiqueta = 'Confirmar', peligro = false }) {
  return (
    <Modal
      titulo={titulo}
      onCerrar={onCancelar}
      pie={
        <>
          <button type="button" className="cont-btn cont-btn-ghost" onClick={onCancelar}>Cancelar</button>
          <button
            type="button"
            className={`cont-btn ${peligro ? 'cont-btn-danger' : 'cont-btn-primary'}`}
            onClick={onConfirmar}
          >
            {etiqueta}
          </button>
        </>
      }
    >
      <p style={{ margin: 0, color: '#374151', fontSize: '0.9rem', lineHeight: 1.6 }}>{mensaje}</p>
    </Modal>
  )
}
