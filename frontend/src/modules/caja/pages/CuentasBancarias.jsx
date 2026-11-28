import { useEffect, useState } from "react";
import { cuentasBancariasApi } from "../services/cuentasBancariasApi.js";
import { cuentasContablesApi } from "../services/cuentasContablesApi.js";

const vacio = { banco: "", numero: "", moneda: "BOB", id_cuenta_contable: "" };

export default function CuentasBancarias() {
  const [items, setItems] = useState([]);
  const [cuentas, setCuentas] = useState([]);
  const [form, setForm] = useState(vacio);
  const [editId, setEditId] = useState(null);
  const [error, setError] = useState("");
  const [cargando, setCargando] = useState(true);

  async function cargar() {
    setCargando(true); setError("");
    try {
      const [r1, r2] = await Promise.all([cuentasBancariasApi.listar(), cuentasContablesApi.listar({ todas: false })]);
      setItems(r1?.data || []);
      setCuentas(r2?.data || []);
    } catch (e) { setError(e.message || "Error al cargar"); }
    finally { setCargando(false); }
  }
  useEffect(() => { cargar(); }, []);

  function onChange(e) { setForm(f => ({ ...f, [e.target.name]: e.target.value })); }
  function editar(it) { setEditId(it.id_cuenta); setForm({ banco: it.banco, numero: it.numero, moneda: it.moneda, id_cuenta_contable: String(it.id_cuenta_contable || "") }); }
  function cancelar() { setEditId(null); setForm(vacio); }

  async function guardar(e) {
    e.preventDefault(); setError("");
    const payload = { banco: form.banco.trim(), numero: form.numero.trim(), moneda: form.moneda, id_cuenta_contable: Number(form.id_cuenta_contable) };
    try {
      if (editId) await cuentasBancariasApi.modificar(editId, payload);
      else await cuentasBancariasApi.crear(payload);
      cancelar(); await cargar();
    } catch (e2) { setError(e2.message || "Error al guardar"); }
  }

  async function inactivar(id) {
    if (!window.confirm("¿Inactivar esta cuenta bancaria?")) return;
    setError("");
    try { await cuentasBancariasApi.inactivar(id); await cargar(); }
    catch (e) { setError(e.message || "Error al inactivar"); }
  }

  return (
    <div style={{ padding: 24, maxWidth: 1100 }}>
      <h2>Cuentas bancarias</h2>
      {error && <div style={{ color: "#b00020", marginBottom: 12 }}>{error}</div>}
      <form onSubmit={guardar} style={{ display: "grid", gap: 8, gridTemplateColumns: "repeat(5, minmax(0,1fr))", marginBottom: 16 }}>
        <input name="banco" placeholder="Banco" value={form.banco} onChange={onChange} maxLength={80} required />
        <input name="numero" placeholder="Número" value={form.numero} onChange={onChange} maxLength={30} required />
        <select name="moneda" value={form.moneda} onChange={onChange}><option value="BOB">BOB</option><option value="USD">USD</option></select>
        <select name="id_cuenta_contable" value={form.id_cuenta_contable} onChange={onChange} required>
          <option value="">Cuenta contable...</option>
          {cuentas.map(c => <option key={c.id_cuenta} value={c.id_cuenta}>{c.codigo} - {c.nombre}</option>)}
        </select>
        <div style={{ display: "flex", gap: 8 }}>
          <button type="submit">{editId ? "Guardar" : "Registrar"}</button>
          {editId && <button type="button" onClick={cancelar}>Cancelar</button>}
        </div>
      </form>
      {cargando ? <p>Cargando...</p> : (
        <table width="100%" cellPadding="6" style={{ borderCollapse: "collapse" }}>
          <thead><tr><th align="left">Banco</th><th align="left">Número</th><th>Moneda</th><th align="left">Cuenta contable</th><th>Estado</th><th>Acciones</th></tr></thead>
          <tbody>
            {items.map(it => (
              <tr key={it.id_cuenta} style={{ borderTop: "1px solid #ddd" }}>
                <td>{it.banco}</td><td>{it.numero}</td><td align="center">{it.moneda}</td>
                <td>{it.cuenta_codigo ? `${it.cuenta_codigo} - ${it.cuenta_nombre}` : it.id_cuenta_contable}</td>
                <td align="center">{it.estado}</td>
                <td align="center">
                  <button onClick={() => editar(it)}>Editar</button>{" "}
                  {it.estado === "Activa" && <button onClick={() => inactivar(it.id_cuenta)}>Inactivar</button>}
                </td>
              </tr>
            ))}
            {!items.length && <tr><td colSpan="6">Sin cuentas bancarias.</td></tr>}
          </tbody>
        </table>
      )}
    </div>
  );
}
