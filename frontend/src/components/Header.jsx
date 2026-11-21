import { Link } from 'react-router-dom'

export default function Header() {
  return (
    <header className="landing-header">
      <div className="landing-header-inner">
        <div className="logo">
          <img src="/logo.png" alt="Farmacia" className="header-logo" />
          <span className="logo-text">Farmacia</span>
        </div>

        <Link to="/login" className="btn btn-ingresar">
          <svg
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            strokeWidth="2"
            strokeLinecap="round"
            strokeLinejoin="round"
            aria-hidden="true"
          >
            <path d="M20 21a8 8 0 0 0-16 0" />
            <circle cx="12" cy="7" r="4" />
          </svg>
          Ingresar
        </Link>
      </div>
    </header>
  )
}
