import { useState, useEffect } from 'react'
import { NavLink, useLocation } from 'react-router-dom'

import { useAuth } from '../services/AuthProvider.jsx'

const moduleMenus = import.meta.glob('../modules/*/menu.js', { eager: true })

const menuBase = Object.values(moduleMenus)
  .map((mod) => mod.default)
  .filter(Boolean)
  .sort((a, b) => (a.orden ?? 99) - (b.orden ?? 99))
  .map((entry, index) => ({
    id: `modulo-${index}`,
    label: entry.grupo,
    icon: entry.icono ?? 'dot',
    to: entry.to,
    permiso: entry.permiso,
    items: entry.items ?? [],
  }))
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
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="3" />
        </svg>
      )
  }
}

function SubArrow() {
  return (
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
  )
}

function filtrarItems(items, permitido) {
  return items
    .map((item) => (item.items ? { ...item, items: filtrarItems(item.items, permitido) } : item))
    .filter((item) => (item.items ? item.items.length > 0 : permitido(item)))
}

function tieneRutaActiva(items, pathname) {
  return items.some((item) => (
    item.items
      ? tieneRutaActiva(item.items, pathname)
      : pathname === item.to || pathname.startsWith(`${item.to}/`)
  ))
}

export default function Sidebar({ onLogout }) {
  const { usuario, tienePermiso } = useAuth()
  const [openId, setOpenId] = useState(null)
  const [openSubId, setOpenSubId] = useState(null)
  const [manual, setManual] = useState(false)
  const [manualSub, setManualSub] = useState(false)
  const [saliendo, setSaliendo] = useState(false)
  const { pathname } = useLocation()
  const permitido = (entrada) => (
    entrada.permisos
      ? entrada.permisos.some((permiso) => tienePermiso(permiso))
      : tienePermiso(entrada.permiso)
  )
  const menu = menuBase
    .filter(permitido)
    .map((group) => ({ ...group, items: filtrarItems(group.items, permitido) }))
    .filter((group) => group.to || group.items.length)

  const isItemActive = (to) =>
    pathname === to || pathname.startsWith(`${to}/`)

  const isGroupOpen = (group) => {
    if (manual) return openId === group.id
    return openId === group.id || Boolean(tieneRutaActiva(group.items || [], pathname))
  }

  const isSubGroupOpen = (groupId, item) => {
    const id = `${groupId}:${item.label}`
    if (manualSub) return openSubId === id
    return openSubId === id || tieneRutaActiva(item.items || [], pathname)
  }

  const toggle = (group) => {
    if (manual && openId === group.id) {
      setManual(false)
      setOpenId(null)
    } else {
      setManual(true)
      setOpenId(group.id)
    }
  }

  const toggleSub = (groupId, item) => {
    const id = `${groupId}:${item.label}`
    if (manualSub && openSubId === id) {
      setManualSub(false)
      setOpenSubId(null)
    } else {
      setManualSub(true)
      setOpenSubId(id)
    }
  }

  useEffect(() => {
    setManual(false)
    setOpenId(null)
    setManualSub(false)
    setOpenSubId(null)
  }, [pathname])

  return (
    <aside className="sidebar">
      <div className="sidebar-top">
        <img src="/logo.png" alt="Farmacia" className="sidebar-logo-img" />
      </div>

      <nav className="sidebar-nav">
        {menu.map((group) => {
          const hasItems = Boolean(group.items?.length)

          if (!hasItems) {
            return (
              <NavLink
                key={group.id}
                to={group.to}
                className={({ isActive }) =>
                  `nav-group-header${isActive ? ' active' : ''}`
                }
              >
                <GroupIcon name={group.icon} />
                <span className="nav-label">{group.label}</span>
              </NavLink>
            )
          }

          const isOpen = isGroupOpen(group)

          return (
            <div className="nav-group" key={group.id}>
              <button
                type="button"
                className={`nav-group-header${isOpen ? ' active' : ''}`}
                onClick={() => toggle(group)}
                aria-expanded={isOpen}
              >
                <GroupIcon name={group.icon} />
                <span className="nav-label">{group.label}</span>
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
              </button>

              {isOpen && (
                <div className="nav-sub">
                  {group.items.map((item) => {
                    if (item.items?.length) {
                      const subId = `${group.id}:${item.label}`
                      const subOpen = isSubGroupOpen(group.id, item)
                      return (
                        <div key={subId} className="nav-sub-group">
                          <button
                            type="button"
                            className={`nav-sub-item nav-sub-toggle${subOpen ? ' active' : ''}`}
                            onClick={() => toggleSub(group.id, item)}
                            aria-expanded={subOpen}
                          >
                            <SubArrow />
                            <span>{item.label}</span>
                            <svg
                              className={`nav-chevron nav-sub-chevron${subOpen ? ' open' : ''}`}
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
                          </button>
                          {subOpen && (
                            <div className="nav-sub nav-sub-nested">
                              {item.items.map((sub) => (
                                <NavLink
                                  key={sub.to}
                                  to={sub.to}
                                  className={({ isActive }) =>
                                    `nav-sub-item nav-sub-item-nested${isActive ? ' active' : ''}`
                                  }
                                >
                                  <SubArrow />
                                  <span>{sub.label}</span>
                                </NavLink>
                              ))}
                            </div>
                          )}
                        </div>
                      )
                    }

                    return (
                      <NavLink
                        key={item.to}
                        to={item.to}
                        className={({ isActive }) =>
                          `nav-sub-item${isActive ? ' active' : ''}`
                        }
                      >
                        <SubArrow />
                        <span>{item.label}</span>
                      </NavLink>
                    )
                  })}
                </div>
              )}
            </div>
          )
        })}
      </nav>

      <button type="button" className="nav-salir" onClick={async () => {
        setSaliendo(true)
        await onLogout()
      }} disabled={saliendo}>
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
        <span>{saliendo ? 'Saliendo...' : 'Salir'}</span>
      </button>

      {usuario && (
        <div className="sidebar-profile">
          <strong>{usuario.nombre}</strong>
          <span>{usuario.rol}</span>
        </div>
      )}
    </aside>
  )
}
