import { useEffect, useMemo, useState } from 'react'
import { contabilidadApi } from '../services/contabilidadApi.js'
import { NATURALEZAS, TIPOS_CUENTA } from '../constantes.js'
import { useAuth } from '../../../services/AuthProvider.jsx'
import { Aviso, Campo, Confirmar, Encabezado, Estado, Modal, Panel } from '../components/Ui.jsx'
import TablaDatos from '../components/TablaDatos.jsx'
import { useConfigContabilidad } from '../context/ConfigContabilidadContext.jsx'

const normalizar = (texto) =>
  String(texto || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()

const FORMULARIO_VACIO = { codigo: '', nombre: '', tipo: 'Activo', naturaleza: 'Deudora' }

export default function PlanCuentas() {
  const { tienePermiso } = useAuth()
  const { config } = useConfigContabilidad()
  const puedeGestionar = tienePermiso('CONTABILIDAD_GESTIONAR')

  const [cuentas, setCuentas] = useState([])
  const [soloActivas, setSoloActivas] = useState(true)
  const [texto, setTexto] = useState('')
  const [tipo, setTipo] = useState('')
  const [cargando, setCargando] = useState(true)
  const [error, setError] = useState('')
  const [aviso, setAviso] = useState('')
  const [formulario, setFormulario] = useState(null)
  const [confirmacion, setConfirmacion] = useState(null)
  const [guardando, setGuardando] = useState(false)

  async function cargar() {
    setCargando(true)
    setError('')
    try {
      const datos = await contabilidadApi.listarCuentas({ solo_activas: soloActivas ? 1 : 0 })
      setCuentas(Array.isArray(datos) ? datos : [])
    } catch (err) {
      setError(err?.message || 'No se pudo cargar el plan de cuentas.')
      setCuentas([])
    } finally {
      setCargando(false)
    }
  }

  useEffect(() => { cargar() }, [soloActivas])

  const filtradas = useMemo(() => {
    const busqueda = normalizar(texto.trim())
    return cuentas.filter((cuenta) => {
      if (tipo && cuenta.tipo !== tipo) return false
      if (!busqueda) return true
      return normalizar(cuenta.codigo).includes(busqueda) || normalizar(cuenta.nombre).includes(busqueda)
    })
  }, [cuentas, texto, tipo])

  const activas = cuentas.filter((c) => c.estado === 'Activa').length
  const bloqueadas = cuentas.filter((c) => c.estado === 'Bloqueada').length

  const columnas = useMemo(() => [
    { clave: 'codigo', titulo: 'Código', ancho: '110px', ocultar: !config.mostrarCodigos },
    { clave: 'nombre', titulo: 'Cuenta' },
    { clave: 'tipo', titulo: 'Tipo' },
    { clave: 'naturaleza', titulo: 'Naturaleza' },
    { clave: 'estado', titulo: 'Estado', render: (cuenta) => <Estado valor={cuenta.estado} /> },
    ...(puedeGestionar ? [{
      clave: 'accion',
      titulo: 'Acción',
      alinear: 'der',
      valor: (cuenta) => cuenta.estado,
      render: (cuenta) => cuenta.estado === 'Activa' && (
        <button
          type="button"
          className="cont-btn cont-btn-danger cont-btn-small"
          disabled={guardando}
          onClick={() => setConfirmacion(cuenta)}
        >
          Bloquear
        </button>
      ),
    }] : []),
  ], [config.mostrarCodigos, puedeGestionar, guardando])

  async function registrar(evento) {
    evento.preventDefault()
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.registrarCuenta(formulario)
      setFormulario(null)
      setAviso('Cuenta contable registrada correctamente.')
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo registrar la cuenta.')
    } finally {
      setGuardando(false)
    }
  }

  async function bloquear() {
    setGuardando(true)
    setError('')
    try {
      await contabilidadApi.bloquearCuenta(confirmacion.id_cuenta)
      setConfirmacion(null)
      setAviso(`La cuenta ${confirmacion.codigo} fue bloqueada.`)
      await cargar()
    } catch (err) {
      setError(err?.message || 'No se pudo bloquear la cuenta.')
    } finally {
      setGuardando(false)
    }
  }

  return (
    <div className="cont-page">
      <Encabezado
        titulo="Plan de cuentas"
        descripcion="Catálogo de cuentas usado por los modelos contables, asientos y reportes."
        acciones={puedeGestionar && (
          <button type="button" className="cont-btn cont-btn-primary" onClick={() => { setError(''); setAviso(''); setFormulario({ ...FORMULARIO_VACIO }) }}>
            Nueva cuenta
          </button>
        )}
      />

      {error && <Aviso>{error}</Aviso>}
      {aviso && <Aviso tipo="ok">{aviso}</Aviso>}

      <div className="cont-kpis">
        <div className="cont-kpi"><span className="cont-kpi-label">Cuentas listadas</span><span className="cont-kpi-value">{cuentas.length}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Activas</span><span className="cont-kpi-value">{activas}</span></div>
        <div className="cont-kpi"><span className="cont-kpi-label">Bloqueadas</span><span className="cont-kpi-value">{bloqueadas}</span></div>
      </div>

      <Panel
        titulo="Cuentas contables"
        descripcion="El código es único y no se puede editar después de crear la cuenta."
        sinEspacio
      >
        <div className="cont-toolbar">
          <Campo etiqueta="Buscar" htmlFor="cont-cuenta-buscar">
            <input
              id="cont-cuenta-buscar"
              className="cont-input"
              value={texto}
              onChange={(e) => setTexto(e.target.value)}
              placeholder="Código o nombre"
            />
          </Campo>
          <Campo etiqueta="Tipo" htmlFor="cont-cuenta-tipo">
            <select id="cont-cuenta-tipo" className="cont-select" value={tipo} onChange={(e) => setTipo(e.target.value)}>
              <option value="">Todos</option>
              {TIPOS_CUENTA.map((item) => <option key={item} value={item}>{item}</option>)}
            </select>
          </Campo>
          <label className="cont-check">
            <input type="checkbox" checked={soloActivas} onChange={(e) => setSoloActivas(e.target.checked)} />
            Solo activas
          </label>
        </div>

        <TablaDatos
          columnas={columnas}
          filas={filtradas}
          idFila={(cuenta) => cuenta.id_cuenta}
          tamano={config.filasPorPagina}
          titulo="cuentas"
          archivo="plan_cuentas.csv"
          buscar={false}
          imprimir
          compacto={config.compacto}
          cargando={cargando}
        />
      </Panel>

      {formulario && (
        <Modal
          titulo="Nueva cuenta contable"
          descripcion="Revise el código con el responsable contable antes de guardar."
          onCerrar={() => setFormulario(null)}
          pie={
            <>
              <button type="button" className="cont-btn cont-btn-ghost" onClick={() => setFormulario(null)}>Cancelar</button>
              <button type="submit" form="cont-form-cuenta" className="cont-btn cont-btn-primary" disabled={guardando}>Guardar</button>
            </>
          }
        >
          <form id="cont-form-cuenta" onSubmit={registrar} className="cont-form-grid">
            <Campo etiqueta="Código" htmlFor="cont-cuenta-codigo">
              <input id="cont-cuenta-codigo" className="cont-input" maxLength={20} required
                value={formulario.codigo} onChange={(e) => setFormulario({ ...formulario, codigo: e.target.value })} />
            </Campo>
            <Campo etiqueta="Nombre" htmlFor="cont-cuenta-nombre">
              <input id="cont-cuenta-nombre" className="cont-input" maxLength={100} required
                value={formulario.nombre} onChange={(e) => setFormulario({ ...formulario, nombre: e.target.value })} />
            </Campo>
            <Campo etiqueta="Tipo" htmlFor="cont-cuenta-nuevo-tipo">
              <select id="cont-cuenta-nuevo-tipo" className="cont-select" value={formulario.tipo}
                onChange={(e) => setFormulario({ ...formulario, tipo: e.target.value })}>
                {TIPOS_CUENTA.map((item) => <option key={item} value={item}>{item}</option>)}
              </select>
            </Campo>
            <Campo etiqueta="Naturaleza" htmlFor="cont-cuenta-naturaleza">
              <select id="cont-cuenta-naturaleza" className="cont-select" value={formulario.naturaleza}
                onChange={(e) => setFormulario({ ...formulario, naturaleza: e.target.value })}>
                {NATURALEZAS.map((item) => <option key={item} value={item}>{item}</option>)}
              </select>
            </Campo>
          </form>
        </Modal>
      )}

      {confirmacion && (
        <Confirmar
          titulo="Bloquear cuenta"
          mensaje={`¿Bloquear la cuenta ${confirmacion.codigo} — ${confirmacion.nombre}? No se podrá usar en nuevos asientos ni modelos activos.`}
          etiqueta="Bloquear"
          peligro
          onCancelar={() => setConfirmacion(null)}
          onConfirmar={bloquear}
        />
      )}
    </div>
  )
}
