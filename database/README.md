# Base de datos — Farmacia Mamán

SQL Server 2019 o superior. Base: `FarmaciaMaman` (collation `Modern_Spanish_CI_AS`).

## Carpetas
- `install/` — instalación desde cero. Se ejecuta en orden: 01, 02, 03, 04, 05, 06 y, al final, 08.
- `tests/` — pruebas. `07_prueba_flujo_completo.sql` exige una base recién creada y deja datos de prueba.
- `migrations/` — cambios nuevos, numerados (`NNN_modulo_descripcion.sql`) e idempotentes. Se aplican después de install/.
- `demo/` — `datos_demo.sql`: datos de ejemplo opcionales para que ningún módulo aparezca vacío (ver abajo).
- `legacy/` — scripts 09 y 10: solo para bases creadas con versiones antiguas. NUNCA en una instalación nueva.

## Orden de una instalación nueva
1. `install/01_tablas.sql` (crea la base si no existe)
2. `install/02_datos_iniciales.sql`
3. `install/03` a `install/06`
4. `migrations/*.sql` en orden alfabético
5. `install/08_seguridad_roles_sql.sql` (solo en el entorno que corresponda)

## Datos de demostración (opcional)
`demo/datos_demo.sql` carga, sobre una base recién instalada, datos de ejemplo coherentes en los 11 módulos
(al menos 5 registros en cada uno). Todo lo registra la persona demo «Leandro Demo» (usuario `demo`,
Administradora) con los procedimientos reales, así que todo cuadra entre módulos:

| Módulo | Qué queda cargado |
|---|---|
| Seguridad | 5 usuarios demo: `demo`, `demo.cajera`, `demo.cajero`, `demo.contadora`, `demo.farmaceutico` |
| Catálogo | 6 categorías, 9 productos (5 medicamentos con lote), códigos de barras y un QR interno |
| Proveedores y clientes | 5 proveedores con precios de referencia, 5 clientes (CI y NIT) con límite de crédito |
| Compras | 5 compras (contado y crédito), costos adicionales, pagos parciales y una devolución al proveedor |
| Inventario | 9 lotes creados por las recepciones, 3 ajustes aprobados, un lote bloqueado y 2 lotes por vencer (alertas) |
| Ventas y crédito | 11 ventas: contado, QR, pago mixto, crédito, una anulada y una devolución; cuentas por cobrar pendientes y pagadas |
| Promociones | 5 campañas: 2 vigentes, 1 pendiente, 1 finalizada y 1 desactivada |
| Caja y tesorería | 2 cajas, 5 sesiones (4 cerradas, una con faltante explicado, 1 abierta), cuenta bancaria, depósito desde caja |
| Contabilidad | aporte de capital, asientos automáticos de todo lo anterior, activo fijo y su depreciación del mes |
| Reportes | ventas, compras, inventario, balance y descuentos con datos para consultar |
| Administración | historial de actividad de cada operación y parámetros revisados |

- Es todo o nada: si un paso falla, no se guarda nada. Si ya se cargó (existe el usuario `demo`), no hace nada.
- No se combina con la prueba 07: ambos esperan una base recién creada.
- Las fechas son relativas al día en que se ejecuta (compras de las últimas 4 semanas, ventas de hoy).
- Los usuarios demo quedan sin contraseña. Para asignarles una (nunca se guarda en el repositorio), en `backend/`:
  `$env:DEMO_PASSWORD = '<clave>'; npm run demo:claves`

Cargarla: `database\scripts\rebuild.ps1 -Force -ConDemo`, o a mano después de install y migraciones:
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i database\demo\datos_demo.sql -o "$env:TEMP\datos_demo.log"

## Cómo ejecutar un script (Windows)
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i <archivo.sql> -o "$env:TEMP\<nombre>.log"
Usar siempre `sqlcmd.exe` con extensión.

## Reglas
- No se editan los scripts de install/. Los cambios van en migrations/.
- Cada migración lleva su prueba en tests/.
- Nunca guardar contraseñas en archivos del repositorio.
