# Módulo Contabilidad — estado de entrega (CONT-01)

## Alcance

Backend, frontend, migraciones, pruebas SQL y documentación del módulo de Contabilidad.
Rama de trabajo: `feature/contabilidad-CONT-01`. No se ejecutaron `git add`, `commit` ni `push`.

## Arquitectura

- `backend/src/modules/contabilidad/`: `routes.js`, `controller.js`, `service.js`.
  El service solo envuelve procedures; la lógica contable vive en SQL Server.
- `frontend/src/modules/contabilidad/`: 10 páginas, servicios API, menú, rutas,
  componentes reutilizables (`TablaDatos`, `RequirePermisoAny`) y configuración local.
- `database/install/06_procedimientos_caja_contabilidad_reportes.sql`: contrato base.
  **No se editó.**
- `database/migrations/032_contabilidad_CONT-01.sql`: redefiniciones con `CREATE OR ALTER`.

La identidad del usuario nunca viene del navegador: `callProc(..., { user })`
sobrescribe `id_usuario`, `id_usuario_actor`, `id_usuario_admin` e
`id_usuario_consulta` desde `req.user` (sesión JWT).

## Configuración por farmacia

`ConfigContabilidadContext.jsx` guarda la configuración en
`localStorage['farmacia_maman_contabilidad_config_v1']` y la valida con
`sanitizarConfig()`: nombre (1–60), moneda (BOB/USD/EUR), año fiscal (2000–2100),
mes de inicio (1–12), rango de reportes, filas por página (10/25/50/100),
mostrar códigos y modo compacto. No modifica la base de datos.

## Endpoints

Todos bajo `/api`, con sesión JWT obligatoria.

| Método y ruta | Permiso |
|---|---|
| `GET /contabilidad/cuentas-contables` | `CONTABILIDAD_CONSULTAR` o `MEDIOS_PAGO_GESTIONAR` |
| `POST /contabilidad/cuentas-contables` | `CONTABILIDAD_GESTIONAR` |
| `POST /contabilidad/cuentas-contables/:id/bloquear` | `CONTABILIDAD_GESTIONAR` |
| `GET /contabilidad/modelos` | `CONTABILIDAD_CONSULTAR` |
| `POST /contabilidad/modelos` | `CONTABILIDAD_GESTIONAR` |
| `POST /contabilidad/modelos/:id/activar` | `CONTABILIDAD_GESTIONAR` |
| `GET /contabilidad/periodos` | `CONTABILIDAD_CONSULTAR` |
| `POST /contabilidad/periodos/:anio/:mes/cerrar` | `PERIODOS_GESTIONAR` |
| `POST /contabilidad/periodos/:anio/:mes/reabrir` | `PERIODOS_GESTIONAR` |
| `GET /contabilidad/asientos` | `CONTABILIDAD_CONSULTAR` |
| `POST /contabilidad/asientos/generar` | `CONTABILIDAD_GESTIONAR` |
| `POST /contabilidad/asientos/generar-pendientes` | `CONTABILIDAD_GESTIONAR` |
| `POST /contabilidad/asientos/ajuste` | `CONTABILIDAD_GESTIONAR` |
| `POST /contabilidad/asientos/:id/revertir` | `CONTABILIDAD_GESTIONAR` o `VENTAS_ANULAR` |
| `GET /contabilidad/activos` | `ACTIVOS_GESTIONAR` o `CONTABILIDAD_CONSULTAR` |
| `POST /contabilidad/activos` | `ACTIVOS_GESTIONAR` |
| `POST /contabilidad/activos/depreciacion` | `ACTIVOS_GESTIONAR` |
| `POST /contabilidad/activos/:id/baja` | `ACTIVOS_GESTIONAR` |
| `GET /contabilidad/reportes/libro-diario` | `CONTABILIDAD_CONSULTAR` |
| `GET /contabilidad/reportes/mayor` | `CONTABILIDAD_CONSULTAR` |
| `GET /contabilidad/reportes/balance` | `CONTABILIDAD_CONSULTAR` |

Los reportes validan `desde <= hasta` en backend (422 `VALIDATION_ERROR`).
Los conflictos de unicidad (`2627`/`2601`) se traducen a 409 `CONFLICTO_DUPLICADO`.

## Procedimientos modificados por la migración 030

Firma intacta en todos los casos:

- `usp_CuentaContable_Bloquear`: transacción, `UPDLOCK,HOLDLOCK`, historial dentro
  de la transacción, mensaje `La cuenta ya está bloqueada.`
- `usp_ModeloContable_Configurar`: `COLLATE DATABASE_DEFAULT` en `#l`, bloqueo en
  `MAX(version)` y en el modelo activo, idempotencia por líneas exactas.
