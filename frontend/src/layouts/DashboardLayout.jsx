import { Outlet, useNavigate } from 'react-router-dom'
import Sidebar from '../components/Sidebar.jsx'

export default function DashboardLayout() {
  const navigate = useNavigate()

  return (
    <div className="dashboard">
      <Sidebar onLogout={() => navigate('/login')} />

      <div className="dashboard-body">
        <header className="topbar">
          <span className="topbar-back" aria-hidden="true">
            <svg
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="2.5"
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              <path d="m15 18-6-6 6-6" />
            </svg>
          </span>
          <span className="topbar-title">FARMACIA</span>
        </header>

        <main className="main-content">
          <Outlet />
        </main>
      </div>
    </div>
  )
}
