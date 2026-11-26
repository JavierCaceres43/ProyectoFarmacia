# Decisiones de negocio — Farmacia Mamán (cierre oficial)

> **Aprobado por:** `@JavierCaceres43` (Owner del proyecto)
> **Fecha:** 25/11/2026
> **Para:** equipo de desarrollo y agentes OpenCode.
>
> Este documento es la **fuente de verdad** de las decisiones D-01 a D-10.
> Si contradice al código, gana el código (regla 10 de `AGENTS.md`): anótalo en el PR.
>
> Documento hermano: `docs/MEJORAS_FARMACIA_MAMAN.md` (hallazgos y contrato SQL).
> Marco normativo citado por la dueña: Ley 1737 (Medicamento), D.S. 25235,
> AGEMED/SEDES, Ley 843 y facturación SIN, normativa cambiaria BCB.

---

## Resumen ejecutivo

| # | Decisión cerrada | Hallazgos que desbloquea |
|---|---|---|
| D-01 | Fraccionamiento con unidad base, sin media tableta | `TRV-07`, `CAT-01`, `CMP-09`, `VTA-06` |
| D-02 | **Sin campos SIAT, sin integración**; factura externa | `TRV-08`, `VTA-08`, `CON-01`, `CON-14` (parcial) |
| D-03 | 4 niveles de dispensación + registro de receta (Opción A) | `CAT-02`, `PRO-11`, `VTA-06` |
| D-04 | Crédito solo institucional; límite solo Administradora; bloqueo por mora | `PRC-01`, `PRC-03`, `PRC-08`, `PRC-09`, `VTA-07` |
| D-05 | Promociones solo OTC/no medicamentosos; descuentos por parámetro | `PRO-01`…`PRO-11`, `INV-08` |
| D-06 | Autoaprobación solo Administradora hasta Bs 200; permiso `AJUSTES_APROBAR`; sin rol Owner | `INV-01`, `INV-02`, `SEG-05` |
| D-07 | Atributos farmacológicos + solicitudes de compra | `FE-03`, `CAT-02`, `CMP-11` |
| D-08 | Prohibido editar ventas cerradas; devolución/nota de crédito | `VTA-02`, `VTA-03`, `VTA-04`, `CON-01` |
| D-09 | 1 sucursal, 1–2 cajas, USD solo como medio de pago convertido | `CAJ-01`, `CAJ-06`, `TRV-09` |
| D-10 | Venta rápida con CI/NIT; ficha completa para controlados/crédito | `PRC-04`, `PRC-09`, `VTA-02` |

---

## D-01 · Fraccionamiento y stock inicial

- Se vende: **caja cerrada, blíster, tira, frasco o ampolla intacta** (envase primario sellado con lote y vencimiento visibles).
- **No se vende media tableta** ni pastillas sueltas fuera de su blíster/tira (higiene, estabilidad y trazabilidad).
- Precio fraccionado: **sí**, con recargo comercial moderado sobre el prorrateo de la caja (sin agio/especulación).
- Stock inicial y almacenamiento: **unidad mínima vendible intacta**, mostrando en pantalla el equivalente en cajas + unidades.

**Impacto técnico:** `Producto.es_fraccionable`, `Producto.unidad_base`;
`PresentacionProducto` con `factor = 1` para la base y `factor > 1` para caja/blíster,
cada una con `precio_venta` propio; `Lote.cantidad` siempre entero en unidad base;
`DetalleVenta.id_presentacion` y `cantidad_base`. El backend valida que `cantidad` sea entera ≥ 1.

---

## D-02 · Facturación e impuestos

- **Este sistema NO envía nada a SIAT.** No se agrega `cuf`, `cufd`, `estado_sin`,
  `numero_factura` ni ningún campo de facturación electrónica. La factura la emite
  un **sistema externo homologado** y aquí solo se registra la venta.
- Precios al público en **Bs**, **IVA 13 % incluido**.
- Se parametrizan `IVA_PORC = 13`, `IT_PORC = 3`, `IUE_PORC = 25` para cálculo
  contable y reportes, **sin** generar XML/PDF ni estados SIN.
- Si en el futuro se integra SIAT, se hace con una migración nueva (no se reescribe esta).

**Impacto técnico:** solo parámetros fiscales y cuentas contables de impuestos
(IVA débito/crédito fiscal, IT, IT por pagar). Sin columnas nuevas en `Venta`.

> Nota: `CON-01`/`CON-14` (asientos e impuestos) siguen siendo responsabilidad de
> adry-g1; esta decisión solo habilita los parámetros y las cuentas.

---

## D-03 · Recetas y medicamentos controlados

Clasificación obligatoria en `Producto.tipo_dispensacion`:

| Nivel | Valor | Regla |
|---|---|---|
| 1 | `OTC` | Venta libre, sin receta |
| 2 | `RecetaSimple` | Antibióticos y prescripción; **Opción A** aplica |
| 3 | `Psicotropico` | Receta médica **archivada** en farmacia |
| 4 | `Estupefaciente` | Receta valorada oficial SEDES, **vigencia ≤ 5 días** |

**Opción A (confirmada por el owner):** se guarda **bandera + número de receta + médico**,
además de paciente, CI, matrícula y fecha de emisión en `RegistroRecetaControlada`.
`usp_Venta_Confirmar` bloquea niveles 3 y 4 si faltan esos datos o si la receta
valorada supera 5 días. El **libro físico se mantiene en paralelo**.

