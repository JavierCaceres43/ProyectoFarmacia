import { useEffect, useState } from "react";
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
  const [mostrarTodos, setMostrarTodos] = useState(true);
  const [error, setError] = useState("");
  const [cargando, setCargando] = useState(true);

  async function cargar() {
    setCargando(true); setError("");
    try {
      const [r1, r2, r3] = await Promise.all([
        mediosPagoApi.listar({ todos: mostrarTodos }),
        cuentasContablesApi.listar({ todas: false }),
        cuentasBancariasApi.listar(),
      ]);
      setItems(r1?.data || []); setCuentas(r2?.data || []); setBancos((r3?.data || []).filter(b => b.estado === "Activa"));
    } catch (e) { setError(e.message || "Error al cargar"); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, [mostrarTodos]);

  function onChange(e) {
    const { name, value, type, checked } = e.target;
    setForm(f => {
      const next = { ...f, [name]: type === "checkbox" ? checked : value };
      if (name === "tipo" && value === "Efectivo") next.id_cuenta_bancaria = "";
      return next;
    });
  }
  function editar(it) {
    setEditId(it.id_medio);
    setForm({ nombre: it.nombre, tipo: it.tipo, exige_referencia: !!it.exige_referencia, id_cuenta_contable: String(it.id_cuenta_contable || ""), id_cuenta_bancaria: it.id_cuenta_bancaria ? String(it.id_cuenta_bancaria) : "" });
  }
  function cancelar() { setEditId(null); setForm(vacio); }

  async function guardar(e) {
    e.preventDefault(); setError("");
    const payload = {
      nombre: form.nombre.trim(), tipo: form.tipo, exige_referencia: !!form.exige_referencia,
      id_cuenta_contable: Number(form.id_cuenta_contable),
      id_cuenta_bancaria: form.tipo === "NoEfectivo" && form.id_cuenta_bancaria ? Number(form.id_cuenta_bancaria) : null,
    };
    try {
      if (editId) await mediosPagoApi.modificar(editId, { nombre: payload.nombre, id_cuenta_contable: payload.id_cuenta_contable });
      else await mediosPagoApi.crear(payload);
      cancelar(); await cargar();
    } catch (e2) { setError(e2.message || "Error al guardar"); }
  }

  async function toggle(it) {
    setError("");
    try {
      if (it.estado === "Habilitado") await mediosPagoApi.deshabilitar(it.id_medio);
      else await mediosPagoApi.habilitar(it.id_medio);
      await cargar();
    } catch (e) { setError(e.message || "Error al cambiar estado"); }
  }

  return (
    <div style={{ padding: 24, maxWidth: 1200 }}>
      <h2>Medios de pago</h2>
      {error && <div style={{ color: "#b00020", marginBottom: 12 }}>{error}</div>}
      <label style={{ display: "block", marginBottom: 12 }}><input type="checkbox" checked={mostrarTodos} onChange={e => setMostrarTodos(e.target.checked)} /> Mostrar deshabilitados</label>
      <form onSubmit={guardar} style={{ display: "grid", gap: 8, gridTemplateColumns: "repeat(6, minmax(0,1fr))", marginBottom: 16 }}>
        <input name="nombre" placeholder="Nombre" value={form.nombre} onChange={onChange} maxLength={50} required />
        <select name="tipo" value={form.tipo} onChange={onChange} disabled={!!editId}><option value="Efectivo">Efectivo</option><option value="NoEfectivo">NoEfectivo</option></select>
        <label style={{ display: "flex", alignItems: "center", gap: 6 }}><input type="checkbox" name="exige_referencia" checked={form.exige_referencia} onChange={onChange} disabled={!!editId} /> Exige ref.</label>
        <select name="id_cuenta_contable" value={form.id_cuenta_contable} onChange={onChange} required>
          <option value="">Cuenta contable...</option>
          {cuentas.map(c => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} - {c.nombre}</option>)}
        </select>
        <select name="id_cuenta_bancaria" value={form.id_cuenta_bancaria} onChange={onChange} disabled={!!editId || form.tipo === "Efectivo"}>
          <option value="">Cuenta bancaria...</option>
          {bancos.map(b => <option key={b.id_cuenta} value={b.id_cuenta}>{b.banco} {b.numero} ({b.moneda})</option>)}
        </select>
        <div style={{ display: "flex", gap: 8 }}>
          <button type="submit">{editId ? "Guardar" : "Registrar"}</button>
          {editId && <button type="button" onClick={cancelar}>Cancelar</button>}
        </div>
      </form>
      {editId && <p style={{ color: "#555" }}>En edición solo se permite cambiar nombre y cuenta contable (regla TES-01).</p>}
      {cargando ? <p>Cargando...</p> : (
        <table width="100%" cellPadding="6" style={{ borderCollapse: "collapse" }}>
          <thead><tr><th align="left">Nombre</th><th>Tipo</th><th>Ref.</th><th align="left">Cuenta contable</th><th align="left">Cuenta bancaria</th><th>Estado</th><th>Acciones</th></tr></thead>
          <tbody>
            {items.map(it => (
              <tr key={it.id_medio} style={{ borderTop: "1px solid #ddd" }}>
                <td>{it.nombre}</td><td align="center">{it.tipo}</td><td align="center">{it.exige_referencia ? "Sí" : "No"}</td>
                <td>{it.cuenta_codigo ? `${it.cuenta_codigo} - ${it.cuenta_nombre}` : it.id_cuenta_contable}</td>
                <td>{it.banco ? `${it.banco} ${it.cuenta_bancaria_numero || ""}` : "-"}</td>
                <td align="center">{it.estado}</td>
                <td align="center">
                  <button onClick={() => editar(it)}>Editar</button>{" "}
                  <button onClick={() => toggle(it)}>{it.estado === "Habilitado" ? "Deshabilitar" : "Habilitar"}</button>
                </td>
              </tr>
            ))}
            {!items.length && <tr><td colSpan="7">Sin medios de pago.</td></tr>}
          </tbody>
        </table>
      )}
    </div>
  );
}