- `usp_PeriodoContable_Cerrar` y `usp_PeriodoContable_Reabrir`: transacción que
  cubre validación, actualización e historial; referencia del historial =
  `id_periodo` (no el motivo).
- `usp_Asiento_Revertir`: el `SELECT ... WITH (UPDLOCK)` se movió dentro de la
  transacción.
- `usp_Asiento_GenerarInterno`, `usp_Asiento_GenerarPendientes`:
  `COLLATE DATABASE_DEFAULT` en columnas de texto de tablas temporales.
- `usp_Asiento_RegistrarAjuste`: definición completa conservada; `#l` solo tiene
  columnas numéricas, por eso no lleva `COLLATE`.

## Pruebas ejecutadas (evidencia real)

Comando base:

```powershell
sqlcmd.exe -S localhost -E -C -f 65001 -b -d FarmaciaMaman -i <archivo.sql> -o <log>
```

- Migración `032`: `EXIT=0`. La primera ejecución detectó 3 errores de sintaxis
  (`EXEC` con `CAST(...)` posicional); se corrigió con variables `@ref` y se
  reaplicó con `EXIT=0`.
- `database/tests/032_contabilidad_CONT-01_test.sql`: `EXIT=0`,
  `PRUEBAS COMPLETADAS CONT-01` (4 casos: doble cierre, doble bloqueo, modelo
  idéntico, doble reversión; mensajes verificados con `CHARINDEX`).
- Concurrencia controlada sobre `usp_PeriodoContable_Cerrar`: dos sesiones SQL
  reales; sesión A mantuvo el bloqueo 6 s; sesión B esperó 4474 ms y terminó con
  `50001` y mensaje esperado, sin deadlock. Datos temporales eliminados
  (verificado: 0 periodos 2098, 0 filas de historial de prueba).
- API en servidor temporal `:3002` con JWT de sesión local: 8 GET en `200`
  (cuentas, modelos, periodos, asientos, activos y 3 reportes); sin cookie `401
  SESSION_REQUIRED`; rango invertido `422 VALIDATION_ERROR`.
- `npm run build`: correcto (134 módulos en la ejecución final, tras integrar
  Caja). `npm run lint`: sin errores, solo advertencias no bloqueantes.

## Límites no verificados

- No se ejecutó `database/scripts/rebuild.ps1` ni `-ConPrueba` (sin autorización).
  Por eso no se pudo demostrar la prueba "falla sin la migración" con el flujo
  completo de reconstrucción.
- No se probó un usuario con permisos parciales (por ejemplo, solo
  `CONTABILIDAD_GESTIONAR` sin `CONTABILIDAD_CONSULTAR`); el alineamiento de
  permisos entre UI/API/SP está corregido en código pero no verificado con ese
  perfil.
- `LibroMayor` y `Balance` conservan las brechas funcionales documentadas en el
  inventario (saldo inicial y cuadre) fuera del alcance de CONT-01.
- No se hicieron commits; `origin/main` está divergente y hay cambios de
  Inventario sin commitear que no se tocaron.

## Funciones añadidas para una farmacia grande (sin recargar la UI)

Todas quedan en el proyecto original y usan importes en **bolivianos (Bs.)**.
La moneda de trabajo quedó fijada en `BOB` porque los importes de la base están
expresados en bolivianos. La configuración sigue siendo local al navegador
(`farmacia_maman_contabilidad_config_v1`), sin cambios en la base de datos.

| Función | Dónde | Quién la edita |
|---|---|---|
| Prefijo de comprobante, pie de página y días de gracia | `pages/Configuracion.jsx` | `CONTABILIDAD_GESTIONAR` |
| Bitácora local con usuario y fecha de cada cambio | `pages/Configuracion.jsx` | Solo lectura para otros perfiles |
| Plantillas de asientos de ajuste (Gasto, Depreciación, Diferencia de caja) | `pages/Asientos.jsx` (botones + panel plegable) | `CONTABILIDAD_GESTIONAR` |
| Panel «Pendientes del cierre»: asientos pendientes, periodos abiertos y modelos sin versión activa | `pages/Resumen.jsx` | Solo lectura |

Los perfiles con solo `CONTABILIDAD_CONSULTAR` pueden entrar a Configuración y
ver el formulario, pero no pueden guardarlo: los campos quedan deshabilitados y
los botones de guardar/restablecer se ocultan. En Asientos, esos perfiles ven
el libro y el detalle, pero no los ajustes rápidos.

Los valores de ejemplo cargados en la base con prefijo `DEMO-` siguen sirviendo
para comprobar estas pantallas; ninguno de los cambios nuevos modifica filas de
la base de datos.
