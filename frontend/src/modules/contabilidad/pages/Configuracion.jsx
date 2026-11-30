import { useState } from 'react'
import {
  CONFIG_POR_DEFECTO, MONEDAS, RANGOS, rangoSegunConfig, useConfigContabilidad,
} from '../context/ConfigContabilidadContext.jsx'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { MESES } from '../constantes.js'
import { Aviso, Campo, Confirmar, Encabezado, Panel } from '../components/Ui.jsx'
import { formatoFecha, formatoMonto } from '../formato.js'

export default function Configuracion() {
  const { config, actualizar, restablecer, registrarBitacora } = useConfigContabilidad()
  const { usuario, tienePermiso } = useAuth()
  const puedeEditar = tienePermiso('CONTABILIDAD_GESTIONAR')
  const [borrador, setBorrador] = useState(() => ({
    ...config,
    plantillasAjuste: config.plantillasAjuste.map((plantilla) => ({ ...plantilla })),
  }))
  const [aviso, setAviso] = useState('')
  const [error, setError] = useState('')
  const [confirmar, setConfirmar] = useState(false)

  function cambiar(clave, valor) {
    setBorrador((actual) => ({ ...actual, [clave]: valor }))
  }

  function guardar(evento) {
    evento.preventDefault()
    if (!puedeEditar) return
    if (!borrador.nombreFarmacia.trim()) {
      setError('El nombre de la farmacia es obligatorio.')
      return
    }
    const cambios = [
      'nombreFarmacia', 'moneda', 'anioFiscal', 'mesInicioFiscal', 'rangoReportes',
      'filasPorPagina', 'mostrarCodigos', 'compacto', 'prefijoComprobante',
      'piePagina', 'diasGraciaCierre',
    ].filter((clave) => JSON.stringify(config[clave]) !== JSON.stringify(borrador[clave]))
    const plantillas = Array.isArray(borrador.plantillasAjuste) ? borrador.plantillasAjuste : []
    if (plantillas.length > 10 || plantillas.some((p) => !p.etiqueta.trim() || !p.glosa.trim() || !p.debeCodigo.trim() || !p.haberCodigo.trim())) {
      setError('Cada plantilla necesita etiqueta, glosa y las dos cuentas. Máximo 10 plantillas.')
      return
    }
    actualizar({ ...borrador, nombreFarmacia: borrador.nombreFarmacia.trim(), plantillasAjuste: plantillas })
    registrarBitacora({
      accion: 'Configuración contable actualizada',
      detalle: cambios.length ? `Cambios: ${cambios.join(', ')}.` : 'Sin cambios en los campos generales.',
      usuario: usuario?.usuario || 'desconocido',
    })
    setError('')
    setAviso('Preferencias guardadas en este equipo. Se aplican de inmediato en todo el módulo.')
  }

  function restaurar() {
    if (!puedeEditar) return
    restablecer()
    setBorrador({
      ...CONFIG_POR_DEFECTO,
      plantillasAjuste: CONFIG_POR_DEFECTO.plantillasAjuste.map((plantilla) => ({ ...plantilla })),
    })
    registrarBitacora({
      accion: 'Configuración contable restaurada',
      detalle: 'Se volvió a los valores por defecto.',
      usuario: usuario?.usuario || 'desconocido',
    })
    setConfirmar(false)
    setError('')
    setAviso('Se restauraron los valores por defecto.')
  }

  const vistaPrevia = rangoSegunConfig(borrador)

  return (
    <div className="cont-page">
      <Encabezado
        kicker="Personalización"
        titulo="Configuración contable"
        descripcion="Ajuste la presentación del módulo a las necesidades de la farmacia. Son preferencias locales, no modifican la base de datos y todos los importes se muestran en bolivianos (Bs.)."
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <form id="cont-form-config" onSubmit={guardar}>
        <fieldset disabled={!puedeEditar} style={{ border: 0, padding: 0, margin: 0 }}>
        <div className="cont-panel-grid">
          <Panel titulo="Identidad y moneda" descripcion="Se muestran en el panel y en los encabezados de impresión.">
            <div className="cont-form-grid">
              <Campo etiqueta="Nombre de la farmacia" htmlFor="cont-config-nombre" className="cont-field-full">
                <input
                  id="cont-config-nombre"
                  className="cont-input"
                  maxLength={60}
                  required
                  value={borrador.nombreFarmacia}
                  onChange={(evento) => cambiar('nombreFarmacia', evento.target.value)}
                />
              </Campo>
              <Campo etiqueta="Moneda de trabajo" htmlFor="cont-config-moneda">
                <select
                  id="cont-config-moneda"
                  className="cont-select"
                  value={borrador.moneda}
                  onChange={(evento) => cambiar('moneda', evento.target.value)}
                >
                  {MONEDAS.map((moneda) => (
                    <option key={moneda.codigo} value={moneda.codigo}>{moneda.etiqueta}</option>
                  ))}
                </select>
              </Campo>
              <Campo etiqueta="Ejemplo de importe" htmlFor="cont-config-ejemplo">
                <input id="cont-config-ejemplo" className="cont-input" readOnly value={formatoMonto(1234.5, borrador.moneda)} />
              </Campo>
            </div>
          </Panel>

          <Panel titulo="Calendario fiscal" descripcion="Define el periodo por defecto de los reportes y el año consultado en el panel.">
            <div className="cont-form-grid">
              <Campo etiqueta="Año fiscal" htmlFor="cont-config-anio">
                <input
                  id="cont-config-anio"
                  className="cont-input"
                  type="number"
                  min="2000"
                  max="2100"
                  value={borrador.anioFiscal}
                  onChange={(evento) => cambiar('anioFiscal', Number(evento.target.value))}
                />
              </Campo>
              <Campo etiqueta="Mes de inicio" htmlFor="cont-config-mes">
                <select
                  id="cont-config-mes"
                  className="cont-select"
                  value={borrador.mesInicioFiscal}
                  onChange={(evento) => cambiar('mesInicioFiscal', Number(evento.target.value))}
                >
                  {MESES.map((mes, indice) => <option key={mes} value={indice + 1}>{mes}</option>)}
                </select>
              </Campo>
              <Campo etiqueta="Rango por defecto" htmlFor="cont-config-rango" className="cont-field-full">
                <select
                  id="cont-config-rango"
                  className="cont-select"
                  value={borrador.rangoReportes}
                  onChange={(evento) => cambiar('rangoReportes', evento.target.value)}
                >
                  {RANGOS.map((rango) => <option key={rango.codigo} value={rango.codigo}>{rango.etiqueta}</option>)}
                </select>
              </Campo>
            </div>
            <div className="cont-notice" style={{ marginTop: 12 }}>
              Vista previa: {formatoFecha(vistaPrevia.desde)} — {formatoFecha(vistaPrevia.hasta)}
            </div>
          </Panel>

          <Panel titulo="Presentación de tablas" descripcion="Aplica a las listas con orden, búsqueda y paginación.">
            <div className="cont-form-grid">
              <Campo etiqueta="Filas por página" htmlFor="cont-config-filas">
                <select
                  id="cont-config-filas"
                  className="cont-select"
                  value={borrador.filasPorPagina}
                  onChange={(evento) => cambiar('filasPorPagina', Number(evento.target.value))}
                >
                  {[10, 25, 50, 100].map((cantidad) => <option key={cantidad} value={cantidad}>{cantidad} filas</option>)}
                </select>
              </Campo>
              <Campo etiqueta="Densidad" htmlFor="cont-config-densidad">
                <select
                  id="cont-config-densidad"
                  className="cont-select"
                  value={borrador.compacto ? 'compacta' : 'normal'}
                  onChange={(evento) => cambiar('compacto', evento.target.value === 'compacta')}
                >
                  <option value="normal">Normal</option>
                  <option value="compacta">Compacta</option>
                </select>
              </Campo>
            </div>
            <label className="cont-check" style={{ paddingTop: 12 }}>
              <input
                type="checkbox"
                checked={borrador.mostrarCodigos}
                onChange={(evento) => cambiar('mostrarCodigos', evento.target.checked)}
              />
              Mostrar códigos de cuenta en los listados
            </label>
          </Panel>

          <Panel titulo="Comprobantes y cierre" descripcion="Datos que se muestran en los encabezados y en la vista previa de impresión.">
            <div className="cont-form-grid">
              <Campo etiqueta="Prefijo de comprobante" htmlFor="cont-config-prefijo">
                <input
                  id="cont-config-prefijo"
                  className="cont-input"
                  maxLength={10}
                  value={borrador.prefijoComprobante}
                  onChange={(evento) => cambiar('prefijoComprobante', evento.target.value)}
                />
              </Campo>
              <Campo etiqueta="Días de gracia para cerrar" htmlFor="cont-config-gracia">
                <input
                  id="cont-config-gracia"
                  className="cont-input"
                  type="number"
                  min="0"
                  max="30"
                  value={borrador.diasGraciaCierre}
                  onChange={(evento) => cambiar('diasGraciaCierre', Number(evento.target.value))}
                />
              </Campo>
              <Campo etiqueta="Pie de página" htmlFor="cont-config-pie" className="cont-field-full">
                <input
                  id="cont-config-pie"
                  className="cont-input"
                  maxLength={120}
                  value={borrador.piePagina}
                  onChange={(evento) => cambiar('piePagina', evento.target.value)}
                />
              </Campo>
            </div>
            <div className="cont-notice" style={{ marginTop: 12 }}>
              Vista previa: {borrador.prefijoComprobante}0001 — {formatoMonto(1234.5, 'BOB')}
            </div>
          </Panel>
        </div>
        </fieldset>

        {puedeEditar ? (
          <div className="cont-actions" style={{ marginTop: 16 }}>
            <button type="submit" form="cont-form-config" className="cont-btn cont-btn-primary">Guardar preferencias</button>
            <button type="button" className="cont-btn cont-btn-danger" onClick={() => setConfirmar(true)}>Restablecer valores</button>
          </div>
        ) : (
          <div className="cont-notice" style={{ marginTop: 16 }}>
            Su perfil puede consultar la configuración. Solo un gestor de contabilidad puede cambiar estos valores.
          </div>
        )}
      </form>

      <Panel titulo="Bitácora de cambios" descripcion="Quién y cuándo cambió la configuración en este equipo.">
        {config.bitacora.length === 0 ? (
          <p style={{ color: '#6b7280', fontSize: '0.9rem' }}>Todavía no hay cambios registrados.</p>
        ) : (
          <table className="cont-table">
            <thead><tr><th>Fecha</th><th>Usuario</th><th>Acción</th><th>Detalle</th></tr></thead>
            <tbody>
              {config.bitacora.slice(0, 8).map((entrada, indice) => (
                <tr key={`${entrada.fecha}-${indice}`}>
                  <td>{entrada.fecha.replace('T', ' ').slice(0, 16)}</td>
                  <td>{entrada.usuario || '-'}</td>
                  <td>{entrada.accion}</td>
                  <td>{entrada.detalle || '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Panel>

      {confirmar && (
        <Confirmar
          titulo="Restablecer configuración"
          mensaje="¿Volver a los valores por defecto? El nombre de la farmacia, la moneda y los rangos volverán a la configuración inicial."
          etiqueta="Restablecer"
          peligro
          onCancelar={() => setConfirmar(false)}
          onConfirmar={restaurar}
        />
      )}
    </div>
  )
}
