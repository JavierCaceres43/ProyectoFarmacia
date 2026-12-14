import { useEffect } from 'react'
import { Link, Outlet, useLocation } from 'react-router-dom'
import Sidebar from '../components/Sidebar.jsx'
import { useAuth } from '../services/AuthProvider.jsx'

export default function DashboardLayout() {
  const { usuario, logout } = useAuth()
  const { pathname } = useLocation()

  // Marca el módulo actual en <body> para que el CSS pueda personalizar
  // el encabezado (por ejemplo, el icono decorativo de cada módulo).
  useEffect(() => {
    const modulo = pathname.split('/')[2] || ''
    if (modulo) document.body.dataset.modulo = modulo
    else delete document.body.dataset.modulo
  }, [pathname])

  return (
    <div className="dashboard">
      <Sidebar onLogout={logout} />

      <div className="dashboard-body">
        <header className="topbar">
          <Link to="/" className="topbar-back" aria-label="Volver al inicio">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
              <path d="m15 18-6-6 6-6" />
            </svg>
          </Link>
          <span className="topbar-title">FARMACIA</span>
          {usuario && <span className="topbar-user">{usuario.nombre} · {usuario.rol}</span>}
        </header>

        <main className="main-content">
          <Outlet />
        </main>
      </div>
    </div>
  )
}
