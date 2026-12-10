# Módulo Caja/Tesorería — estado de entrega (CAJ-07)

## Alcance

Backend, frontend, migraciones, pruebas SQL y documentación de Caja y Tesorería.
Rama de trabajo: `feature/contabilidad-CONT-01` (creada desde la rama de caja
`feature/caja-TES-01-medios-cuentas`). No se ejecutaron `git add`, `commit`
ni `push`.

## Arquitectura

- `backend/src/modules/caja/`: 43 endpoints; validaciones de formato en el
  controller, lógica en procedures, traducción de errores SQL en
  `shared/sqlErrors.js` (`50003`→403, `50001`→422, `50002/50004/50005`→409).
- `frontend/src/modules/caja/`: 8 rutas, 8 páginas, servicios API, menú,
  `utils/exportar.js`, `components/TablaDatos.jsx` y componentes de confirmación.
- Contrato efectivo: migraciones `013`, `019`–`023` y la nueva `031`.
  `database/install/` **no se editó**.

El `id_usuario` se inyecta siempre desde `req.user` (sesión JWT). Ningún
endpoint toma la identidad del navegador.

## Grupos de endpoints

Todos bajo `/api` con sesión JWT:

- **Cajas y sesiones** (`CAJA_GESTIONAR`, `CAJA_OPERAR`, `CAJA_CONSULTAR`):
  `/cajas`, `/caja/sesion-actual`, `/caja/sesiones/abrir`, `:id/cerrar`,
  `:id/cerrar-forzado`, `saldo-sugerido`, `alertas-abiertas`, `cerradas`,
  `:id/resumen-medios`, `:id/comprobante`.
- **Movimientos de caja** (`CAJA_OPERAR`/`CAJA_GESTIONAR`/`CAJA_CONSULTAR`):
  `POST /caja/movimientos`, `GET /caja/sesiones/:idSesion/movimientos`,
  `PUT /caja/movimientos/:id`, `POST /caja/movimientos/:id/anular`.
- **Medios de pago y cuentas bancarias** (`MEDIOS_PAGO_GESTIONAR`; lectura
  compartida con `CONTABILIDAD_CONSULTAR`/`CAJA_OPERAR`):
  `/caja/medios-pago`, `/caja/cuentas-bancarias`, `/caja/cuentas-contables`.
- **Reportes** (`CAJA_CONSULTAR`):
  `/caja/reportes/diario`, `/diferencias`, `/resumen-medios`.
- **Tesorería** (`MEDIOS_PAGO_GESTIONAR`, con lectura para `CAJA_CONSULTAR`):
  `/caja/movimientos-bancarios`, `/deposito-desde-caja`, `/transferencia`,
  `:id/anular`, `:id/conciliar`, `/saldo/:idCuenta`, `/resumen-financiero`.

## Idempotencia (CAJ-07)

`database/migrations/033_caja_idempotencia_CAJ-07.sql` crea
`dbo.MovimientoBancarioIdempotencia` (clave primaria por clave de idempotencia)
y agrega el parámetro opcional `@clave_idempotencia` al final de:

- `usp_MovimientoBancario_Transferencia`
- `usp_MovimientoBancario_DepositoDesdeCaja`

Comportamiento:

- Con clave nueva: se registra la operación y se guarda el resultado.
- Con clave repetida: se devuelven los mismos identificadores y
  `reutilizado = 1`; no se insertan piernas, egresos ni movimientos.
- Con la misma clave usada por otra operación: `50001` con mensaje de negocio.
- Sin clave: se conserva el resultset histórico de 3/2 columnas, para no romper
  los `INSERT ... EXEC` de las pruebas `023`.

El frontend envía la clave en el header `Idempotency-Key`; el backend la valida
(1–100 caracteres, `[A-Za-z0-9._:-]`) y responde `200` en reenvíos.

## Mejoras de frontend

- Tabla reutilizable con búsqueda, orden, paginación local, columnas ocultas,
  estado de carga, estado vacío y exportación CSV/Excel (HTML `.xls`)/PDF
  (impresión desde iframe) sin dependencias nuevas.
- Confirmaciones modales para acciones destructivas y operaciones bancarias.
- Permisos de menú/rutas alineados con la API y los procedures.

## Pruebas ejecutadas (evidencia real)

```powershell
sqlcmd.exe -S localhost -E -C -f 65001 -b -d FarmaciaMaman -i <archivo.sql> -o <log>
```

