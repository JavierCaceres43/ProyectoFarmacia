export default function ModuleSection({ titulo }) {
  return (
    <div className="module-placeholder">
      <div style={{ textAlign: 'center', padding: '40px 20px' }}>
        <h2 style={{ color: '#4a0f1a', marginBottom: '8px' }}>Módulo en construcción</h2>
        <p style={{ color: '#6b7280' }}>
          La pantalla <strong>{titulo}</strong> aún no está implementada.
        </p>
      </div>
    </div>
  )
}
