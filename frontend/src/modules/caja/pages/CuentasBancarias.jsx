import { useEffect, useState } from "react";
import ConfirmDialog from '../components/ConfirmTesoreria.jsx';
import TablaDatos from '../components/TablaDatos.jsx';
import { cuentasBancariasApi } from "../services/cuentasBancariasApi";
import { contabilidadApi } from "../../contabilidad/services/contabilidadApi";
import { resumenFinancieroApi } from "../services/resumenFinancieroApi";
import "../caja.css";

const vacio = { banco: "", numero: "", moneda: "BOB", id_cuenta_contable: "", saldo_inicial: "" };

export default function CuentasBancarias() {
  const [items, setItems] = useState([]);
  const [cuentas, setCuentas] = useState([]);
  const [busqueda, setBusqueda] = useState("");
  const [cargando, setCargando] = useState(true);
  const [enviando, setEnviando] = useState(false);
  const [error, setError] = useState("");
  const [modal, setModal] = useState(false);
  const [editId, setEditId] = useState(null);
  const [form, setForm] = useState(vacio);
  const [confirm, setConfirm] = useState(null);
  const [saldosIniciales, setSaldosIniciales] = useState({});
  const [filtroEstado, setFiltroEstado] = useState("Todos");

  async function cargar() {
    setCargando(true); setError("");
    try {
      const [r1, r2, r3] = await Promise.all([
        cuentasBancariasApi.listar({ busqueda: busqueda.trim() }),
        contabilidadApi.listarCuentas({ todas: false }),
        resumenFinancieroApi.obtener(),
      ]);
      setItems(r1?.data || []);
      setCuentas(r2?.data || []);
      const cuentasResumen = r3?.data?.cuentas || [];
      setSaldosIniciales(Object.fromEntries(cuentasResumen.map(c => [c.id_registro, c.saldo_inicial])));
    } catch (e) { setError(e.message || "Error al cargar"); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []); // eslint-disable-line

  function abrirNuevo() { setEditId(null); setForm(vacio); setModal(true); setError(""); }
  function editar(it) {
    setEditId(it.id_cuenta);
    setForm({
      banco: it.banco,
      numero: it.numero,
      moneda: it.moneda,
      id_cuenta_contable: String(it.id_cuenta_contable || ""),
      saldo_inicial: saldosIniciales[it.id_cuenta] == null ? "" : String(saldosIniciales[it.id_cuenta]),
    });
    setModal(true); setError("");
  }
  function cerrar() { if (enviando) return; setModal(false); setEditId(null); setForm(vacio); }
  function onChange(e) { setForm(f => ({ ...f, [e.target.name]: e.target.value })); }

  async function guardar(e) {
    e.preventDefault(); if (enviando) return;
    const saldoInicial = form.saldo_inicial === "" ? null : Number(form.saldo_inicial);
    if (form.saldo_inicial !== "" && (!Number.isFinite(saldoInicial) || saldoInicial < 0)) {
      setError("El saldo inicial debe ser mayor o igual a cero."); return;
    }
    setEnviando(true); setError("");
    const payload = { banco: form.banco.trim(), numero: form.numero.trim(), moneda: form.moneda, id_cuenta_contable: Number(form.id_cuenta_contable), saldo_inicial: saldoInicial };
    try {
      if (editId) await cuentasBancariasApi.modificar(editId, payload);
      else await cuentasBancariasApi.crear(payload);
      cerrar(); await cargar();
    } catch (e2) { setError(e2.message || "Error al guardar"); }
    finally { setEnviando(false); }
  }

  async function toggleEstado(it) {
    if (enviando) return;
    setEnviando(true); setError("");
    try {
      if (it.estado === "Activa") await cuentasBancariasApi.inactivar(it.id_cuenta);
      else await cuentasBancariasApi.habilitar(it.id_cuenta);
      await cargar();
    } catch (e) { setError(e.message || "Error al cambiar estado"); }
    finally { setEnviando(false); }
  }

  async function eliminar(it) {
    if (enviando) return;
    setEnviando(true); setError("");
    try { await cuentasBancariasApi.eliminar(it.id_cuenta); await cargar(); }
    catch (e) { setError(e.message || "Error al eliminar"); }
    finally { setEnviando(false); }
  }

  function pedirToggleEstado(it) {
    if (enviando) return;
    const activa = it.estado === "Activa";
    setConfirm({
      title: activa ? "Inactivar cuenta bancaria" : "Habilitar cuenta bancaria",
      message: `¿Desea ${activa ? "inactivar" : "habilitar"} la cuenta bancaria ${it.banco} ${it.numero}?`,
      confirmLabel: activa ? "Inactivar" : "Habilitar",
      confirmTone: activa ? "danger" : "primary",
      action: () => toggleEstado(it),
    });
  }

  function pedirEliminar(it) {
    if (enviando) return;
    setConfirm({
      title: "Eliminar cuenta bancaria",
      message: `¿Eliminar la cuenta bancaria ${it.banco} ${it.numero}? Solo se permite si nunca fue usada.`,
      confirmLabel: "Eliminar",
      confirmTone: "danger",
      action: () => eliminar(it),
    });
  }

  async function ejecutarConfirmado() {
    const accion = confirm?.action;
    setConfirm(null);
    if (accion) await accion();
  }

  const filtrados = items.filter(it => filtroEstado === "Todos" ? true : it.estado === filtroEstado);

  const columnas = [
    { clave: 'banco', titulo: 'Banco' },
    { clave: 'numero', titulo: 'Número' },
    { clave: 'moneda', titulo: 'Moneda', alinear: 'centro' },
    {
      clave: 'cuenta_contable', titulo: 'Cuenta contable',
      valor: it => it.cuenta_codigo ? `${it.cuenta_codigo} - ${it.cuenta_nombre}` : it.id_cuenta_contable,
    },
    {
      clave: 'saldo_inicial', titulo: 'Saldo inicial', alinear: 'num',
      valor: it => saldosIniciales[it.id_cuenta] == null ? 0 : Number(saldosIniciales[it.id_cuenta]),
      render: it => saldosIniciales[it.id_cuenta] == null ? '0.00' : Number(saldosIniciales[it.id_cuenta]).toFixed(2),
    },
    { clave: 'estado', titulo: 'Estado', alinear: 'centro' },
    {
      clave: 'acciones', titulo: 'Acciones', exportar: false,
      render: it => (
        <div className="cell-actions">
          <button onClick={() => editar(it)} disabled={enviando}>Editar</button>{" "}
          <button onClick={() => pedirToggleEstado(it)} disabled={enviando}>{it.estado === "Activa" ? "Inactivar" : "Habilitar"}</button>{" "}
          <button onClick={() => pedirEliminar(it)} disabled={enviando}>Eliminar</button>
        </div>
      ),
    },
  ];

  const meta = { Estado: filtroEstado, Búsqueda: busqueda.trim() || '-' };

  return (
    <div style={{ padding: 24, maxWidth: 1100 }}>
      <h2>Cuentas bancarias</h2>
      {error && <div style={{ color: "#b00020", marginBottom: 12 }} aria-live="polite">{error}</div>}
      <div style={{ display: "flex", gap: 8, marginBottom: 12, flexWrap: "wrap" }}>
        <label htmlFor="cb-buscar" style={{display:"none"}}>Búsqueda</label>
        <input id="cb-buscar" placeholder="Buscar banco, número o moneda" value={busqueda} onChange={e => setBusqueda(e.target.value)} />
        <button onClick={cargar} disabled={cargando || enviando}>Buscar</button>
        <label htmlFor="cb-filtro" style={{display:"none"}}>Estado</label>
        <select id="cb-filtro" value={filtroEstado} onChange={e => setFiltroEstado(e.target.value)}>
          <option value="Todos">Todos</option><option value="Activa">Activa</option><option value="Inactiva">Inactiva</option>
        </select>
        <button onClick={abrirNuevo} disabled={enviando}>Nueva cuenta bancaria</button>
      </div>
      <TablaDatos
        columnas={columnas}
        filas={filtrados}
        idFila={it => it.id_cuenta}
        titulo="cuentas bancarias"
        archivo="cuentas-bancarias"
        cargando={cargando}
        vacio={'Todavía no hay cuentas bancarias. Pulse "Nueva cuenta bancaria" para registrar la primera.'}
        meta={meta}
        buscar={false}
        filaClassName={it => it.estado === "Inactiva" ? 'caja-fila-anulada' : undefined}
        imprimir
      />

      {modal && (
        <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,.35)", display: "flex", alignItems: "center", justifyContent: "center" }}>
          <form onSubmit={guardar} style={{ background: "#fff", padding: 20, borderRadius: 8, width: 440 }}>
            <h3 style={{ marginTop: 0 }}>{editId ? "Editar cuenta bancaria" : "Nueva cuenta bancaria"}</h3>
            <div style={{ display: "grid", gap: 10 }}>
              <label>Banco<input name="banco" value={form.banco} onChange={onChange} required maxLength={100} style={{ width: "100%" }} /></label>
              <label>Número<input name="numero" value={form.numero} onChange={onChange} required maxLength={50} style={{ width: "100%" }} /></label>
              <label>Moneda<select name="moneda" value={form.moneda} onChange={onChange} style={{ width: "100%" }}><option value="BOB">BOB</option><option value="USD">USD</option></select></label>
              <label>Cuenta contable asociada
                <select name="id_cuenta_contable" value={form.id_cuenta_contable} onChange={onChange} required style={{ width: "100%" }}>
                  <option value="">Seleccione...</option>
                  {cuentas.map(c => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} - {c.nombre}</option>)}
                </select>
              </label>
              <label>Saldo inicial (opcional)
                <input name="saldo_inicial" type="number" min="0" step="0.01" value={form.saldo_inicial} onChange={onChange} style={{ width: "100%" }} />
              </label>
            </div>
            <div style={{ marginTop: 16, display: "flex", gap: 8, justifyContent: "flex-end" }}>
              <button type="button" onClick={cerrar} disabled={enviando}>Cancelar</button>
              <button type="submit" disabled={enviando}>{enviando ? "Guardando..." : "Guardar"}</button>
            </div>
          </form>
        </div>
      )}
      <ConfirmDialog
        open={!!confirm}
        title={confirm?.title}
        message={confirm?.message}
        confirmLabel={confirm?.confirmLabel}
        confirmTone={confirm?.confirmTone}
        busy={enviando}
        onCancel={() => !enviando && setConfirm(null)}
        onConfirm={ejecutarConfirmado}
      />
    </div>
  );
}
