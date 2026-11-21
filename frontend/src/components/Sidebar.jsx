import { useState } from 'react'

const menu = [
  { id: 'solicitud', label: 'Solicitud de compra', icon: 'clipboard' },
  {
    id: 'usuario',
    label: 'Usuario',
    icon: 'user',
    items: ['Datos personales', 'Gestión usuario'],
  },
  { id: 'ventas', label: 'Ventas', icon: 'tag', items: ['Listar ventas'] },
  {
    id: 'almacen',
    label: 'Almacén',
    icon: 'box',
    items: ['Gestión producto', 'Gestión atributo', 'Gestión lote'],
  },
  { id: 'compras', label: 'Compras', icon: 'truck', items: ['Gestión proveedor'] },
]

function GroupIcon({ name }) {
  const common = {
    className: 'nav-icon',
    viewBox: '0 0 24 24',
    fill: 'none',
    stroke: 'currentColor',
    strokeWidth: 2,
    strokeLinecap: 'round',
    strokeLinejoin: 'round',
    'aria-hidden': 'true',
  }

  switch (name) {
    case 'clipboard':
      return (
        <svg {...common}>
          <path d="M9 3h6a1 1 0 0 1 1 1v1H8V4a1 1 0 0 1 1-1Z" />
          <path d="M8 5H6a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2h-2" />
          <path d="M8 11h8M8 15h8" />
        </svg>
      )
    case 'user':
      return (
        <svg {...common}>
          <path d="M20 21a8 8 0 0 0-16 0" />
          <circle cx="12" cy="7" r="4" />
        </svg>
      )
    case 'tag':
      return (
        <svg {...common}>
          <path d="M20.6 13.4 12 22l-9-9V3h10l7.6 7.6a2 2 0 0 1 0 2.8Z" />
          <circle cx="7.5" cy="7.5" r="1.2" />
        </svg>
      )
    case 'box':
      return (
        <svg {...common}>
          <path d="M21 8 12 3 3 8l9 5 9-5Z" />
          <path d="M3 8v8l9 5 9-5V8" />
          <path d="M12 13v8" />
        </svg>
      )
    case 'truck':
      return (
        <svg {...common}>
          <path d="M1 4h13v11H1z" />
          <path d="M14 8h4l3 3v4h-7" />
          <circle cx="6" cy="18" r="2" />
          <circle cx="17" cy="18" r="2" />
        </svg>
      )
    default:
      return null
  }
}

export default function Sidebar({ onLogout }) {
  const [open, setOpen] = useState({ usuario: true })

  const toggle = (id) => {
    setOpen((prev) => ({ ...prev, [id]: !prev[id] }))
  }

  return (
    <aside className="sidebar">
      <div className="sidebar-top">
        <span className="sidebar-logo-box" aria-hidden="true" />
      </div>

      <nav className="sidebar-nav">
        {menu.map((group) => {
          const hasItems = Boolean(group.items?.length)
          const isOpen = Boolean(open[group.id])

          return (
            <div className="nav-group" key={group.id}>
              <button
                type="button"
                className={`nav-group-header${isOpen ? ' active' : ''}`}
                onClick={hasItems ? () => toggle(group.id) : undefined}
                aria-expanded={hasItems ? isOpen : undefined}
              >
                <GroupIcon name={group.icon} />
                <span className="nav-label">{group.label}</span>
                {hasItems && (
                  <svg
                    className={`nav-chevron${isOpen ? ' open' : ''}`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="2.5"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    aria-hidden="true"
                  >
                    <path d="m6 9 6 6 6-6" />
                  </svg>
                )}
              </button>

              {hasItems && isOpen && (
                <div className="nav-sub">
                  {group.items.map((item) => (
                    <button type="button" className="nav-sub-item" key={item}>
                      <svg
                        className="nav-sub-icon"
                        viewBox="0 0 24 24"
                        fill="none"
                        stroke="currentColor"
                        strokeWidth="2"
                        strokeLinecap="round"
                        strokeLinejoin="round"
                        aria-hidden="true"
                      >
                        <path d="M5 12h14M13 6l6 6-6 6" />
                      </svg>
                      <span>{item}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          )
        })}
      </nav>

      <button type="button" className="nav-salir" onClick={onLogout}>
        <svg
          className="nav-icon"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4" />
          <path d="m16 17 5-5-5-5" />
          <path d="M21 12H9" />
        </svg>
        <span>Salir</span>
      </button>
    </aside>
  )
}