Se aplicaron, en orden y con `EXIT=0`, las migraciones que faltaban en la base
local: `019`, `020`, `021`, `022`, `023`; después `030` y `031`.

| Prueba | Resultado |
|---|---|
| `019_caja_caj01_test.sql` | `EXIT=0`, `PRUEBAS COMPLETADAS CAJ-01` |
| `020_caja_caj02_test.sql` | `EXIT=0`, `PRUEBAS COMPLETADAS CAJ-02` |
| `021_caja_tes01_test.sql` | `EXIT=0`, `PRUEBAS COMPLETADAS TES-01` |
| `022_caja_tes02_reportes_bancos_test.sql` | `EXIT=0`, `022_TES02_OK` |
| `023_caja_tesoreria_financiero_test.sql` | `EXIT=0`, `023_FINANCIERO_OK` (tras corregir el resultset sin clave) |
| `033_caja_idempotencia_CAJ-07_test.sql` | `EXIT=0`, `PRUEBAS COMPLETADAS CAJ-07` |

La prueba `033` cubre: reenvío de transferencia, reenvío de depósito, reuso de
clave para otra operación y verificación de mensaje con `CHARINDEX`. Todo dentro
de `BEGIN TRAN ... ROLLBACK`. La prueba crea su propio usuario, caja, cuentas y
claves con sufijo único, así que no depende de sesiones abiertas ni de datos
previos de la base.

Además se verificó el flujo HTTP completo en `:3002` con dos pares de llamadas
reales usando la misma `Idempotency-Key`: transferencia `201` → `200` y depósito
`201` → `200`, con los mismos ids y `reutilizado` cambiando de `false` a `true`.
Los datos temporales HTTP se eliminaron y se verificó que no quedan filas.

## Límites no verificados

- **D-09 (USD) sigue sin implementarse de extremo a extremo.** Las columnas
  `Cobro.monto_usd`, `SesionCaja.saldo_*_usd` y `dbo.TipoCambio` existen desde
  `013`, pero ningún procedure de cobro/arqueo las usa. Implementarlo exige
  tocar el módulo de Ventas (regla 5 de `AGENTS.md`); no se hizo.
- No se ejecutó `rebuild.ps1` ni `-ConPrueba` (sin autorización), así que no se
  demostró con ese mecanismo que las pruebas fallan sin la migración.
- La concurrencia se demostró solo para `usp_PeriodoContable_Cerrar`
  (módulo Contabilidad). La idempotencia de Caja se probó de forma secuencial;
  no se ejecutó una carrera de dos sesiones con la misma clave.
- El frontend genera una clave nueva por invocación del servicio; un reenvío
  manual desde la página genera otra clave. La clave se reutiliza solo si
  `apiFetch` reintenta la misma llamada. No se instrumentó el navegador para
  verificar reintentos de red reales.
- No se probaron timeouts de `sp_getapplock` ni todos los perfiles de permisos.
- No se hicieron commits; hay cambios de Inventario sin commitear que no se
  tocaron.

## Funciones añadidas para una farmacia grande (sin recargar la UI)

Todas viven en el proyecto original, usan importes en **bolivianos (Bs.)** y se
guardan en `localStorage` (`farmacia_maman_caja_config_v1`). No requieren
migración de base de datos ni tocan `database/install/`.

| Función | Dónde | Quién la edita |
|---|---|---|
| Conceptos rápidos personalizables | `pages/MovimientosCaja.jsx` (panel plegable) | `CAJA_GESTIONAR` |
| Denominaciones activas, tolerancia de arqueo y prefijo de comprobante | `pages/SesionCaja.jsx` (panel plegable) | `CAJA_GESTIONAR` |
| Totales conciliado/pendiente en Bs. y atajo «Solo pendientes» | `pages/MovimientosBancarios.jsx` | Conciliación: `MEDIOS_PAGO_GESTIONAR`; otros perfiles solo leen |

La conciliación fila por fila ya existía y usa el procedimiento
`usp_MovimientoBancario_Conciliar` con auditoría; no se duplicó. Los botones de
conciliar/anular se ocultan ahora si el perfil no tiene `MEDIOS_PAGO_GESTIONAR`,
aunque la ruta ya lo exigía.

El comprobante de cierre toma el nombre de la farmacia y el prefijo configurados
(`CAJA-` por defecto). La tolerancia por defecto es `0.00` Bs.; el arqueo muestra
«Dentro de la tolerancia de Bs. X» cuando la diferencia no la supera.
