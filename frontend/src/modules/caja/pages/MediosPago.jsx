import { useEffect, useState } from "react";
import ConfirmDialog from '../components/ConfirmTesoreria.jsx';
import TablaDatos from '../components/TablaDatos.jsx';
import { mediosPagoApi } from "../services/mediosPagoApi.js";
import { cuentasContablesApi } from "../services/cuentasContablesApi.js";
import { cuentasBancariasApi } from "../services/cuentasBancariasApi.js";

const vacio = { nombre: "", tipo: "Efectivo", exige_referencia: false, id_cuenta_contable: "", id_cuenta_bancaria: "" };

export default function MediosPago() {
  const [items, setItems] = useState([]);
  const [cuentas, setCuentas] = useState([]);
  const [bancos, setBancos] = useState([]);
  const [form, setForm] = useState(vacio);
  const [editId, setEditId] = useState(null);
  const [modal, setModal] = useState(false);
  const [busqueda, setBúsqueda] = useState("");
  const [filtroEstado, setFiltroEstado] = useState("Todos");
  const [error, setError] = useState("");
  const [cargando, setCargando] = useState(true);
  const [enviando, setEnviando] = useState(false);
  const [confirm, setConfirm] = useState(null);

  async function cargar() {
    setCargando(true); setError("");
    try {
      const [r1, r2, r3] = await Promise.all([
        mediosPagoApi.listar({ todos: true, busqueda: busqueda.trim() }),
        cuentasContablesApi.listar({ todas: false }),
        cuentasBancariasApi.listar(),
      ]);
      setItems(r1?.data || []); setCuentas(r2?.data || []); setBancos((r3?.data || []).filter(b => b.estado === "Activa"));
    } catch (e) { setError(e.message || "Error al cargar"); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []); // eslint-disable-line

  function abrirNuevo() { setEditId(null); setForm(vacio); setModal(true); setError(""); }
  function editar(it) { setEditId(it.id_medio); setForm({ nombre: it.nombre, tipo: it.tipo, exige_referencia: !!it.exige_referencia, id_cuenta_contable: String(it.id_cuenta_contable || ""), id_cuenta_bancaria: it.id_cuenta_bancaria ? String(it.id_cuenta_bancaria) : "" }); setModal(true); setError(""); }
  function cerrar() { if (enviando) return; setModal(false); setEditId(null); setForm(vacio); }
  function onChange(e) {
    const { name, value, type, checked } = e.target;
    setForm(f => { const next = { ...f, [name]: type === "checkbox" ? checked : value }; if (name === "tipo" && value === "Efectivo") next.id_cuenta_bancaria = ""; return next; });
  }

  async function guardar(e) {
    e.preventDefault(); if (enviando) return;
    setEnviando(true); setError("");
    const payload = {
      nombre: form.nombre.trim(), tipo: form.tipo, exige_referencia: !!form.exige_referencia,
      id_cuenta_contable: Number(form.id_cuenta_contable),
      id_cuenta_bancaria: form.tipo === "NoEfectivo" && form.id_cuenta_bancaria ? Number(form.id_cuenta_bancaria) : null,
    };
    try {
      if (editId) await mediosPagoApi.modificar(editId, { nombre: payload.nombre, id_cuenta_contable: payload.id_cuenta_contable, id_cuenta_bancaria: payload.id_cuenta_bancaria });
      else await mediosPagoApi.crear(payload);
      cerrar(); await cargar();
    } catch (e2) { setError(e2.message || "Error al guardar"); }
    finally { setEnviando(false); }
  }

  async function toggle(it) {
    if (enviando) return;
    setEnviando(true); setError("");
    try {
      if (it.estado === "Habilitado") await mediosPagoApi.deshabilitar(it.id_medio);
      else await mediosPagoApi.habilitar(it.id_medio);
      await cargar();
    } catch (e) { setError(e.message || "Error al cambiar estado"); }
    finally { setEnviando(false); }
  }

  async function eliminar(it) {
    if (enviando) return;
    setEnviando(true); setError("");
    try { await mediosPagoApi.eliminar(it.id_medio); await cargar(); }
    catch (e) { setError(e.message || "Error al eliminar"); }
    finally { setEnviando(false); }
  }

  function pedirToggle(it) {
    if (enviando) return;
    const habilitado = it.estado === "Habilitado";
    setConfirm({
      title: habilitado ? "Deshabilitar medio de pago" : "Habilitar medio de pago",
      message: `¿Desea ${habilitado ? "deshabilitar" : "habilitar"} el medio de pago ${it.nombre}?`,
      confirmLabel: habilitado ? "Deshabilitar" : "Habilitar",
      confirmTone: habilitado ? "danger" : "primary",
      action: () => toggle(it),
    });
  }

  function pedirEliminar(it) {
    if (enviando) return;
    setConfirm({
      title: "Eliminar medio de pago",
      message: `¿Eliminar el medio de pago ${it.nombre}? Solo se permite si nunca fue usado.`,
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
    { clave: 'nombre', titulo: 'Nombre' },
    { clave: 'tipo', titulo: 'Tipo', alinear: 'centro' },
    { clave: 'exige_referencia', titulo: 'Ref.', alinear: 'centro', valor: it => it.exige_referencia ? 'Sí' : 'No' },
    {
      clave: 'cuenta_contable', titulo: 'Cuenta contable',
      valor: it => it.cuenta_codigo ? `${it.cuenta_codigo} - ${it.cuenta_nombre}` : it.id_cuenta_contable,
    },
    {
      clave: 'cuenta_bancaria', titulo: 'Cuenta bancaria',
      valor: it => it.banco ? `${it.banco} ${it.cuenta_bancaria_numero || ''}`.trim() : '-',
    },
    { clave: 'estado', titulo: 'Estado', alinear: 'centro' },
    {
      clave: 'acciones', titulo: 'Acciones', exportar: false,
      render: it => (
        <div className="cell-actions">
          <button onClick={() => editar(it)} disabled={enviando}>Editar</button>{" "}
          <button onClick={() => pedirToggle(it)} disabled={enviando}>{it.estado === "Habilitado" ? "Deshabilitar" : "Habilitar"}</button>{" "}
          <button onClick={() => pedirEliminar(it)} disabled={enviando}>Eliminar</button>
        </div>
      ),
    },
  ];

  const meta = { Estado: filtroEstado, Búsqueda: busqueda.trim() || '-' };

  return (
    <div style={{ padding: 24, maxWidth: 1200 }}>
      <h2>Medios de pago</h2>
      <div aria-live="polite">{error && <div style={{ color: "#b00020", marginBottom: 12 }}>{error}</div>}</div>
      <div style={{ display: "flex", gap: 8, marginBottom: 12, flexWrap: "wrap" }}>
        <label htmlFor="mp-buscar" style={{display:"none"}}>Búsqueda</label>
        <input id="mp-buscar" placeholder="Buscar por nombre o número" value={busqueda} onChange={e => setBúsqueda(e.target.value)} />
        <button onClick={cargar} disabled={cargando || enviando}>Buscar</button>
        <label htmlFor="mp-filtro" style={{display:"none"}}>Estado</label><select id="mp-filtro" value={filtroEstado} onChange={e => setFiltroEstado(e.target.value)}>
          <option value="Todos">Todos</option><option value="Habilitado">Habilitado</option><option value="Deshabilitado">Deshabilitado</option>
        </select>
        <button onClick={abrirNuevo} disabled={enviando}>Nuevo medio de pago</button>
        <button type="button" className="btn btn-outline" disabled={enviando} onClick={() => { setEditId(null); setForm({ ...vacio, nombre:'Efectivo', tipo:'Efectivo', exige_referencia:false }); setModal(true); }}>Plantilla Efectivo</button>
        <button type="button" className="btn btn-outline" disabled={enviando} onClick={() => { setEditId(null); setForm({ ...vacio, nombre:'QR', tipo:'NoEfectivo', exige_referencia:true }); setModal(true); }}>Plantilla QR</button>
        <button type="button" className="btn btn-outline" disabled={enviando} onClick={() => { setEditId(null); setForm({ ...vacio, nombre:'Transferencia', tipo:'NoEfectivo', exige_referencia:true }); setModal(true); }}>Plantilla Transferencia</button>
        <button type="button" className="btn btn-outline" disabled={enviando} onClick={() => { setEditId(null); setForm({ ...vacio, nombre:'Tarjeta POS', tipo:'NoEfectivo', exige_referencia:true }); setModal(true); }}>Plantilla Tarjeta POS</button>
      </div>
      <p style={{ margin: "0 0 10px", color: "#555" }}>Efectivo no puede asociarse a cuenta bancaria. QR, transferencia y tarjeta sí pueden llevarla.</p>
      <TablaDatos
        columnas={columnas}
        filas={filtrados}
        idFila={it => it.id_medio}
        titulo="medios de pago"
        archivo="medios-pago"
        cargando={cargando}
        vacio={'Todavía no hay medios de pago. Use "Nuevo medio de pago" o una plantilla rápida.'}
        meta={meta}
        buscar={false}
        filaClassName={it => it.estado === "Deshabilitado" ? 'caja-fila-anulada' : undefined}
        imprimir
      />

      {modal && (
        <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,.35)", display: "flex", alignItems: "center", justifyContent: "center" }}>
          <form onSubmit={guardar} style={{ background: "#fff", padding: 20, minWidth: 460, display: "grid", gap: 8 }}>
            <h3>{editId ? "Editar medio de pago" : "Nuevo medio de pago"}</h3>
            <input name="nombre" placeholder="Nombre" value={form.nombre} onChange={onChange} maxLength={50} required disabled={enviando} />
            <select name="tipo" value={form.tipo} onChange={onChange} disabled={!!editId || enviando}><option value="Efectivo">Efectivo</option><option value="NoEfectivo">NoEfectivo</option></select>
            <label style={{ display: "flex", gap: 6, alignItems: "center" }}><input type="checkbox" name="exige_referencia" checked={form.exige_referencia} onChange={onChange} disabled={!!editId || enviando} /> Exige referencia</label>
            <select name="id_cuenta_contable" value={form.id_cuenta_contable} onChange={onChange} required disabled={enviando}>
              <option value="">Cuenta contable...</option>
              {cuentas.map(c => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} - {c.nombre}</option>)}
            </select>
            <select name="id_cuenta_bancaria" value={form.id_cuenta_bancaria} onChange={onChange} disabled={enviando || form.tipo === "Efectivo"}>
              <option value="">Cuenta bancaria (solo NoEfectivo; vacío conserva la actual)...</option>
              {bancos.map(b => <option key={b.id_cuenta} value={b.id_cuenta}>{b.banco} - {b.numero} ({b.moneda})</option>)}
            </select>
            {editId && <small style={{ color: "#555" }}>En edición puede cambiar nombre, cuenta contable y cuenta bancaria activa.</small>}
            <div style={{ display: "flex", gap: 8, justifyContent: "flex-end" }}>
              <button type="button" onClick={cerrar} disabled={enviando}>Cancelar</button>
              <button type="submit" disabled={enviando}>{enviando ? "Guardando..." : "Guardar"}</button>
            </div>
          </form>
        </div>
      )}
      <ConfirmDialog open={!!confirm} title={confirm?.title} message={confirm?.message} confirmLabel={confirm?.confirmLabel} confirmTone={confirm?.confirmTone || "danger"} onCancel={() => !enviando && setConfirm(null)} onConfirm={ejecutarConfirmado} busy={enviando} />
    </div>
  );
}