**Impacto técnico:** columnas farmacológicas en `Producto`; tabla
`RegistroRecetaControlada` vinculada a `Venta`; exclusión de promociones.

---

## D-04 · Ventas a crédito

- **No se fía al público general en mostrador.**
- Sí a empresas con convenio, clínicas/consultorios o clientes aprobados por la Administradora.
- `dias_credito` por cliente (defecto 30), `limite_credito` en Bs.
- Permiso **`CLIENTES_LIMITE_CREDITO` solo para `Administradora`**.
- `BLOQUEAR_CREDITO_POR_MORA = 1`; bloqueo con `UPDLOCK` si hay `CuentaPorCobrar` vencida o excede cupo (`THROW 50004`).

---

## D-05 · Promociones y descuentos

- Solo **OTC**, higiene, dermocosmética y liquidación FEFO. **Prohibido** promocionar
  receta, psicotrópicos y estupefacientes (Ley 1737).
- Tipos: porcentaje, monto fijo, combos/2x1 (solo OTC) y descuento por vencimiento.
- Los porcentajes **5 % / 15 % son ejemplos, no fijos**: `DESCUENTO_MANUAL_MAX_PORC`
  es configurable. La regla dura es **`PROMO_PERMITE_BAJO_COSTO = 0`**:
  **solo la Administradora** puede autorizar excepciones por debajo del costo,
  siempre con motivo en historial (respaldo ante el SIN).

---

## D-06 · Ajustes de inventario (Opción A, confirmada)

- `Personal de atención` **nunca** autoaprueba: siempre aprueba la Administradora.
- `Administradora` **sí puede** ejecutar y aprobar hasta **Bs 200**, si el producto
  **no es controlado**, quedando marcado **«Autoaprobado»** en historial.
- **Arriba de Bs 200 o controlado: NO se puede hacer el ajuste en el sistema.**
  Se revisa fuera del sistema con el contador (no se finge una aprobación).
- Permiso nuevo **`AJUSTES_APROBAR`** asignado solo a `Administradora`.
- **No se crea rol `Owner`**. Parámetros:
  `INVENTARIO_PERMITE_AUTOAPROBACION = 1`, `MONTO_MAX_AUTOAPROBACION_INV = 200`.
- Flujo: `BORRADOR → PENDIENTE_APROBACION → APROBADO / RECHAZADO`, con bitácora
  inmutable de `usuario_solicita`, `usuario_aprueba`, `motivo`, `timestamp`.

---

## D-07 · Atributos y solicitudes de compra

- «Gestión atributo» = maestro de **atributos farmacológicos** (principio activo/DCI,
  concentración, forma farmacéutica, laboratorio, condición de almacenamiento),
  evitando texto libre duplicado.
- «Solicitud de compra» **sí se necesita**: sugerencia desde `stock_minimo`, la aprueba
  la Administradora y la convierte en compra.
- También se venden **productos no medicamentosos** (papel higiénico, pañales, bebidas),
  por eso existe `Producto.es_medicamento`.

---

## D-08 · Errores después de cerrar caja

- **Prohibido editar o borrar** ventas confirmadas ni sesiones cerradas.
- Flujo: anulación en línea con devolución (dentro del plazo SIN) o nota de
  crédito / saldo a favor, siempre en la **caja abierta actual**, nunca en la cerrada.
- Verificar integridad física y cadena de frío antes de reingresar stock.

---

## D-09 · Cajas, sucursales y moneda

- **1 sola sucursal**, con **1 o 2 cajas** (`Caja` + `id_caja` en sesiones).
- Contabilidad, precios, facturación e impuestos **100 % Bs**.
- Si pagan en **USD**: medio de pago convertido al tipo de cambio del día,
  vuelto en Bs y **arqueo separado por moneda** al cierre.
- `Cobro.monto_usd`, `Cobro.tipo_cambio`, `Cobro.monto_bob` y
  `SesionCaja.saldo_*_usd` / `diferencia_usd`.

---

## D-10 · Datos de clientes

- **Venta rápida al contado (OTC):** solo CI/NIT + Nombre/Razón Social (o código
  innominado del SIN para montos menores). `documento` permite `NULL`.
- **Ficha completa obligatoria** para controlados, crédito, saldo a favor y
  pacientes crónicos con historial.
- Contacto: `telefono`, `direccion`, `correo`, `razon_social`, `dias_credito`.

---

## Aclaraciones que cerraron el diseño

1. **D-02:** sin campos SIAT y sin integración (decisión final del owner).
2. **D-01:** precio fraccionado con recargo moderado; prohibida media tableta; stock en unidades.
3. **D-03:** Opción A (se guarda receta), libro físico en paralelo.
4. **D-05:** porcentajes configurables; bajo costo solo Administradora con motivo.
5. **D-06:** permiso nuevo `AJUSTES_APROBAR`, sin rol Owner; Opción A de tope duro Bs 200.
6. **D-09:** 1 sucursal, USD como medio de pago, contabilidad en Bs.

---

## Regla para OpenCode

Ante cualquier duda de negocio, **lee este documento antes de proponer código**.
No reabras decisiones cerradas: si el código contradice una decisión, anótalo en el PR
para corregir el documento (regla 10 de `AGENTS.md`).
