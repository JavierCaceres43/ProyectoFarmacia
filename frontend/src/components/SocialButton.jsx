import { useState } from 'react'

const socials = [
  { id: 'facebook', name: 'Facebook', src: '/facebook.png' },
  { id: 'tiktok', name: 'TikTok', src: '/tiktok.png' },
  { id: 'whatsapp', name: 'WhatsApp', src: '/whatsapp-logo.jpg' },
]

export default function SocialButton() {
  const [open, setOpen] = useState(false)
  const [copied, setCopied] = useState(false)

  const handleShare = async () => {
    const url = window.location.href
    try {
      if (navigator.share) {
        await navigator.share({ title: document.title, url })
        return
      }
    } catch (e) {
      // user cancelled or not supported; fall back to clipboard
    }
    try {
      await navigator.clipboard.writeText(url)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    } catch (e) {
      // clipboard not available
    }
  }

  return (
    <div className="social-wrap">
      <button
        type="button"
        className="btn btn-outline social-btn"
        onClick={() => setOpen((o) => !o)}
        aria-expanded={open}
      >
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <circle cx="18" cy="5" r="3" />
          <circle cx="6" cy="12" r="3" />
          <circle cx="18" cy="19" r="3" />
          <path d="M8.59 13.51l6.83 3.98M15.41 6.51l-6.82 3.98" />
        </svg>
        Redes sociales
      </button>

      {open && (
        <div className="social-menu">
          <div className="social-icons">
            {socials.map((s) => (
              <button
                key={s.id}
                type="button"
                className="social-icon"
                title={s.name}
                aria-label={s.name}
              >
                <img src={s.src} alt={s.name} />
              </button>
            ))}
          </div>

          <button
            type="button"
            className="btn btn-outline social-share"
            onClick={handleShare}
          >
            {copied ? 'Enlace copiado' : 'Compartir enlace del sitio'}
          </button>
        </div>
      )}
    </div>
  )
}
