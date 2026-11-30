import { useEffect, useRef } from 'react';

export default function ConfirmDialog({
  open,
  title,
  message,
  confirmLabel = 'Confirmar',
  cancelLabel = 'Cancelar',
  confirmTone = 'danger',
  onConfirm,
  onCancel,
  busy = false,
  requireReason = false,
  reason = '',
  onReasonChange,
  reasonLabel = 'Motivo',
  children,
}) {
  const cancelRef = useRef(null);
  useEffect(() => {
    if (!open) return;
    cancelRef.current?.focus();
    function onKey(e) { if (e.key === 'Escape' && !busy) onCancel?.(); }
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, busy, onCancel]);

  if (!open) return null;
  const canConfirm = !busy && (!requireReason || String(reason || '').trim().length > 0);
  return (
    <div role="dialog" aria-modal="true" aria-label={title} onClick={(e) => { if (e.target === e.currentTarget && !busy) onCancel?.(); }}
      style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,.45)', display: 'flex', alignItems: 'center', justifyContent: 'center', padding: 16, zIndex: 1000 }}>
      <div className="card" style={{ width: '100%', maxWidth: 520 }}>
        <h2 style={{ marginTop: 0 }}>{title}</h2>
        {message && <p style={{ marginBottom: 12 }}>{message}</p>}
        {children}
        {requireReason && (
          <div className="form-group">
            <label htmlFor="confirm-dialog-reason">{reasonLabel}</label>
            <input id="confirm-dialog-reason" type="text" maxLength={200} value={reason} onChange={(e) => onReasonChange?.(e.target.value)} disabled={busy} />
          </div>
        )}
        <div className="cell-actions" style={{ justifyContent: 'flex-end', marginTop: 16, gap: 8 }}>
          <button ref={cancelRef} type="button" className="btn btn-outline" onClick={onCancel} disabled={busy}>{cancelLabel}</button>
          <button type="button" className={`btn ${confirmTone === 'danger' ? 'btn-danger' : 'btn-primary'}`} onClick={onConfirm} disabled={!canConfirm}>
            {busy ? 'Procesando...' : confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}
