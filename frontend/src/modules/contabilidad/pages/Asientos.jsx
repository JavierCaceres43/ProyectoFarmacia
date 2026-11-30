import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { TIPOS_ASIENTO, hoy } from '../constantes.js'
import { rangoSegunConfig, useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { Aviso, Campo, Encabezado, Estado, Modal, Panel, Vacio } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { formatoFecha, formatoMonto } from '../formato.js'

export default function Asientos() {
  const { tienePermiso, usuario } = useAuth()
  const { config, actualizar, registrarBitacora } = useConfigContabilidad()
  const puedeGestionar = tienePermiso('CONTABILIDAD_GESTIONAR')

  const [filtros, setFiltros] = useState(() => ({
    ...rangoSegunConfig(config), tipo_origen: '', id_cuenta: '',
  }))
  const [asientos, setAsientos] = useState([])
  const [cuentas, setCuentas] = useState([])
  const [detalle, setDetalle] = useState(null)
  const [busquedaDetalle, setBusquedaDetalle] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [modal, setModal] = useState(null)
  const [generar, setGenerar] = useState({ tipo_origen: 'Venta', id_origen: '' })
  const [ajuste, setAjuste] = useState({
    fecha: hoy(),
    glosa: '',
    lineas: [
      { id_cuenta: '', debe: '', haber: '' },
      { id_cuenta: '', debe: '', haber: '' },
    ],
  })
  const [motivo, setMotivo] = useState('')
  const [guardando, setGuardando] = useState(false)
  const [borradorPlantillas, setBorradorPlantillas] = useState(() => config.plantillasAjuste.map((p) => ({ ...p })))
  const [okPlantillas, setOkPlantillas] = useState('')

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.listarAsientos(filtros)
      setAsientos(Array.isArray(datos?.asientos) ? datos.asientos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar los asientos.')
      setAsientos([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [filtros.desde, filtros.hasta, filtros.tipo_origen, filtros.id_cuenta])

  useEffect(() => {
    contabilidadApi.listarCuentas({ solo_activas: 1 })
      .then((datos) => setCuentas(Array.isArray(datos) ? datos : []))
      .catch(() => setCuentas([]))
  }, [])

  async function verDetalle(idAsiento) {
    setError('')
    setBusquedaDetalle('')
    try {
      const datos = await contabilidadApi.listarAsientos({ id_asiento: idAsiento })
      const cabecera = Array.isArray(datos?.asientos) ? datos.asientos[0] : null
      setDetalle({ cabecera, lineas: Array.isArray(datos?.detalle) ? datos.detalle : [] })
    } catch (err) {
      setError(err?.message || 'No se pudo cargar el detalle del asiento.')
    }
  }

  function abrirModal(tipo) {
    setError('')
    setAviso('')
    setMotivo('')
    setModal(tipo)
  }

  function aplicarPlantilla(plantilla) {
    const cuentaDebe = cuentas.find((cuenta) => cuenta.codigo === plantilla.debeCodigo)
    const cuentaHaber = cuentas.find((cuenta) => cuenta.codigo === plantilla.haberCodigo)
    if (cuentas.length === 0) {
      setError('Espere a que se cargue el plan de cuentas antes de aplicar una plantilla.')
      return
    }
    if (!cuentaDebe || !cuentaHaber) {
      setError('Las cuentas de la plantilla ya no existen en el plan de cuentas. Revíselas en la configuración.')
      return
    }
    const monto = Number(plantilla.montoSugerido || 0)
    setAjuste({
      fecha: hoy(),
      glosa: plantilla.glosa,
      lineas: [
        { id_cuenta: String(cuentaDebe.id_cuenta), debe: monto ? String(monto) : '', haber: '' },
        { id_cuenta: String(cuentaHaber.id_cuenta), debe: '', haber: monto ? String(monto) : '' },
      ],
    })
    abrirModal('ajuste')
  }

  function guardarPlantillas() {
    const limpias = borradorPlantillas.map((plantilla) => ({
      etiqueta: plantilla.etiqueta.trim(),
      glosa: plantilla.glosa.trim(),
      debeCodigo: plantilla.debeCodigo.trim(),
      haberCodigo: plantilla.haberCodigo.trim(),
      montoSugerido: plantilla.montoSugerido.trim(),
    }))
    if (limpias.length > 10 || limpias.some((p) => !p.etiqueta || !p.glosa || !p.debeCodigo || !p.haberCodigo)) {
      setError('Cada plantilla necesita etiqueta, glosa y las dos cuentas. Máximo 10.')
      return
    }
    actualizar({ plantillasAjuste: limpias })
    registrarBitacora({
      accion: 'Plantillas de ajuste actualizadas',
      detalle: `${limpias.length} plantillas disponibles para asientos rápidos.`,
      usuario: usuario?.usuario || 'desconocido',
    })
    setBorradorPlantillas(limpias)
    setError(''); setOkPlantillas('Plantillas guardadas para esta farmacia.')
  }

  function cambiarLineaAjuste(indice, cambios) {
    setAjuste((actual) => ({
      ...actual,
      lineas: actual.lineas.map((linea, i) => (i === indice ? { ...linea, ...cambios } : linea)),
    }))
  }

  async function guardarGeneracion(evento) {
    evento.preventDefault()
    setGuardando(true)
    setError('')
    try {
      const resultado = await contabilidadApi.generarAsiento({
        tipo_origen: generar.tipo_origen,
        id_origen: Number(generar.id_origen),
      })
      setModal(null)
      setAviso(`Asiento ${resultado?.id_asiento ?? ''} generado correctamente.`)
      await cargar()
      if (resultado?.id_asiento) await verDetalle(resultado.id_asiento)
    } catch (err) {
      setError(err?.message || 'No se pudo generar el asiento.')
    } finally {
      setGuardando(false)
    }
  }

  async function guardarAjuste(evento) {
    evento.preventDefault()
    const debe = ajuste.lineas.reduce((suma, linea) => suma + Number(linea.debe || 0), 0)
    const haber = ajuste.lineas.reduce((suma, linea) => suma + Number(linea.haber || 0), 0)
    if (ajuste.lineas.length < 2) {
      setError('Un ajuste necesita al menos dos líneas.')
      return
    }
    if (ajuste.lineas.some((linea) => !linea.id_cuenta || (Number(linea.debe || 0) > 0 && Number(linea.haber || 0) > 0))) {
      setError('Cada línea necesita una cuenta y solo un importe: debe o haber.')
      return
    }
    if (Math.abs(debe - haber) > 0.001) {
      setError(`El ajuste no cuadra: debe ${formatoMonto(debe, config.moneda)} y haber ${formatoMonto(haber, config.moneda)}.`)
      return
    }
    setGuardando(true)
    setError('')
    try {
      const resultado = await contabilidadApi.registrarAjuste({
        fecha: ajuste.fecha,
        glosa: ajuste.glosa,
        lineas: ajuste.lineas.map((linea) => ({
          id_cuenta: Number(linea.id_cuenta),
          debe: Number(linea.debe || 0),
          haber: Number(linea.haber || 0),
        })),
      })
      setModal(null)
      setAviso(`Ajuste ${resultado?.id_asiento ?? ''} registrado correctamente.`)
      await cargar()
      if (resultado?.id_asiento) await verDetalle(resultado.id_asiento)
    } catch (err) {
      setError(err?.message || 'No se pudo registrar el ajuste.')
    } finally {
      setGuardando(false)
    }
  }

  async function revertir() {
    setGuardando(true)
    setError('')
    try {
      const resultado = await contabilidadApi.revertirAsiento(detalle.cabecera.id_asiento, motivo)
      setModal(null)
      setAviso(`Reversión ${resultado?.id_asiento_reversion ?? ''} creada correctamente.`)
      await cargar()
      await verDetalle(detalle.cabecera.id_asiento)
    } catch (err) {
      setError(err?.message || 'No se pudo revertir el asiento.')
    } finally {
      setGuardando(false)
    }
  }

  const totalDebe = asientos.reduce((suma, fila) => suma + Number(fila.total_debe || 0), 0)

  const columnas = useMemo(() => [
    { clave: 'id_asiento', titulo: 'N°', ancho: '70px' },
    { clave: 'fecha', titulo: 'Fecha', ancho: '110px', valor: (fila) => formatoFecha(fila.fecha) },
    { clave: 'tipo_origen', titulo: 'Origen' },
    { clave: 'glosa', titulo: 'Glosa', valor: (fila) => fila.glosa || '-' },
    {
      clave: 'total_debe', titulo: 'Debe', alinear: 'num',
      valor: (fila) => Number(fila.total_debe || 0),
      render: (fila) => formatoMonto(fila.total_debe, config.moneda),
    },
    {
      clave: 'total_haber', titulo: 'Haber', alinear: 'num',
      valor: (fila) => Number(fila.total_haber || 0),
      render: (fila) => formatoMonto(fila.total_haber, config.moneda),
    },
    { clave: 'estado', titulo: 'Estado', render: (fila) => <Estado valor={fila.estado} /> },
    {
      clave: 'detalle', titulo: 'Detalle', alinear: 'der', valor: (fila) => fila.id_asiento,
      render: (fila) => (
        <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => verDetalle(fila.id_asiento)}>Ver</button>
      ),
    },
  ], [config.moneda])

  const meta = useMemo(() => ({
    Farmacia: config.nombreFarmacia,
    Desde: filtros.desde,
    Hasta: filtros.hasta,
    Origen: filtros.tipo_origen || 'Todos',
    Moneda: config.moneda,
  }), [config, filtros])

  return (
    <div className="cont-page" data-farmacia={config.nombreFarmacia}>
      <Encabezado
        titulo="Asientos contables"
        descripcion="Consulte, genera, ajusta y revierte asientos. Los asientos originales nunca se editan ni se eliminan."
        acciones={(
          <>
            <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" onClick={() => setFiltros((actual) => ({ ...actual, ...rangoSegunConfig(config) }))}>Rango preferido</button>
            {puedeGestionar && (
              <>
                <button type="button" className="cont-btn cont-btn-ghost" disabled={guardando} onClick={() => abrirModal('generar')}>Generar asiento</button>
                <button type="button" className="cont-btn cont-btn-primary" disabled={guardando} onClick={() => abrirModal('ajuste')}>Registrar ajuste</button>
              </>
            )}
          </>
        )}
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Asientos listados</span><span className="cont-kpi-value">{asientos.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Total debe del filtro</span><span className="cont-kpi-value">{formatoMonto(totalDebe, config.moneda)}</span></div>
      </div>

      <Panel titulo="Ajustes rápidos" descripcion="Plantillas de la farmacia. Abren el asiento con importes sugeridos en Bs.; puede editarlos antes de guardar.">
        {okPlantillas && <Aviso tipo="ok">{okPlantillas}</Aviso>}
        {!puedeGestionar ? (
          <p style={{ color: '#6b7280', fontSize: '0.9rem' }}>Su perfil puede consultar los asientos. Solo un gestor puede usar y personalizar las plantillas.</p>
        ) : (
          <>
            <div className="cont-acciones-rapidas">
              {config.plantillasAjuste.map((plantilla) => (
                <button key={plantilla.etiqueta} type="button" className="cont-btn cont-btn-ghost cont-btn-small"
                  disabled={cuentas.length === 0} onClick={() => aplicarPlantilla(plantilla)}>{plantilla.etiqueta}</button>
              ))}
            </div>
            <details style={{ marginTop: 12 }}>
              <summary style={{ cursor: 'pointer', fontWeight: 600 }}>Personalizar plantillas (solo gestores)</summary>
              <div style={{ display: 'grid', gap: 8, marginTop: 10 }}>
                {borradorPlantillas.map((plantilla, indice) => (
                  <div className="cont-line" key={indice}>
                    <Campo etiqueta="Etiqueta" htmlFor={`cont-plantilla-etiqueta-${indice}`}>
                      <input id={`cont-plantilla-etiqueta-${indice}`} className="cont-input" maxLength={24} value={plantilla.etiqueta}
                        onChange={(e) => setBorradorPlantillas((actual) => actual.map((p, i) => (i === indice ? { ...p, etiqueta: e.target.value } : p)))} />
                    </Campo>
                    <Campo etiqueta="Glosa" htmlFor={`cont-plantilla-glosa-${indice}`}>
                      <input id={`cont-plantilla-glosa-${indice}`} className="cont-input" maxLength={80} value={plantilla.glosa}
                        onChange={(e) => setBorradorPlantillas((actual) => actual.map((p, i) => (i === indice ? { ...p, glosa: e.target.value } : p)))} />
                    </Campo>
                    <Campo etiqueta="Cuenta debe" htmlFor={`cont-plantilla-debe-${indice}`}>
                      <select id={`cont-plantilla-debe-${indice}`} className="cont-select" value={plantilla.debeCodigo}
                        onChange={(e) => setBorradorPlantillas((actual) => actual.map((p, i) => (i === indice ? { ...p, debeCodigo: e.target.value } : p)))}>
                        <option value="">Seleccione...</option>
                        {cuentas.map((cuenta) => <option key={cuenta.id_cuenta} value={cuenta.codigo}>{cuenta.codigo} · {cuenta.nombre}</option>)}
                      </select>
                    </Campo>
                    <Campo etiqueta="Cuenta haber" htmlFor={`cont-plantilla-haber-${indice}`}>
                      <select id={`cont-plantilla-haber-${indice}`} className="cont-select" value={plantilla.haberCodigo}
                        onChange={(e) => setBorradorPlantillas((actual) => actual.map((p, i) => (i === indice ? { ...p, haberCodigo: e.target.value } : p)))}>
                        <option value="">Seleccione...</option>
                        {cuentas.map((cuenta) => <option key={cuenta.id_cuenta} value={cuenta.codigo}>{cuenta.codigo} · {cuenta.nombre}</option>)}
                      </select>
                    </Campo>
                    <Campo etiqueta="Bs. sugeridos" htmlFor={`cont-plantilla-monto-${indice}`}>
                      <input id={`cont-plantilla-monto-${indice}`} className="cont-input" type="number" min="0" step="0.01" value={plantilla.montoSugerido}
                        onChange={(e) => setBorradorPlantillas((actual) => actual.map((p, i) => (i === indice ? { ...p, montoSugerido: e.target.value } : p)))} />
                    </Campo>
                    <button type="button" className="cont-btn cont-btn-danger cont-btn-small"
                      onClick={() => setBorradorPlantillas((actual) => actual.filter((_, i) => i !== indice))}>Quitar</button>
                  </div>
                ))}
              </div>
              <div className="cont-actions" style={{ marginTop: 12 }}>
                <button type="button" className="cont-btn cont-btn-ghost cont-btn-small" disabled={borradorPlantillas.length >= 10}
                  onClick={() => setBorradorPlantillas((actual) => [...actual, { etiqueta: '', glosa: '', debeCodigo: '', haberCodigo: '', montoSugerido: '0.00' }])}>+ Agregar plantilla</button>
                <button type="button" className="cont-btn cont-btn-primary cont-btn-small" onClick={guardarPlantillas}>Guardar plantillas</button>
              </div>
            </details>
          </>
        )}
      </Panel>

      <Panel titulo="Libro de asientos" sinEspacio>
        <div className="cont-toolbar">
          <Campo etiqueta="Desde" htmlFor="cont-asiento-desde">
            <input id="cont-asiento-desde" type="date" className="cont-input" value={filtros.desde}
              onChange={(e) => setFiltros({ ...filtros, desde: e.target.value })} />
          </Campo>
          <Campo etiqueta="Hasta" htmlFor="cont-asiento-hasta">
            <input id="cont-asiento-hasta" type="date" className="cont-input" value={filtros.hasta}
              onChange={(e) => setFiltros({ ...filtros, hasta: e.target.value })} />
          </Campo>
          <Campo etiqueta="Origen" htmlFor="cont-asiento-origen">
            <select id="cont-asiento-origen" className="cont-select" value={filtros.tipo_origen}
              onChange={(e) => setFiltros({ ...filtros, tipo_origen: e.target.value })}>
              <option value="">Todos</option>
              {TIPOS_ASIENTO.map((item) => <option key={item} value={item}>{item}</option>)}
            </select>
          </Campo>
          <Campo etiqueta="Cuenta" htmlFor="cont-asiento-cuenta">
            <select id="cont-asiento-cuenta" className="cont-select" value={filtros.id_cuenta}
              onChange={(e) => setFiltros({ ...filtros, id_cuenta: e.target.value })}>
              <option value="">Todas</option>
              {cuentas.map((cuenta) => (
                <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>{cuenta.codigo} · {cuenta.nombre}</option>
              ))}
            </select>
          </Campo>
        </div>
        <TablaDatos
          columnas={columnas}
          filas={asientos}
          idFila={(asiento) => asiento.id_asiento}
          tamano={config.filasPorPagina}
          titulo="asientos"
          archivo="asientos_contables"
          meta={meta}
          imprimir
          compacto={config.compacto}
          cargando={cargando}
          vacio="No hay asientos en el período seleccionado."
          filaClassName={(asiento) => detalle?.cabecera?.id_asiento === asiento.id_asiento ? 'cont-seleccionada' : ''}
          pie={asientos.length > 0 ? (
            <>
              <td colSpan={4}>Total del filtro</td>
              <td className="cont-num">{formatoMonto(totalDebe, config.moneda)}</td>
              <td className="cont-num">{formatoMonto(totalDebe, config.moneda)}</td>
              <td colSpan={2} />
            </>
          ) : undefined}
        />
      </Panel>

      {detalle && (
        <Panel
          titulo={`Detalle del asiento ${detalle.cabecera?.id_asiento ?? ''}`}
          descripcion={detalle.cabecera?.glosa || ''}
          acciones={puedeGestionar && detalle.cabecera?.estado === 'Contabilizado' && detalle.cabecera?.tipo_origen !== 'Reversion' && (
            <button type="button" className="cont-btn cont-btn-danger cont-btn-small" onClick={() => abrirModal('revertir')}>Revertir</button>
          )}
          sinEspacio
        >
          <div className="cont-card-body">
            <dl className="cont-detail">
              <div><dt>Fecha</dt><dd>{formatoFecha(detalle.cabecera?.fecha)}</dd></div>
              <div><dt>Origen</dt><dd>{detalle.cabecera?.tipo_origen} · {detalle.cabecera?.id_origen}</dd></div>
              <div><dt>Estado</dt><dd><Estado valor={detalle.cabecera?.estado} /></dd></div>
              <div><dt>Total</dt><dd>{formatoMonto(detalle.cabecera?.total_debe, config.moneda)}</dd></div>
            </dl>
            <div className="cont-toolbar">
              <Campo etiqueta="Buscar" htmlFor="cont-detalle-buscar">
                <input
                  id="cont-detalle-buscar"
                  className="cont-input"
                  type="search"
                  value={busquedaDetalle}
                  onChange={(evento) => setBusquedaDetalle(evento.target.value)}
                  placeholder="Código, cuenta, debe o haber"
                  aria-label="Buscar en el detalle del asiento"
                />
              </Campo>
            </div>
            <div className="cont-table-wrap">
              <table className="cont-table">
                <thead><tr><th>Código</th><th>Cuenta</th><th className="cont-num">Debe</th><th className="cont-num">Haber</th></tr></thead>
                <tbody>
                  {(() => {
                    const texto = busquedaDetalle.trim().toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '')
                    const lineas = !texto ? detalle.lineas : detalle.lineas.filter((linea) => (
                      `${linea.codigo} ${linea.cuenta} ${linea.debe} ${linea.haber}`
                        .toLowerCase()
                        .normalize('NFD')
                        .replace(/[\u0300-\u036f]/g, '')
                        .includes(texto)
                    ))
                    if (lineas.length === 0) {
                      return <tr><td colSpan={4}><Vacio>{detalle.lineas.length === 0 ? 'Este asiento no tiene líneas detalladas.' : 'No hay líneas que coincidan con la búsqueda.'}</Vacio></td></tr>
                    }
                    return lineas.map((linea) => (
                      <tr key={linea.id_detalle}>
                        <td>{linea.codigo}</td><td>{linea.cuenta}</td>
                        <td className="cont-num">{Number(linea.debe) ? formatoMonto(linea.debe, config.moneda) : '-'}</td>
                        <td className="cont-num">{Number(linea.haber) ? formatoMonto(linea.haber, config.moneda) : '-'}</td>
                      </tr>
                    ))
                  })()}
                </tbody>
              </table>
            </div>
          </div>
        </Panel>
      )}

      {modal === 'generar' && (
        <Modal
          titulo="Generar asiento"
          descripcion="Contabiliza una operación confirmada que aún no tiene asiento."
          onCerrar={() => setModal(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setModal(null)}>Cancelar</button>
              <button type="submit" form="cont-form-generar" className="cont-btn cont-btn-primary" disabled={guardando}>Generar</button>
            </>
          }
        >
          <form id="cont-form-generar" className="cont-form-grid" onSubmit={guardarGeneracion}>
            <Campo etiqueta="Tipo de operación" htmlFor="cont-generar-tipo">
              <select id="cont-generar-tipo" className="cont-select" value={generar.tipo_origen}
                onChange={(e) => setGenerar({ ...generar, tipo_origen: e.target.value })}>
                {TIPOS_ASIENTO.filter((item) => !['Reversion', 'Ajuste'].includes(item)).map((item) => (
                  <option key={item} value={item}>{item}</option>
                ))}
              </select>
            </Campo>
            <Campo etiqueta="Id de la operación" htmlFor="cont-generar-id">
              <input id="cont-generar-id" className="cont-input" type="number" min="1" required value={generar.id_origen}
                onChange={(e) => setGenerar({ ...generar, id_origen: e.target.value })} />
            </Campo>
          </form>
        </Modal>
      )}

      {modal === 'ajuste' && (
        <Modal
          titulo="Registrar ajuste contable"
          descripcion="El debe debe ser igual al haber. El asiento queda vinculado al periodo de la fecha."
          amplio
          onCerrar={() => setModal(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setModal(null)}>Cancelar</button>
              <button type="submit" form="cont-form-ajuste" className="cont-btn cont-btn-primary" disabled={guardando}>Registrar ajuste</button>
            </>
          }
        >
          <form id="cont-form-ajuste" onSubmit={guardarAjuste}>
            <div className="cont-form-grid">
              <Campo etiqueta="Fecha" htmlFor="cont-ajuste-fecha">
                <input id="cont-ajuste-fecha" type="date" className="cont-input" required value={ajuste.fecha}
                  onChange={(e) => setAjuste({ ...ajuste, fecha: e.target.value })} />
              </Campo>
              <Campo etiqueta="Glosa" htmlFor="cont-ajuste-glosa">
                <input id="cont-ajuste-glosa" className="cont-input" maxLength={200} required value={ajuste.glosa}
                  onChange={(e) => setAjuste({ ...ajuste, glosa: e.target.value })} />
              </Campo>
            </div>
            <div className="cont-lines">
              {ajuste.lineas.map((linea, indice) => (
                <div className="cont-line" key={indice}>
                  <Campo etiqueta="Cuenta" htmlFor={`cont-ajuste-cuenta-${indice}`}>
                    <select id={`cont-ajuste-cuenta-${indice}`} className="cont-select" value={linea.id_cuenta}
                      onChange={(e) => cambiarLineaAjuste(indice, { id_cuenta: e.target.value })}>
                      <option value="">Seleccione...</option>
                      {cuentas.map((cuenta) => (
                        <option key={cuenta.id_cuenta} value={cuenta.id_cuenta}>{cuenta.codigo} · {cuenta.nombre}</option>
                      ))}
                    </select>
                  </Campo>
                  <Campo etiqueta="Debe" htmlFor={`cont-ajuste-debe-${indice}`}>
                    <input id={`cont-ajuste-debe-${indice}`} className="cont-input" type="number" min="0" step="0.01" value={linea.debe}
                      onChange={(e) => cambiarLineaAjuste(indice, { debe: e.target.value, haber: '' })} />
                  </Campo>
                  <Campo etiqueta="Haber" htmlFor={`cont-ajuste-haber-${indice}`}>
                    <input id={`cont-ajuste-haber-${indice}`} className="cont-input" type="number" min="0" step="0.01" value={linea.haber}
                      onChange={(e) => cambiarLineaAjuste(indice, { haber: e.target.value, debe: '' })} />
                  </Campo>
                  <button type="button" className="cont-btn cont-btn-danger cont-btn-small"
                    disabled={ajuste.lineas.length <= 2}
                    onClick={() => setAjuste((actual) => ({ ...actual, lineas: actual.lineas.filter((_, i) => i !== indice) }))}>
                    Quitar
                  </button>
                </div>
              ))}
            </div>
            <button type="button" className="cont-btn cont-btn-ghost"
              onClick={() => setAjuste((actual) => ({ ...actual, lineas: [...actual.lineas, { id_cuenta: '', debe: '', haber: '' }] }))}>
              + Agregar línea
            </button>
            {error && <Aviso>{error}</Aviso>}
          </form>
        </Modal>
      )}

      {modal === 'revertir' && detalle?.cabecera && (
        <Modal
          titulo="Revertir asiento"
          descripcion={`Asiento ${detalle.cabecera.id_asiento} · ${formatoMonto(detalle.cabecera.total_debe, config.moneda)}`}
          onCerrar={() => setModal(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setModal(null)}>Cancelar</button>
              <button type="button" className="cont-btn cont-btn-danger" disabled={guardando || !motivo.trim()} onClick={revertir}>Revertir</button>
            </>
          }
        >
          <Campo etiqueta="Motivo" htmlFor="cont-revertir-motivo">
            <textarea id="cont-revertir-motivo" className="cont-textarea" maxLength={200} value={motivo}
              onChange={(e) => setMotivo(e.target.value)} placeholder="Explique la reversión" />
          </Campo>
        </Modal>
      )}
    </div>
  )
}
