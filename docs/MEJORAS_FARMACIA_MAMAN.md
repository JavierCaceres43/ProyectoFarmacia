# Farmacia Mamán — Análisis del sistema y plan de mejoras

> **Para quién es este documento:** para **OpenCode** (agente de programación) y para el equipo de 5 personas. Describe, módulo por módulo, **dónde** está cada problema (archivo, procedimiento, línea), **cuál es la situación actual**, **por qué es un problema** y **qué solución aplicar**, con criterios de aceptación.
>
> **Documento hermano:** `docs/ANEXO_PROCEDIMIENTOS.md` — contrato completo (generado del SQL) de los 128 procedimientos, tablas, parámetros, permisos y códigos de error. Cuando este documento dice «ver anexo», se refiere a ese archivo.
>
> **Fuente de verdad del código:** los scripts reales `01_tablas.sql` a `08_seguridad_roles_sql.sql` (más `09` y `10`, que son migraciones solo para bases antiguas). El archivo `FarmaciaMaman_instalacion_completa.sql` es la unión exacta de los scripts 01 a 06 (verificado: solo difiere en líneas en blanco). **Los números de línea citados en este documento son de ese archivo combinado**; la tabla de la sección 1.4 indica qué rango corresponde a cada script. Si el SQL cambia, las líneas se mueven: buscar por **nombre de procedimiento**, no por línea.

---

## 0. Reglas para OpenCode (leer primero)

1. **Lee antes de escribir.** Antes de modificar un procedimiento, ábrelo en el SQL, lee su firma completa y busca quién lo llama (`grep -n "usp_NombreProcedimiento"`). Nunca inventes columnas, tablas ni parámetros: el contrato está en el anexo.
2. **No cambies la firma de un procedimiento existente** (nombre, orden o tipo de parámetros). Para añadir datos, agrega parámetros **opcionales al final** con valor por defecto (`@x INT = NULL`). Así no se rompe a quien ya lo llama.
3. **Cada cambio de base de datos es una migración numerada** en `database/migrations/NNN_modulo_descripcion.sql`, idempotente (`CREATE OR ALTER`, `IF NOT EXISTS`, `IF COL_LENGTH(...) IS NULL`). **No edites el script de instalación original** salvo para regenerarlo desde las migraciones. Ver sección 4.
4. **Respeta las convenciones del SQL** (sección 4.2): `THROW` con los códigos 50001–50005, permisos con `fn_TienePermiso`, historial con `usp_Historial_Registrar`, detalles por JSON con `OPENJSON`, transacciones con `SET XACT_ABORT ON`.
5. **Trabaja solo en la carpeta del módulo asignado** (frontend y backend). Lo que afecta a otro módulo se escribe en la sección «Coordinación» del hallazgo y se avisa al responsable antes de tocarlo. Ver sección 1.3.
6. **El backend nunca contiene lógica de negocio.** La lógica vive en los procedimientos almacenados. El backend autentica, valida formato, llama al procedimiento con los parámetros correctos y traduce errores. Ver sección 2.
7. **El `id_usuario` jamás viene del navegador.** El backend lo toma de la sesión autenticada y lo inyecta en todos los parámetros `@id_usuario`, `@id_usuario_admin`, `@id_usuario_actor`, `@id_usuario_consulta`.
8. **Un hallazgo = una rama = un PR** (`feature/<modulo>-<id-hallazgo>`, p. ej. `feature/inventario-inv-03`). Commits: `fix(inventario): INV-03 disponible solo en lotes vendibles`.
9. **Cada hallazgo trae «Aceptación».** No lo des por terminado hasta que esas pruebas pasen contra un SQL Server real.
10. **Si algo de este documento contradice el código, gana el código.** Anótalo en el PR para corregir el documento.

### Cómo está escrito cada hallazgo

| Campo | Significado |
|---|---|
| **ID** | `SEG-01`, `CAT-03`… prefijo del módulo + número. Se usa en ramas y commits. |
| **Prioridad** | **P1** integridad, seguridad o dinero (hacer primero) · **P2** mejora importante · **P3** deseable. |
| **Dónde** | Procedimiento / tabla / archivo y línea. |
| **Actual** | Qué hace hoy (verificado en el código). |
| **Problema** | Por qué está mal o qué falta. |
| **Solución** | Qué cambiar, concretamente. |
| **Aceptación** | Cómo comprobar que quedó bien. |
| **Coordinación** | Otros módulos o personas afectadas. |

---

## 1. Panorama del proyecto

### 1.1 Qué es

Aplicación web para una farmacia (una sola sucursal, moneda boliviana). Cubre seguridad, catálogo, proveedores y clientes, compras y gastos, inventario por lotes con vencimientos, ventas y crédito, promociones, caja y tesorería, contabilidad, reportes y administración.

### 1.2 Stack y estado real

| Capa | Tecnología | Estado actual |
|---|---|---|
| Base de datos | SQL Server 2019+ | **Completa en diseño** (44 tablas, 128 procedimientos, 5 funciones, 1 vista). La carpeta `database/` del repositorio está **vacía** (solo `.gitkeep`): hay que subir el SQL. |
| Backend | Node.js + Express (por definir) | **No existe.** Solo carpetas con `.gitkeep`. No hay `package.json` ni `app.js`. |
| Frontend | React 19 + Vite (JavaScript, CSS puro), `react-router-dom` 7 | **Esqueleto funcional**: Home, Login (ficticio), Dashboard con menú lateral, rutas por módulo vacías, pantalla «Módulo en construcción». |
| Control de versiones | Git + GitHub | Configurado: rama `main` protegida, `CODEOWNERS`, plantilla de PR, `CONTRIBUTING.md`. |

### 1.3 Módulos, carpetas y responsables

| Módulo | Carpeta (front y back) | Responsable (GitHub) |
|---|---|---|
| Catálogo de productos | `catalogo` | JavierCaceres43 |
| Proveedores y clientes | `proveedores-clientes` | JavierCaceres43 |
| Promociones y descuentos | `promociones` | JavierCaceres43 |
| Reportes operativos | `reportes` | JavierCaceres43 |
| Caja y tesorería | `caja` | adry-g1 |
| Contabilidad | `contabilidad` | adry-g1 |
| Ventas y crédito | `ventas` | Jhonkendal |
| Compras y gastos | `compras` | JustaRivera |
| Inventario / lotes / vencimientos | `inventario` | JustaRivera |
| Administración | `administracion` | tatuse |
| Seguridad y acceso | `seguridad` | tatuse |

**Reglas de Git (resumen de `CONTRIBUTING.md`):** nada de push directo a `main`; ramas `feature/<modulo>-<tema>`; commits `tipo(modulo): descripción`; el owner (JavierCaceres43) revisa y aprueba todo; **solo el owner tiene acceso a SQL Server y aplica los scripts de base de datos**.

**Archivos compartidos** (solo el owner los toca; el resto avisa primero): `frontend/src/App.jsx`, `index.css`, `main.jsx`, `components/Sidebar.jsx`, `frontend/package.json`, `backend/src/app.js`, `backend/package.json`, `database/`, `README.md`, `CONTRIBUTING.md`.

### 1.4 Dónde está cada módulo en la base de datos

Los procedimientos están agrupados por script. Tablas en script 01, datos iniciales en script 02.

| Script | Contenido | Líneas aprox. |
|---|---|---|
| 01 | Esquema: 44 tablas | 1–611 |
| 02 | Datos iniciales: permisos, 3 roles, usuario `admin`, 9 parámetros, 13 cuentas contables, modelos contables, periodos 2026 | 612–734 |
| 03 | Funciones auxiliares + Seguridad, Administración, Catálogo, Proveedores y clientes | 735–1229 |
| 04 | Compras y gastos, Inventario | 1230–1834 |
| 05 | Ventas y Promociones | 1835–2390 |
| 06 | Caja y tesorería, Contabilidad, Reportes | 2391–3025 |
| 07 | Prueba de punta a punta en 13 bloques (seguridad, catálogo, compras, FEFO, promociones, ventas, caja, inventario, asientos, periodos, depreciación, reportes). Cada verificación falla con `THROW 51000` indicando el paso. **Exige una base recién creada y deja datos de prueba.** | Archivo propio (513 líneas). **Nunca se ejecutó en un SQL Server real.** |
| 08 | Roles de SQL Server `rol_farmacia_app` y `rol_farmacia_procesos`: niega a la aplicación leer o escribir tablas y ejecutar los procedimientos internos, programados y el respaldo | Archivo propio (49 líneas). **No se ha ejecutado**; el propio script lo advierte. |
| 09 y 10 | Migraciones **solo para bases creadas con versiones antiguas** (reserva de stock; costos adicionales según quién cobra) | Archivos propios. **No ejecutar en una instalación nueva**: el script 01 ya trae esos cambios. |

**Roles de negocio sembrados (script 02):** `Administradora` (todos los permisos), `Personal de atención` (vender, cobrar, devolver, ajustar inventario, recepcionar, gastos, caja, crédito, gestionar clientes) y `Responsable contable` (contabilidad, periodos, activos, medios de pago, reportes y consultas).

---

## 2. Arquitectura objetivo y contrato backend ↔ base de datos

```
Navegador (React)  ──HTTP/JSON──▶  API Express (Node)  ──mssql──▶  SQL Server
   pantallas                    auth + validación de formato        procedimientos almacenados
   sin lógica de negocio        + traducción de errores             (TODA la lógica de negocio)
```

### 2.1 Reglas del backend

1. **Una llamada HTTP = una llamada a un procedimiento** (salvo el flujo de venta, ver 2.4). Nada de `SELECT`/`INSERT` directos a tablas desde Node.
2. **Conexión:** paquete `mssql`, un pool único en `backend/src/config/db.js`, leyendo `backend/.env` (ya existe `.env.example` con `DB_SERVER`, `DB_PORT`, `DB_NAME=FarmaciaMaman`, `DB_USER`, `DB_PASSWORD`). **No usar `sa` en producción:** el script 08 crea el rol `rol_farmacia_app` y trae, comentado, el ejemplo para crear el acceso de la aplicación (`CREATE LOGIN farmacia_app …; CREATE USER …; ALTER ROLE rol_farmacia_app ADD MEMBER farmacia_app`). La aplicación debe conectarse **solo** con esa cuenta, porque `usp_Usuario_ObtenerCredencial` devuelve el hash de la contraseña.
3. **Helper común** `backend/src/shared/callProc.js` (a crear por el owner): recibe nombre del procedimiento y objeto de parámetros, declara tipos con `sql.Int`, `sql.NVarChar`, `sql.Decimal`, `sql.Date`, y devuelve **todos los recordsets** (`result.recordsets`), no solo el primero.
4. **Usuario de la sesión:** un middleware de autenticación pone `req.user = { id_usuario, rol, permisos[] }`. El helper inyecta `req.user.id_usuario` en los parámetros que se llamen `id_usuario`, `id_usuario_admin`, `id_usuario_actor`, `id_usuario_consulta` o `id_usuario_*`. Se **ignora** cualquier valor enviado por el cliente para esos campos.
5. **Detalles como JSON:** los procedimientos que reciben líneas (`@detalle`, `@productos`, `@lineas`) esperan una cadena JSON. El backend la arma con `JSON.stringify([...])` y nombres de campo exactos (ejemplos en los comentarios del SQL, p. ej. compra: `[{"id_producto":1,"cantidad":10,"costo_unitario":5.50,"destino":"Mercaderia"}]`).
6. **Varios resultados:** algunos procedimientos devuelven más de un `SELECT` (reportes: ventas 3, compras 2, inventario 2; comprobante de venta 3: cabecera, líneas, cobros). El backend debe devolverlos por separado y con nombre.
7. **Validación de entrada en el borde:** tipos, longitudes y obligatorios antes de llamar al procedimiento. La regla de negocio **no** se duplica en Node.

### 2.2 Traducción de errores

Los procedimientos usan `THROW` con estos códigos (`error.number` en `mssql`; el mensaje ya está en español y listo para mostrar):

| Código SQL | Significado | HTTP sugerido |
|---|---|---|
| 50001 | Regla de negocio no cumplida (dato inválido, duplicado, no existe) | 422 |
| 50002 | Estado de lote o reservas no permiten la operación | 409 |
| 50003 | Sin permiso | 403 |
| 50004 | La venta supera el límite de crédito | 409 |
| 50005 | Periodo contable cerrado | 409 |
| Otro (errores de SQL Server, p. ej. llave foránea) | Fallo inesperado | 500, registrar el detalle y mostrar mensaje genérico |

Respuesta de error de la API: `{ "error": { "codigo": 50001, "mensaje": "…" } }`.

### 2.3 Autenticación y sesión (no existe todavía)

La base **no maneja sesiones ni contraseñas en claro**. Flujo correcto:

1. `POST /api/auth/login` recibe usuario y contraseña.
2. Backend ejecuta `usp_Usuario_ObtenerCredencial @usuario` → devuelve `id_usuario`, `contrasena_cifrada`, `estado`, `debe_cambiar_clave`, `id_rol`, `rol`, `bloqueado`, `bloqueado_hasta`.
3. Si `estado` ≠ `Habilitado` o `bloqueado` = 1 → rechazar.
4. Backend compara la contraseña con `contrasena_cifrada` usando **bcrypt o argon2** (la base solo guarda el hash).
5. Backend llama `usp_Usuario_RegistrarIngreso @id_usuario, @exitoso` (1 o 0). Esto cuenta intentos fallidos y bloquea la cuenta según los parámetros `MAX_INTENTOS_FALLIDOS` (3) y `MINUTOS_BLOQUEO` (15).
6. Si `exitoso`, emitir token (JWT en cookie `httpOnly`) y devolver usuario + **lista de permisos** (hoy no hay procedimiento para listar los permisos de un usuario: ver `SEG-06`).
7. **Inactividad:** el parámetro `MINUTOS_INACTIVIDAD` (15) **lo aplica la aplicación**, no la base. El backend debe expirar la sesión por inactividad.
8. `POST /api/auth/logout` llama `usp_Usuario_CerrarSesion`.
9. Si `debe_cambiar_clave` = 1, el frontend obliga a cambiar la contraseña (`usp_Usuario_CambiarContrasena`, que **sí** permite al propio usuario cambiarla; exige permiso solo si cambia la de otro).
10. **Instalación inicial:** el usuario `admin` se siembra con el texto `REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION` y `debe_cambiar_clave = 1`. Hace falta un script `backend/scripts/crear-admin.js` que genere el hash real y lo guarde (con `usp_Usuario_CambiarContrasena` o un `UPDATE` documentado). Sin esto nadie puede entrar.

### 2.4 Flujo de venta (3 pasos, el único con varias llamadas)

`usp_Venta_Registrar` (crea venta **Pendiente**, asigna lotes por FEFO, aplica promociones y **reserva** stock) → `usp_Cobro_Registrar` (una o varias veces, cobro mixto) → `usp_Venta_Confirmar` (descuenta stock, crea cuenta por cobrar si es a crédito, genera asiento). Si no se confirma en `MINUTOS_RESERVA` (30) y no hay cobros, la reserva se libera. Cada paso es transaccional por sí mismo; el backend no abre transacciones propias.

### 2.5 Convención de rutas de la API

`/api/<modulo>/<recurso>`; por ejemplo `/api/catalogo/productos`, `/api/inventario/lotes/:id/bloquear`. El nombre de carpeta del backend y del frontend es el del módulo (sección 1.3).

---

## 3. Estado actual del frontend y plan de menú

### 3.1 Qué existe (verificado en el zip)

- **Rutas por módulo:** cada módulo registra sus pantallas en `frontend/src/modules/<modulo>/routes.jsx` (exporta un arreglo `{ path, element }`). `src/modules/routes.js` los carga con `import.meta.glob('./*/routes.jsx')` y `App.jsx` los monta bajo `/dashboard`. **No se edita `App.jsx`.** Los `path` deben empezar con el nombre del módulo (`ventas/listar`). Hoy los 11 `routes.jsx` exportan `[]`.
- **Pantalla provisional:** cualquier ruta bajo `/dashboard/*` sin pantalla real muestra «Módulo en construcción».
- **Menú lateral:** `components/Sidebar.jsx`, **estático** (arreglo `menu` dentro del archivo). Hoy tiene 5 grupos y 8 enlaces:

| Grupo | Opción | URL |
|---|---|---|
| (directo) | Solicitud de compra | `/dashboard/compras/solicitud` |
| Usuario | Datos personales | `/dashboard/seguridad/datos-personales` |
| Usuario | Gestión usuario | `/dashboard/seguridad/usuarios` |
| Ventas | Listar ventas | `/dashboard/ventas/listar` |
| Almacén | Gestión producto | `/dashboard/catalogo/productos` |
| Almacén | Gestión atributo | `/dashboard/catalogo/atributos` |
| Almacén | Gestión lote | `/dashboard/inventario/lotes` |
| Compras | Gestión proveedor | `/dashboard/proveedores-clientes/proveedores` |

- **`services/` está vacío:** no hay cliente de API.
- **Login ficticio:** `pages/Login.jsx` hace `navigate('/dashboard')` con cualquier credencial. `DashboardLayout.jsx` no protege la ruta; el botón «Salir» solo navega a `/login`.
- **Variable de entorno:** `VITE_API_URL=http://localhost:3000/api`.

### 3.2 Hallazgos del frontend

**FE-01 · P1 · Login y sesión reales**
- **Dónde:** `frontend/src/pages/Login.jsx`, `layouts/DashboardLayout.jsx`, `components/Sidebar.jsx` (botón Salir).
- **Actual:** cualquier usuario entra; ninguna ruta está protegida.
- **Problema:** sin autenticación real no hay permisos ni trazabilidad (todas las operaciones necesitan un `id_usuario`).
- **Solución:** crear un `AuthContext` (`frontend/src/services/auth.js` o `src/context/`), `Login` llama a `POST /api/auth/login`, guarda el usuario y sus permisos; `DashboardLayout` redirige a `/login` si no hay sesión; «Salir» llama a `POST /api/auth/logout`; si `debe_cambiar_clave` = 1, forzar pantalla de cambio de contraseña. Cliente base en `src/services/api.js` (usa `VITE_API_URL`, `credentials: 'include'`, traduce el error `{ error: { codigo, mensaje } }`).
- **Aceptación:** sin sesión, `/dashboard/*` redirige a `/login`; credencial inválida muestra el mensaje del backend; tras 3 fallos la cuenta se bloquea (mensaje del procedimiento); a los 15 min de inactividad se cierra la sesión.
- **Coordinación:** `DashboardLayout.jsx` y `Sidebar.jsx` son del owner; depende de `SEG-06` (permisos del usuario) y del backend de autenticación (tatuse).

**FE-02 · P1 · Menú completo por módulo y por permiso**
- **Dónde:** `components/Sidebar.jsx` (archivo compartido).
- **Actual:** menú fijo con 8 opciones para 11 módulos; no oculta opciones según permisos.
- **Problema:** cada integrante tendría que editar un archivo compartido para agregar sus opciones → conflictos constantes en Git.
- **Solución propuesta (la decide el owner):** cada módulo exporta su menú en `frontend/src/modules/<modulo>/menu.js` (`{ grupo, icono, orden, items: [{ label, to, permiso }] }`); `Sidebar` los carga con `import.meta.glob('../modules/*/menu.js', { eager: true })`, los ordena y filtra por `permiso` contra la lista de permisos del usuario. Así **ningún integrante vuelve a tocar `Sidebar.jsx`**. El menú objetivo está en 3.3.
- **Aceptación:** agregar una opción nueva solo requiere editar el `menu.js` del propio módulo; un usuario sin el permiso no ve la opción.

**FE-03 · P2 · Opciones del menú sin respaldo en la base de datos**
- **«Solicitud de compra»** (`compras/solicitud`): la base **no tiene** solicitudes ni pedidos de compra. Lo más cercano es `usp_Compra_Registrar`, que registra la compra ya hecha. Ver `CMP-11`.
- **«Gestión atributo»** (`catalogo/atributos`): la base **no tiene** el concepto «atributo». Hoy existen **categorías** (`Categoria`). Si «atributo» significa datos farmacéuticos (principio activo, laboratorio, forma farmacéutica), requiere tablas nuevas: ver `CAT-02`. Hay que decidir qué significa.
- **«Datos personales»** (`seguridad/datos-personales`): no existe un procedimiento para que el usuario lea su perfil ni edite su nombre (`usp_Usuario_Listar` y `usp_Usuario_Modificar` exigen `USUARIOS_GESTIONAR`). Solo el cambio de contraseña propio está resuelto. Ver `SEG-06`.
- **Solución:** decidir y documentar cada caso antes de construir la pantalla.

**FE-04 · P2 · Cliente de API y estructura de servicios**
- **Dónde:** `frontend/src/services/` (vacío).
- **Solución:** `services/api.js` (fetch base: URL, credenciales, errores) lo crea el owner; cada módulo crea sus llamadas en `frontend/src/modules/<modulo>/services/<modulo>Service.js` importando `api.js`. Nadie escribe `fetch` suelto dentro de las pantallas.
- **Aceptación:** ninguna pantalla contiene URLs de la API; todas pasan por el servicio de su módulo.

### 3.3 Menú objetivo (propuesta, derivada de los procedimientos existentes)

Rutas relativas a `/dashboard`. «Permiso» es el que valida el procedimiento principal.

| Módulo | Opciones de menú | Procedimientos que usa | Permiso |
|---|---|---|---|
| **Seguridad** | Datos personales · Usuarios · Roles y permisos | `usp_Usuario_*`, `usp_Rol_*`, `usp_Permiso_Listar` | `USUARIOS_GESTIONAR`, `ROLES_GESTIONAR` |
| **Administración** | Historial de actividad · Parámetros · Respaldos | `usp_Historial_Consultar`, `usp_Parametro_*`, `usp_Respaldo_Generar` | `HISTORIAL_VER`, `PARAMETROS_GESTIONAR`, `RESPALDO_GENERAR` |
| **Catálogo** | Productos · Categorías · Códigos de barras/QR · Sugerencia de precios | `usp_Producto_*`, `usp_Categoria_*`, `usp_CodigoProducto_*` | `PRODUCTOS_GESTIONAR`, `PRODUCTOS_CONSULTAR` |
| **Proveedores y clientes** | Proveedores · Clientes · Saldo de proveedor/cliente | `usp_Proveedor_*`, `usp_Cliente_*` | `PROVEEDORES_GESTIONAR`, `CLIENTES_GESTIONAR` |
| **Compras y gastos** | Registrar compra · Consultar compras · Costos adicionales · Recepción · Pagos a proveedor · Devolución a proveedor · Gastos | `usp_Compra_*`, `usp_CostoAdicional_Registrar`, `usp_DistribucionCosto_Calcular`, `usp_Recepcion_*`, `usp_Pago*`, `usp_DevolucionProveedor_Registrar`, `usp_Gasto_Registrar` | `COMPRAS_REGISTRAR`, `COMPRAS_PAGAR`, `RECEPCION_REGISTRAR`, `GASTOS_REGISTRAR` |
| **Inventario** | Existencias · Lotes · Movimientos (kardex) · Ajustes · Alertas de vencimiento | `usp_Inventario_*`, `usp_Lote_*`, `usp_MovimientoInventario_Consultar` | `INVENTARIO_CONSULTAR`, `INVENTARIO_AJUSTAR`, `INVENTARIO_AJUSTE_APROBAR` |
| **Ventas y crédito** | Nueva venta · Listar ventas · Cobros · Devoluciones · Anulaciones · Cuentas por cobrar | `usp_Venta_*`, `usp_Cobro_*`, `usp_DevolucionVenta_Registrar`, `usp_CuentaPorCobrar_*` | `VENTAS_REGISTRAR`, `VENTAS_CONSULTAR`, `VENTAS_DEVOLVER`, `VENTAS_ANULAR`, `CREDITO_GESTIONAR` |
| **Promociones** | Campañas · Promociones · Historial de campañas · Reporte de descuentos | `usp_Campana_*`, `usp_Promocion_*` | `PROMOCIONES_GESTIONAR`, `REPORTES_VER` |
| **Caja y tesorería** | Abrir/cerrar caja · Movimientos de caja · Medios de pago · Cuentas bancarias | `usp_SesionCaja_*`, `usp_MovimientoCaja_*`, `usp_MedioPago_*`, `usp_CuentaBancaria_*`, `usp_Caja_Registrar` | `CAJA_OPERAR`, `CAJA_CONSULTAR`, `MEDIOS_PAGO_GESTIONAR` |
| **Contabilidad** | Plan de cuentas · Modelos contables · Periodos · Asientos · Activos fijos · Libro diario · Libro mayor · Balance de comprobación | `usp_CuentaContable_*`, `usp_ModeloContable_*`, `usp_PeriodoContable_*`, `usp_Asiento_*`, `usp_ActivoFijo_*`, `usp_Reporte_LibroDiario/Mayor/BalanceComprobacion` | `CONTABILIDAD_GESTIONAR`, `CONTABILIDAD_CONSULTAR`, `PERIODOS_GESTIONAR`, `ACTIVOS_GESTIONAR` |
| **Reportes** | Ventas · Compras · Inventario valorizado | `usp_Reporte_Ventas/Compras/Inventario` | `REPORTES_VER` |

---

## 4. Base de datos: estructura, convenciones y flujo de cambios

### 4.1 Estructura propuesta de `database/`

```
database/
├── install/
│   ├── 01_tablas.sql
│   ├── 02_datos_iniciales.sql
│   ├── 03_procedimientos_base.sql
│   ├── 04_procedimientos_compras_inventario.sql
│   ├── 05_procedimientos_ventas_promociones.sql
│   ├── 06_procedimientos_caja_contabilidad_reportes.sql
│   └── 08_seguridad_roles_sql.sql                 ← se aplica al final (ver TRV-01)
├── legacy/
│   ├── 09_migracion_reserva_stock.sql             ← solo para bases antiguas; NO ejecutar en instalación nueva
│   └── 10_migracion_costos_adicionales.sql        ← ídem
├── migrations/
│   ├── 001_base_esquema.sql                       ← todos los cambios de TABLAS de este documento (ver 7, fase 2)
│   ├── 002_seguridad_*.sql
│   └── NNN_<modulo>_<descripcion>.sql
├── tests/
│   ├── 07_prueba_flujo_completo.sql               ← prueba de punta a punta (base recién creada)
│   └── NNN_<modulo>_<hallazgo>_test.sql           ← una prueba por hallazgo
└── README.md                                       ← orden de ejecución
```

> **No mantener a la vez el archivo combinado `FarmaciaMaman_instalacion_completa.sql` y los scripts 01–06:** se desincronizan. La instalación usa los scripts separados, en orden `01 → 02 → 03 → 04 → 05 → 06 → 08`; la prueba `07` se corre después de `06` y **antes** del `08`.

**Reglas de migración**

- Numeración correlativa; **nunca se renumera ni se edita una migración ya aplicada**.
- Idempotente: se puede ejecutar dos veces sin error y sin duplicar datos.
- **Primero las tablas, luego los procedimientos.** Las migraciones de esquema (`ALTER TABLE`, `CREATE TABLE`, `CHECK`) van todas juntas y temprano (sección 7, fase 1); así los procedimientos se ajustan una sola vez.
- Cada migración incluye su **prueba** (`tests/…_test.sql`): crea datos mínimos, ejecuta, verifica con `THROW` si algo falla y deja la base como estaba.
- Al terminar cada PR con base de datos: el owner aplica la migración en SQL Server y se corre `07_prueba_flujo_completo.sql`. Como el 07 exige una **base recién creada** y deja datos de prueba, se ejecuta sobre una base de pruebas reconstruida (`DROP DATABASE` + `01`…`06` + migraciones aplicadas hasta la fecha), nunca sobre la base con datos reales.

### 4.2 Convenciones que ya usa el SQL (hay que seguirlas)

| Tema | Convención |
|---|---|
| Nombres | `usp_<Entidad>_<Acción>` (procedimientos), `fn_<Nombre>`, `vw_<Nombre>`; tablas en singular y PascalCase |
| Permisos | Primera línea: `IF dbo.fn_TienePermiso(@id_usuario, N'PERMISO') = 0 THROW 50003, N'No tiene permiso…', 1;` (o `fn_TieneAlgunPermiso` con 2 permisos) |
| Errores | `THROW 50001…50005` con mensaje en español (sección 2.2) |
| Historial | `EXEC dbo.usp_Historial_Registrar @id_usuario, N'<Módulo>', N'<Acción>', <referencia>;` La referencia debe ser el **id** (o un texto que lo contenga) de lo afectado |
| Detalles | Entrada JSON + `OPENJSON … WITH (…)` + `ISJSON(@x) <> 1 THROW` |
| Transacciones | `SET XACT_ABORT ON; BEGIN TRAN; … COMMIT;` para todo lo que toque varias tablas |
| Existencia | `UPDATE … ; IF @@ROWCOUNT = 0 THROW 50001, N'… no existe.', 1;` |
| Estados | Texto con `CHECK` (`Habilitado`/`Deshabilitado`, `Pendiente`/`Confirmada`/`Anulada`…) |
| Borrado | Se **deshabilita**, no se borra (salvo excepciones señaladas en los hallazgos) |
| Parámetros | Tabla `Parametro` + `dbo.fn_ParametroInt(clave, defecto)` (solo enteros) |
| Tablas temporales | Toda columna de texto de un `CREATE TABLE #tmp` lleva `COLLATE DATABASE_DEFAULT`; si no, hereda la collation de `tempdb` y choca con la de la base (ver `TRV-11`) |
| Contabilidad | Las operaciones llaman a `usp_Asiento_ContabilizarAuto` **después** de confirmar; un fallo contable **no** bloquea la operación (queda pendiente) |

**Parámetros existentes (script 02):** `MAX_INTENTOS_FALLIDOS`=3, `MINUTOS_BLOQUEO`=15, `DIAS_ALERTA_VENCIMIENTO`=60, `DESCUENTO_MANUAL_MAX_PORC`=10, `DESCUENTO_PROMO_MAX_PORC`=50, `MINUTOS_RESERVA`=30, `MARGEN_MINIMO_PORC`=10, `DIAS_CREDITO_DEFECTO`=30, `MINUTOS_INACTIVIDAD`=15.

---

## 5. Hallazgos transversales

**TRV-01 · P1 · Ejecutar las pruebas (07) y aplicar los roles de SQL (08)**
- **Dónde:** `07_prueba_flujo_completo.sql` y `08_seguridad_roles_sql.sql` (scripts reales, separados del archivo combinado).
- **Actual:** ambos existen pero **nunca se ejecutaron en un SQL Server real** (el propio 08 lo advierte). El 07 recorre 13 bloques de punta a punta y falla con `THROW 51000` indicando el paso; exige una base **recién creada** y deja datos de prueba. El 08 crea `rol_farmacia_app` (con `GRANT EXECUTE` sobre el esquema y `DENY SELECT/INSERT/UPDATE/DELETE`, y `DENY EXECUTE` sobre los procedimientos internos y programados) y `rol_farmacia_procesos` (solo los procesos programados). Los procedimientos siguen funcionando por encadenamiento de propiedad: **el código no usa SQL dinámico**, así que no se rompe.
- **Problema:** sin correr el 07 no se sabe que el SQL actual funciona; sin aplicar el 08, la cuenta de la aplicación puede leer las tablas y llamar a procedimientos internos (`usp_MovimientoInventario_Registrar`, `usp_Asiento_GenerarInterno`…), saltándose los permisos de negocio.
- **Solución:** (1) base nueva: ejecutar `01` a `06` en orden; (2) ejecutar el `07` y corregir lo que falle (cada `FALLÓ Nx` indica la regla); (3) como el 07 deja datos de prueba, **recrear la base** (`DROP DATABASE` + `01`…`06`) antes de usarla de verdad; (4) ejecutar el `08` y crear el login `farmacia_app` con la contraseña real (nunca en un archivo del repositorio); (5) verificar con ese login.
- **Aceptación:** `07` termina con la fila «PRUEBAS COMPLETADAS»; con el login de la aplicación, `SELECT * FROM dbo.Usuario` falla y `EXEC dbo.usp_MovimientoInventario_Registrar …` falla; los flujos normales (venta, compra, ajuste) siguen funcionando.
- **Coordinación:** owner (único con acceso a SQL Server). Efectos del 08 sobre el backend: ver `TRV-04` y `ADM-01`.

**TRV-02 · P2 · Guardia «solo desde otro procedimiento» (defensa adicional al script 08)**
- **Dónde:** `usp_MovimientoInventario_Registrar` (≈1250), `usp_Asiento_GenerarInterno` (2707), `usp_Asiento_Construir` (2665), `usp_Historial_Registrar`.
- **Actual:** los internos no validan permisos por sí mismos. El script 08 ya les niega `EXECUTE` al rol de la aplicación, **pero solo protege cuando se aplica y mientras no se otorguen permisos de más**.
- **Solución:** como segunda capa, al inicio de cada interno: `IF @@NESTLEVEL < 2 THROW 50003, N'Procedimiento interno: no se puede ejecutar directamente.', 1;` (`@@NESTLEVEL` vale 1 si lo llama el cliente y ≥2 si lo llama otro procedimiento). El script 07 no los llama directamente, pero verificarlo tras el cambio.
- **Aceptación:** llamar directamente a cada interno lanza 50003 incluso con un usuario con permisos amplios; los flujos normales siguen funcionando.

**TRV-03 · P1 · Historial con la referencia equivocada**
- **Dónde:** `usp_Lote_Bloquear` (1746), `usp_Campana_Finalizar` (2264), `usp_Promocion_Desactivar` (2327), `usp_Inventario_Ajustar` (1806; pasa el motivo como referencia).
- **Actual:** pasan el **motivo** como `referencia`. En una finalización normal (sin motivo) la referencia queda `NULL`.
- **Problema:** `HistorialActividad` no dice **qué** lote, campaña o promoción fue.
- **Solución:** `referencia = LEFT(CONCAT(N'Lote ', @id_lote, N': ', @motivo), 200)` (así lo hace bien `usp_Cobro_Revertir`). Aplicar el mismo patrón a todos.
- **Aceptación:** tras ejecutar cada procedimiento, la última fila de `HistorialActividad` contiene el id y el motivo.

**TRV-04 · P1 · Procesos programados no existen**
- **Dónde:** `usp_Lote_MarcarVencidos`, `usp_CuentaPorCobrar_ActualizarVencidas`, `usp_Promocion_ActualizarVigencia` (los tres sin parámetros), `usp_Venta_LiberarReservasVencidas @devolver BIT = 1`, `usp_Asiento_GenerarPendientes @id_usuario INT`, `usp_Respaldo_Generar @carpeta, @id_usuario`.
- **Actual:** ninguno está programado. Además, el script 08 **niega `EXECUTE` sobre cinco de ellos al rol de la aplicación** (todos salvo `GenerarPendientes`) y los concede a `rol_farmacia_procesos`.
- **Problema:** sin ellos no hay lotes vencidos marcados, las campañas no empiezan solas, las deudas no pasan a vencidas y los asientos pendientes nadie los reintenta. **Y programarlos desde el backend con la cuenta de la aplicación no funcionaría una vez aplicado el 08.**
- **Solución:** trabajos del **Agente de SQL Server** (`database/migrations/NNN_jobs_agente.sql`) que se ejecuten con una cuenta miembro de `rol_farmacia_procesos`: vencidos y vigencia de promociones cada noche (03:00); reservas vencidas cada 5 min; cuentas por cobrar vencidas cada noche; respaldo diario. Si el entorno no tiene Agente (Express), usar `node-cron` desde el backend pero con una **segunda conexión** (login propio en `rol_farmacia_procesos`), nunca con la cuenta de la aplicación. `usp_Asiento_GenerarPendientes` valida `CONTABILIDAD_GESTIONAR`: el job necesita un `@id_usuario` con ese permiso (usuario `sistema` deshabilitado para ingreso web). `usp_Historial_Registrar` acepta `id_usuario` nulo en los procesos que ya lo usan (p. ej. liberar reservas).
- **Aceptación:** los trabajos existen, corren con el login de procesos y dejan constancia en `HistorialActividad`.

**TRV-05 · P2 · Búsqueda sin distinguir acentos**
- **Dónde:** `usp_Producto_Buscar` (1063), `usp_Cliente_Listar` (≈1211), cualquier `LIKE`.
- **Actual:** la base usa `Modern_Spanish_CI_AS`: ignora mayúsculas pero **no tildes**.
- **Problema:** «acetaminofen» no encuentra «Acetaminofén»; «Pena» no encuentra «Peña».
- **Solución:** en las comparaciones de búsqueda usar `COLLATE Modern_Spanish_CI_AI` (p. ej. `p.nombre COLLATE Modern_Spanish_CI_AI LIKE N'%' + @texto + N'%'`).
- **Aceptación:** buscar sin tildes encuentra productos y clientes con tildes.

**TRV-06 · P1 · Costo real por lote y costo en la venta**
- **Dónde:** `Lote` (sin costo), `DetalleVenta` (sin costo), `usp_Asiento_GenerarInterno` (≈2719: `SUM(d.cantidad * p.precio_costo)`), `usp_Reporte_Inventario` (3016), `usp_Recepcion_Confirmar` (1543; sobreescribe `Producto.precio_costo` con el costo de la última recepción).
- **Actual:** el costo de ventas, el valor del inventario y el margen usan `Producto.precio_costo` = **costo de la última compra**, no el costo real de cada lote ni el del momento de la venta.
- **Problema:** el costo de ventas y el inventario contable se desfasan; cualquier reporte de utilidad sale mal; si el asiento queda pendiente se calcula con el costo del día en que se contabilice, no del de la venta.
- **Solución:** (1) `ALTER TABLE Lote ADD costo_unitario DECIMAL(12,4) NULL`, llenado en `usp_Recepcion_Confirmar` desde `costo_ajustado` (ya con flete prorrateado); (2) `ALTER TABLE DetalleVenta ADD costo_unitario DECIMAL(12,4) NULL`, copiado desde `Lote.costo_unitario` en `usp_Venta_Registrar` (la línea ya tiene `id_lote`); (3) el asiento usa `SUM(d.cantidad * d.costo_unitario)`; (4) `usp_Reporte_Inventario` valoriza con `Lote.costo_unitario`; (5) rellenar lotes y ventas antiguos con `Producto.precio_costo` como valor inicial.
- **Aceptación:** dos lotes del mismo producto con distinto costo; vender de ambos; el costo de ventas del asiento es la suma exacta por lote; el inventario valorizado coincide con la cuenta 1.1.4.
- **Coordinación:** Inventario (JustaRivera), Compras (JustaRivera), Ventas (Jhonkendal), Contabilidad (adry-g1), Reportes (owner). **Es un cambio de esquema: va en la migración 001.**

**TRV-07 · P1 · Venta fraccionada (presentaciones y unidad base)**
- **Dónde:** `Producto`, `CodigoProducto`, `Lote`, `DetalleCompra`, `DetalleRecepcion`, `DetalleVenta`, `ProductoPromocion`, `usp_Producto_*`, `usp_Compra_Registrar`, `usp_Recepcion_*`, `usp_Venta_Registrar`, `fn_PromocionVigente`.
- **Actual:** todo se cuenta en **unidades enteras con un único precio** por producto. No existe caja/blíster/tableta.
- **Problema:** una farmacia vende fraccionado (caja, blíster, tableta). Hoy habría que crear productos distintos sin relación y el stock de uno no bajaría al vender el otro.
- **Solución (decisión de diseño):** el **stock se guarda siempre en la unidad base** (tableta, cápsula, ampolla, ml…). Se agregan presentaciones con factor de conversión:
  - `ALTER TABLE Producto ADD es_fraccionable BIT NOT NULL DEFAULT 0, unidad_base NVARCHAR(30) NULL`.
  - Tabla nueva `PresentacionProducto(id_presentacion PK, id_producto FK, nombre, factor INT CHECK (factor >= 1), precio_venta DECIMAL(12,2), estado)`; `UNIQUE(id_producto, nombre)`. **Todo producto tiene al menos su presentación base (factor 1)**, creada automáticamente en `usp_Producto_Registrar`. Un producto con `es_fraccionable = 0` solo admite factor 1.
  - `CodigoProducto` apunta a una presentación (`id_presentacion`).
  - `Lote.cantidad` sigue siendo entero, **en unidad base**; FEFO y reservas funcionan igual.
  - Compras y recepción: se compra en la presentación comprada (p. ej. cajas) y se convierte a unidad base al crear el lote; el costo unitario se divide por el factor (por eso `precio_costo` ya tiene 4 decimales).
  - `DetalleVenta` guarda `id_presentacion`, cantidad en esa presentación y cantidad en unidad base; el precio sale de la presentación.
  - Promociones: decidir a qué presentación aplican (ver `PRO-11`).
  - Redondeo: definir una regla única (2 decimales, `ROUND`) y aplicarla en un solo lugar.
- **Aceptación:** producto con caja de 100 y blíster de 10; comprar 2 cajas → stock 200; vender 1 blíster y 3 tabletas → stock 187; el kardex y la valorización cuadran; un producto no fraccionable rechaza presentaciones extra.
- **Coordinación:** **afecta a Catálogo, Compras, Inventario, Ventas, Promociones y Reportes.** Se diseña una vez en la migración 001 y cada módulo adapta sus procedimientos después.

**TRV-08 · P1 · Decisiones previas: facturación (SIN), impuestos y medicamentos controlados**
- **Dónde:** `Venta`, `Producto`, `Cliente`, plan de cuentas.
- **Actual:** el sistema emite un comprobante interno sin validez fiscal; no hay impuestos, ni receta, ni registro de controlados.
- **Problema:** en Bolivia la venta normalmente exige factura; la farmacia además maneja medicamentos con receta y controlados.
- **Solución:** **no programar** hasta definir con el contador y la administración: (a) cómo se factura (sistema facturador propio o de terceros, integración), (b) IVA/IT y su registro contable (los números concretos los confirma el contador), (c) qué productos requieren receta o son controlados y qué registro se lleva. Esas decisiones agregan columnas (`Cliente`: tipo de documento, razón social; `Producto`: banderas) y tablas; por eso van **antes** de la migración 001.
- **Coordinación:** owner + contador.

**TRV-09 · P1 · Procedimientos de lectura que faltan para las pantallas**
- **Dónde:** catálogo de procedimientos (ver anexo).
- **Actual:** verificado en el anexo — no existen:
  - `usp_Rol_Listar` (llenar el selector de rol al crear usuarios).
  - `usp_Usuario_ObtenerPerfil` y `usp_Usuario_ListarPermisos @id_usuario` (perfil y menú por permisos).
  - `usp_Caja_Listar` (elegir caja al abrir sesión; `usp_SesionCaja_Abrir` pide `@id_caja`).
  - `usp_Campana_Listar` (listar campañas; hoy solo se listan promociones).
  - `usp_Recepcion_Consultar` (ver recepciones pendientes de confirmar).
  - `usp_Gasto_Consultar`, `usp_PagoProveedor_Consultar`.
  - `usp_Producto_ObtenerPorId` (editar un producto).
- **Solución:** crear cada uno con validación de permiso y paginación opcional (`@pagina INT = 1, @tamano INT = 50`); solo lectura. Cada responsable crea los de su módulo.
- **Aceptación:** cada pantalla del menú objetivo (3.3) puede poblar sus listas sin consultar tablas directamente.

**TRV-10 · P2 · Paginación y filtros en los listados**
- **Dónde:** `usp_Producto_Buscar`, `usp_Cliente_Listar`, `usp_Proveedor_Listar`, `usp_Compra_Consultar`, `usp_Venta_Consultar`, `usp_MovimientoInventario_Consultar`, `usp_Historial_Consultar`, reportes.
- **Problema:** sin paginación, las listas crecen sin límite y el frontend se vuelve lento.
- **Solución:** agregar `@pagina INT = 1, @tamano INT = 50` al final y `ORDER BY … OFFSET (@pagina-1)*@tamano ROWS FETCH NEXT @tamano ROWS ONLY`, devolviendo además el total de filas.

**TRV-11 · P1 · Conflicto de collation entre `tempdb` y la base en las tablas temporales (hallado al ejecutar la prueba 07)**
- **Dónde:** `usp_Asiento_Construir` (script 06, `JOIN #base b ON b.base = m.base`, ≈286) y las tablas temporales con columnas de texto creadas con `CREATE TABLE #…`: `#base` (06 líneas 321 y 532), `#l` (06:184), `#pend` y `#err` (06:420–421), `#det` (04:104), `#rec` (04:284), `#r` (04:324), `#dev` (05:317) y las de texto que haya en `#pz` (05:53).
- **Actual:** la base usa `Modern_Spanish_CI_AS`; las tablas temporales viven en `tempdb`, cuya collation es la del servidor (`SQL_Latin1_General_CP1_CI_AS` en el equipo donde se probó). Al comparar una columna de una tabla temporal con una de la base, SQL Server lanza «Cannot resolve the collation conflict…».
- **Problema:** `usp_Asiento_ContabilizarAuto` captura el error y lo deja en el historial («Asiento pendiente de contabilizar»), por diseño. Resultado: **ninguna operación genera su asiento contable automáticamente** (compras, ventas, pagos, gastos, cobros de crédito, costos adicionales) en un servidor cuyo `tempdb` tenga otra collation, y nadie se entera salvo por el historial. La prueba 07 lo detectó en `FALLÓ 5d6`. En un servidor donde ambas collations coincidan el error no aparece, por eso es peligroso: depende del entorno.
- **Solución:** declarar **todas** las columnas de texto de las tablas temporales con `COLLATE DATABASE_DEFAULT` (por ejemplo `CREATE TABLE #base(base NVARCHAR(12) COLLATE DATABASE_DEFAULT, id_cuenta INT NULL, valor DECIMAL(14,2))`). Se aplica de forma uniforme, aunque hoy no todas se comparen, para eliminar la clase de error. Se entrega en la migración `database/migrations/000_fix_colacion_tablas_temporales.sql` con `CREATE OR ALTER` de cada procedimiento afectado, generada por script a partir de los originales para que **solo cambien esas líneas**. La regla queda en `AGENTS.md` y en la tabla de convenciones (4.2).
- **Aceptación:** con `tempdb` en otra collation, tras la migración la prueba 07 supera el bloque 5d6; `vw_OperacionesSinAsiento` queda vacía tras compras, costos y ventas; ningún procedimiento deja filas «Asiento pendiente de contabilizar» en una ejecución normal.
- **Nota:** tras corregirlo, la prueba 07 seguirá avanzando hasta sus verificaciones de asientos, periodos, depreciación y reportes (bloques 6 a 13), que hasta ahora no se habían alcanzado. Es esperable que aparezcan hallazgos nuevos.

---

## 6. Hallazgos por módulo

### 6.1 Seguridad y acceso — responsable: tatuse

**SEG-01 · P1 · Proteger al último administrador al cambiar el rol**
- **Dónde:** `usp_Usuario_Modificar` (≈858).
- **Actual:** cambia nombre y rol si el rol existe y el actor tiene `USUARIOS_GESTIONAR`. **No** verifica que quede alguien con ese permiso. En cambio `usp_Usuario_Deshabilitar` y `usp_Rol_AsignarPermisos` sí lo verifican.
- **Problema:** se puede quitar el rol de administradora a la única administradora y dejar el sistema sin quien gestione usuarios.
- **Solución:** dentro de una transacción, después del `UPDATE`, comprobar que exista al menos un usuario `Habilitado` con `USUARIOS_GESTIONAR` (misma comprobación que usa `usp_Rol_AsignarPermisos`); si no, `THROW 50001, N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.', 1;` y revertir.
- **Aceptación:** con una sola administradora, cambiarle el rol a «Personal de atención» falla con 50001 y el rol no cambia.

**SEG-02 · P1 · Parámetros de seguridad sin validación de rango**
- **Dónde:** `usp_Parametro_Modificar` (≈956).
- **Actual:** solo exige que el valor no esté vacío.
- **Problema:** se puede guardar `MAX_INTENTOS_FALLIDOS = 0`, `MINUTOS_BLOQUEO = -10` o texto («abc»), dejando a todos sin poder entrar o sin bloqueo, y `fn_ParametroInt` caería al valor por defecto de forma silenciosa.
- **Solución:** agregar a `Parametro` las columnas `tipo` (`INT`/`DEC`/`TEXTO`), `valor_min`, `valor_max`; validar en el procedimiento (`TRY_CAST` según tipo y rango). Rangos sugeridos: `MAX_INTENTOS_FALLIDOS` 1–10, `MINUTOS_BLOQUEO` 1–1440, `MINUTOS_INACTIVIDAD` 1–480, `DESCUENTO_PROMO_MAX_PORC` 1–100, `DESCUENTO_MANUAL_MAX_PORC` 0–100, `MARGEN_MINIMO_PORC` 0–1000, `MINUTOS_RESERVA` 1–1440, `DIAS_CREDITO_DEFECTO` 0–365, `DIAS_ALERTA_VENCIMIENTO` 1–730. Agregar además `fn_ParametroDec` para decimales (lo necesita `CAT-09`).
- **Aceptación:** modificar `MAX_INTENTOS_FALLIDOS` a 0, −1 o «abc» falla con 50001; un valor válido se guarda y queda en historial.

**SEG-03 · P2 · Registrar rol sin historial**
- **Dónde:** `usp_Rol_Registrar` (≈902).
- **Actual:** valida permiso y nombre duplicado, inserta, y termina sin dejar constancia.
- **Solución:** `EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Rol creado', @nombre_o_id;` dentro de la misma transacción (ver `SEG-04`).
- **Aceptación:** crear un rol deja una fila en `HistorialActividad` con el administrador y el id/nombre del rol.

**SEG-04 · P3 · Modificación e historial no son atómicos**
- **Dónde:** `usp_Usuario_Modificar` (858) y el mismo patrón en `usp_Usuario_Habilitar` (868), `usp_Usuario_Deshabilitar` (878), `usp_Parametro_Modificar`, `usp_Rol_Registrar`.
- **Actual:** `UPDATE` y luego `EXEC usp_Historial_Registrar`, sin transacción.
- **Problema:** si el historial falla, el cambio ya quedó sin constancia (improbable, pero rompe la trazabilidad).
- **Solución:** `SET XACT_ABORT ON; BEGIN TRAN; … COMMIT;` envolviendo cambio e historial.
- **Aceptación:** forzando un error en el historial (p. ej. con `THROW` temporal), el cambio se revierte.

**SEG-05 · P2 · Revisar permisos sembrados (separación de funciones)**
- **Dónde:** script 02, asignación de permisos a roles (≈636–650).
- **Actual:** `Personal de atención` tiene `CLIENTES_GESTIONAR` y `CREDITO_GESTIONAR`; `Administradora` tiene todos los permisos (incluye `INVENTARIO_AJUSTAR` e `INVENTARIO_AJUSTE_APROBAR`).
- **Problema:** estas combinaciones permiten fijar el límite de crédito y vender a crédito sin otra persona (`PRC-01`), y autoaprobar ajustes de inventario (`INV-02`).
- **Solución:** definir la matriz rol-permiso con el owner y expresarla en una migración (`INSERT`/`DELETE` sobre `RolPermiso`).

**SEG-06 · P1 · Lecturas y autoservicio de usuario que faltan**
- **Dónde:** catálogo de procedimientos.
- **Actual:** no hay forma de que un usuario vea su perfil, edite su nombre, ni de obtener los permisos de un usuario para armar el menú. `usp_Usuario_TienePermiso` responde un permiso por vez. `usp_Usuario_Listar` y `usp_Usuario_Modificar` exigen `USUARIOS_GESTIONAR`.
- **Solución:** `usp_Usuario_ObtenerPerfil @id_usuario` (nombre, usuario, rol, estado; el propio usuario o quien gestiona usuarios), `usp_Usuario_ActualizarPerfil @id_usuario, @nombre, @id_usuario_actor` (solo el nombre, solo el propio usuario), `usp_Usuario_ListarPermisos @id_usuario` (devuelve nombres de permiso), `usp_Rol_Listar @id_usuario_consulta`.
- **Aceptación:** un usuario con rol «Personal de atención» puede ver y actualizar su propio perfil y no el de otro; el login recibe la lista de permisos.

**SEG-07 · P3 · Mejoras futuras de seguridad**
Sesiones activas y cierre remoto (requiere tabla `SesionActiva` o almacén de sesiones del backend), recuperación de contraseña con verificación, autenticación en dos pasos para administradoras, caducidad de cuentas temporales (`Usuario.fecha_expiracion`), segunda aprobación para acciones críticas, auditoría con valores anteriores y nuevos, alertas por intentos fallidos o cambios de permisos, reporte de seguridad (usuarios, roles, permisos, bloqueos, eventos).

### 6.2 Administración — responsable: tatuse

**ADM-01 · P1 · Respaldo: nombre único, carpeta controlada y verificación**
- **Dónde:** `usp_Respaldo_Generar` (≈967).
- **Actual:** el archivo se llama `FarmaciaMaman_yyyyMMdd_HHmmss.bak` dentro de `@carpeta` (parámetro libre) y se ejecuta `BACKUP DATABASE … WITH INIT, CHECKSUM`.
- **Problema:** (1) dos respaldos en el mismo segundo producen el mismo nombre y `INIT` **sobrescribe**; (2) la carpeta la elige quien llama: puede apuntar a cualquier ruta accesible para la cuenta del servicio; (3) no se verifica la copia; (4) no hay política de retención; (5) el respaldo queda en el mismo servidor.
- **Solución:** nombre con milisegundos (`yyyyMMdd_HHmmss_fff`) o con `NEWID()`; leer la carpeta de un parámetro (`Parametro.RUTA_RESPALDOS`) en lugar de aceptarla libre (o validarla contra esa ruta); `RESTORE VERIFYONLY FROM DISK = @archivo WITH CHECKSUM` tras el respaldo; guardar la ruta en un parámetro con permisos de carpeta restringidos; política de retención (borrar copias de más de N días, trabajo programado); copia a otra ubicación.
- **Efecto del script 08:** niega `EXECUTE` sobre `usp_Respaldo_Generar` al rol de la aplicación (porque `BACKUP` no se cubre con encadenamiento de propiedad). Por tanto, **la pantalla «Respaldos» del menú no puede llamarlo con la cuenta de la aplicación.** Opciones: que el botón dispare un trabajo del Agente (`msdb.dbo.sp_start_job`, con permisos mínimos) o que use una conexión de procesos aparte. Decidirlo antes de construir la pantalla.
- **Aceptación:** dos llamadas seguidas generan dos archivos distintos; el procedimiento falla si la verificación falla; una ruta no autorizada se rechaza.

**ADM-02 · P2 · Programar respaldos automáticos**
- **Actual:** solo existe la ejecución manual. **Solución:** ver `TRV-04` (trabajo diario del Agente de SQL Server, o `node-cron` con la conexión de procesos, no la de la aplicación).

**ADM-03 · P3 · Restauración controlada**
- **Actual:** no existe. **Solución:** documentar un procedimiento operativo (runbook) en `database/README.md` para restaurar con la aplicación detenida (`RESTORE DATABASE … WITH REPLACE` requiere acceso exclusivo). **No** exponerlo como botón web sin controles de doble aprobación.

**ADM-04 · P2 · Parámetros con validación y descripción de unidades**
- Ver `SEG-02`: la validación se implementa una vez y sirve a Administración (pantalla de parámetros) y a Seguridad.

### 6.3 Catálogo de productos — responsable: JavierCaceres43

**CAT-01 · P1 · Venta fraccionada** — ver `TRV-07` (se diseña de forma transversal; el catálogo es el dueño de la tabla `PresentacionProducto`).

**CAT-02 · P1 · Datos farmacéuticos y banderas del producto**
- **Dónde:** `Producto` (nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, estado, id_categoria).
- **Actual:** todo dato farmacéutico va dentro del nombre.
- **Problema:** no se puede buscar por principio activo, ni ofrecer un sustituto, ni exigir receta, ni marcar controlados o cadena de frío.
- **Solución:** `ALTER TABLE Producto ADD principio_activo, laboratorio, forma_farmaceutica, concentracion (NVARCHAR, NULL), registro_sanitario NVARCHAR(40) NULL, requiere_receta BIT NOT NULL DEFAULT 0, es_controlado BIT NOT NULL DEFAULT 0, cadena_frio BIT NOT NULL DEFAULT 0, ubicacion NVARCHAR(40) NULL`. `usp_Producto_Registrar`/`Modificar` reciben estos datos como **parámetros opcionales al final**. Tabla de equivalentes se obtiene por `principio_activo + concentracion + forma_farmaceutica`. Decidir con la administración qué significa «Gestión atributo» del menú (`FE-03`).
- **Aceptación:** buscar por principio activo devuelve los productos equivalentes; un producto marcado como controlado queda excluido de promociones (ver `PRO-11`).
- **Coordinación:** `TRV-08` (receta y controlados).

**CAT-03 · P1 · Modificar producto no valida la categoría**
- **Dónde:** `usp_Producto_Modificar` (1027) frente a `usp_Producto_Registrar` (1010).
- **Actual:** el alta valida que la categoría exista y esté habilitada; la modificación **no**, aunque el documento de procedimientos dice que aplica las mismas validaciones.
- **Problema:** se puede mover un producto a una categoría deshabilitada; si la categoría no existe sale el error crudo de la llave foránea.
- **Solución:** copiar la validación de `usp_Producto_Registrar` (`THROW 50001` con mensaje claro).
- **Aceptación:** modificar con categoría inexistente o deshabilitada falla con 50001 y mensaje claro.

**CAT-04 · P2 · Deshabilitar un producto con stock o ventas pendientes**
- **Dónde:** `usp_Producto_Deshabilitar` (1045).
- **Actual:** deshabilita sin ningún aviso.
- **Problema:** el stock queda inmovilizado y una venta pendiente con ese producto no podrá confirmarse.
- **Solución:** bloquear si existen ventas `Pendiente` con el producto; si hay stock (`SUM(Lote.cantidad) > 0`), exigir un parámetro opcional `@confirmar_con_stock BIT = 0` y avisar la cantidad.
- **Aceptación:** con una venta pendiente falla; con stock falla salvo confirmación; sin ambas, deshabilita.

**CAT-05 · P2 · Cambiar `controla_lote` de 0 a 1**
- **Dónde:** `usp_Producto_Modificar` (1027).
- **Problema:** los lotes existentes de un producto que no controlaba lote tienen `fecha_vencimiento` NULL y quedan inconsistentes.
- **Solución:** si el cambio es de 0 a 1 y existen lotes con `cantidad > 0` y vencimiento NULL, `THROW 50001`, indicando corregirlos con `usp_Lote_CorregirVencimiento`.

**CAT-06 · P2 · El costo se edita a mano y la recepción lo sobreescribe**
- **Dónde:** `usp_Producto_Modificar` (parámetro `@precio_costo`), `usp_Recepcion_Confirmar` (1573: `UPDATE … precio_costo = r.costo`).
- **Problema:** dos orígenes para el mismo dato; el margen sugerido y los reportes pueden descuadrarse.
- **Solución:** `usp_Producto_Modificar` ignora el costo si el producto ya tuvo recepciones (conservar el valor), o se quita del formulario de edición y solo se acepta en el alta (carga inicial). Con `TRV-06`, el costo real vive en el lote.

**CAT-07 · P2 · Búsqueda más útil**
- **Dónde:** `usp_Producto_Buscar` (1063), `usp_Producto_ObtenerPorCodigo` (1079).
- **Actual:** `LIKE` por nombre y marca, sin tildes ignoradas, sin paginación; el código solo coincide exacto; `ObtenerPorCodigo` no devuelve stock.
- **Solución:** `TRV-05` (acentos) y `TRV-10` (paginación); buscar también por presentación y principio activo (`CAT-02`); que `ObtenerPorCodigo` devuelva stock disponible y próximo vencimiento para que el punto de venta no haga una segunda consulta; devolver también estado, para que el backend rechace productos deshabilitados.

**CAT-08 · P3 · Un código reemplazado no se puede reutilizar**
- **Dónde:** tabla `CodigoProducto`, restricción `UQ_CodigoProducto_codigo UNIQUE (codigo)` (script 01, ≈99).
- **Problema:** el índice único incluye códigos inactivos; los laboratorios a veces reutilizan códigos.
- **Solución:** eliminar la restricción y crear `CREATE UNIQUE INDEX UX_CodigoProducto_codigo_activo ON dbo.CodigoProducto(codigo) WHERE activo = 1;`.
- **Aceptación:** reemplazar un código y volver a asociar el viejo a otro producto funciona; dos códigos activos iguales siguen prohibidos.

**CAT-09 · P3 · Sugerencia de precios: terminología, decimales y costo 0**
- **Dónde:** `usp_Producto_SugerirPrecios` (1089), parámetro `MARGEN_MINIMO_PORC`.
- **Actual:** «margen» = `(venta − costo) / costo` (es **recargo sobre el costo**, así lo describe el parámetro); el parámetro se lee como entero (`fn_ParametroInt`) y no admite 12,5; los productos con costo 0 quedan fuera sin aviso.
- **Solución:** devolver también el margen real sobre el precio de venta, leer el parámetro con `fn_ParametroDec` (`SEG-02`) y devolver los productos sin costo con una bandera `sin_costo = 1`.

**CAT-10 · P2 · Trazabilidad del catálogo**
- **Dónde:** `usp_Categoria_Registrar/Modificar/Deshabilitar` (979–1009), `usp_Producto_Habilitar`, `usp_CodigoProducto_Asociar/Reemplazar` (1104–1128).
- **Actual:** no dejan historial.
- **Solución:** agregar `usp_Historial_Registrar` con el id afectado. Además crear tabla `HistorialPrecio(id, id_producto, precio_anterior, precio_nuevo, id_usuario, fecha)` alimentada por `usp_Producto_Modificar` cuando cambie `precio_venta`.
- **Aceptación:** cada operación deja historial; cambiar el precio deja una fila en `HistorialPrecio`.

**CAT-11 · P3 · Otras mejoras de catálogo**
Reactivar categorías (`usp_Categoria_Habilitar`); mensaje claro cuando el tipo de código es inválido (hoy sale el error crudo del `CHECK`); impuestos por producto (depende de `TRV-08`); equivalentes/sustitutos visibles en el punto de venta.

### 6.4 Proveedores y clientes — responsable: JavierCaceres43

**PRC-01 · P1 · Separar «fijar límite de crédito» de «vender a crédito»**
- **Dónde:** script 02 (rol `Personal de atención` con `CLIENTES_GESTIONAR` + `CREDITO_GESTIONAR`), `usp_Cliente_Registrar` (1184), `usp_Cliente_Modificar` (1194), `usp_Venta_Confirmar` (≈1991).
- **Actual:** quien atiende en mostrador puede subir el límite de crédito de un cliente y luego venderle a crédito, sin aprobación de nadie.
- **Solución:** permiso nuevo `CLIENTES_LIMITE_CREDITO` asignado solo a `Administradora`. `usp_Cliente_Registrar/Modificar` solo cambian `limite_credito` si el actor lo tiene (si no, conservan el valor y, en el alta, usan 0). Dejar el cambio en historial con valor anterior y nuevo.
- **Aceptación:** con `Personal de atención`, modificar el límite no tiene efecto o falla con 50003; con `Administradora` funciona y queda en historial.
- **Coordinación:** Seguridad (`SEG-05`), Ventas (Jhonkendal).

**PRC-02 · P1 · Ningún procedimiento deja historial**
- **Dónde:** los 10 procedimientos de `Proveedor` y `Cliente` (1143–1229).
- **Problema:** no se sabe quién creó, modificó o deshabilitó un cliente o proveedor, ni quién cambió un límite de crédito.
- **Solución:** `usp_Historial_Registrar` en alta, modificación, deshabilitación y habilitación, con el id; en cambios de límite incluir el valor anterior y el nuevo en la referencia.

**PRC-03 · P1 · Bloqueo de crédito por mora**
- **Dónde:** `usp_Venta_Confirmar` (rama `@a_credito = 1`, ≈1985–1991).
- **Actual:** comprueba `deuda + pendiente > limite_credito`; no mira si hay deudas vencidas.
- **Solución:** si existe una `CuentaPorCobrar` del cliente con `estado = 'Vencida'`, rechazar la venta a crédito (`THROW 50004`, mensaje «El cliente tiene deudas vencidas»); controlado por un parámetro nuevo `BLOQUEAR_CREDITO_POR_MORA` (1/0). Requiere que `usp_CuentaPorCobrar_ActualizarVencidas` corra (`TRV-04`).
- **Aceptación:** cliente con una deuda vencida no puede comprar a crédito aunque esté bajo su límite.
- **Coordinación:** Ventas (Jhonkendal).

**PRC-04 · P2 · Clientes sin documento y tipo de documento**
- **Dónde:** `Cliente.documento` (obligatorio y único), `usp_Cliente_Registrar/Modificar`.
- **Problema:** no se puede registrar a una persona sin documento (un niño, un extranjero); dos personas con la misma cédula y distinto complemento chocan; no hay tipo de documento (CI, NIT, pasaporte).
- **Solución:** `ALTER TABLE Cliente ADD tipo_documento NVARCHAR(12) NULL, complemento NVARCHAR(5) NULL`; `documento` permite NULL; unicidad con índice filtrado `UNIQUE(tipo_documento, documento, complemento) WHERE documento IS NOT NULL`.
- **Coordinación:** `TRV-08` (facturación pide tipo de documento y razón social).

**PRC-05 · P2 · Consultas de saldo devuelven vacío si el id no existe**
- **Dónde:** `usp_Proveedor_ConsultarSaldo` (≈1171), `usp_Cliente_ConsultarSaldo` (≈1221).
- **Solución:** verificar existencia y `THROW 50001, N'… no existe.', 1;` como el resto del sistema.

**PRC-06 · P2 · Búsqueda y listados**
- **Dónde:** `usp_Cliente_Listar` (≈1211), `usp_Proveedor_Listar`.
- **Solución:** `TRV-05` (acentos), `TRV-10` (paginación), buscar documento parcial, y que `usp_Proveedor_Listar` también acepte texto.

**PRC-07 · P3 · Validación de formato**
- **Solución:** rechazar nombre vacío o solo espacios (`NULLIF(LTRIM(RTRIM(@nombre)),'')`); validar longitud y caracteres del NIT/CI (el formato exacto lo define el contador).

**PRC-08 · P3 · Concurrencia en el crédito**
- **Dónde:** `usp_Venta_Confirmar` (rama de crédito).
- **Problema:** la suma de la deuda no bloquea al cliente; dos confirmaciones simultáneas del mismo cliente podrían pasar el límite.
- **Solución:** `SELECT … FROM Cliente WITH (UPDLOCK) WHERE id_cliente = @id_cliente` antes de sumar la deuda.

**PRC-09 · P2 · Datos de contacto, plazos y estado de cuenta**
- **Clientes:** `ALTER TABLE Cliente ADD telefono, direccion, correo, razon_social, dias_credito INT NULL`. Sin teléfono no hay cobranza. `dias_credito` reemplaza al parámetro global `DIAS_CREDITO_DEFECTO` cuando no es NULL.
- **Proveedores:** `ALTER TABLE Proveedor ADD contacto, telefono, correo, direccion, dias_credito INT NULL`.
- **Procedimientos:** agregar parámetros opcionales al final de `Registrar` y `Modificar` (sin romper la firma); `usp_Cliente_EstadoCuenta` y `usp_Proveedor_EstadoCuenta` (deudas, pagos y devoluciones).
- **Coordinación:** `dias_credito` del proveedor alimenta `CMP-07`.

**PRC-10 · P3 · Reactivar y precios por proveedor**
`usp_Cliente_Habilitar`, `usp_Proveedor_Habilitar`; tabla `ProductoProveedor(id_producto, id_proveedor, ultimo_costo, fecha)` para comparar precios entre proveedores.

### 6.5 Compras y gastos — responsable: JustaRivera

**CMP-01 · P1 · Cambiar el destino de una línea ya distribuida**
- **Dónde:** `usp_DetalleCompra_ClasificarDestino` (1368).
- **Actual:** bloquea el cambio si la línea ya fue recibida, pero **no revisa** si ya tiene `DistribucionCosto`.
- **Problema:** si un costo adicional se repartió sobre una línea `Mercaderia` y luego se reclasifica a `Gasto` o `Suministro`, la distribución queda huérfana y el `costo_ajustado` del producto incluye un costo que ya no le corresponde (queda desactualizado el costo del producto y el valor del inventario; el `Compra.total` no cambia porque no incluye costos adicionales).
- **Solución:** si la compra tiene costos adicionales ya distribuidos, **bloquear** el cambio hacia o desde `Mercaderia` (mensaje: «Hay costos adicionales repartidos: elimine o recalcule la distribución») o recalcular automáticamente con `usp_DistribucionCosto_Calcular`. Además validar que la compra no esté `Anulada` y dejar historial (`CMP-03`).
- **Aceptación:** reclasificar una línea con distribución falla (o recalcula) y `costo_ajustado` queda coherente con las distribuciones existentes.

**CMP-02 · P2 · Validación de importes, fechas y cantidades**
- **Dónde:** `usp_Compra_Registrar` (1316), `usp_Gasto_Registrar` (1689).
- **Actual:** rechazan costo `< 0`, importe `<= 0` y cantidades inválidas, pero aceptan: costo unitario 0; compra con `total = 0`; fecha de hace años o futura; `documento_ref` vacío (la columna es `NOT NULL`, pero `''` pasa); gastos de importe absurdo; en `usp_Gasto_Registrar` el proveedor se valida solo por existencia, no por estado `Habilitado`.
- **Solución:** parámetros nuevos `COMPRA_DIAS_FECHA_MAX` (p. ej. 60 días hacia atrás y 0 hacia adelante) y `GASTO_IMPORTE_MAX`; rechazar `costo_unitario <= 0` (o permitir 0 solo con un parámetro y justificación); `NULLIF(LTRIM(RTRIM(@documento_ref)),'')`; `total > 0`; proveedor habilitado en gastos.
- **Aceptación:** cada caso falla con 50001 y mensaje claro.

**CMP-03 · P2 · Clasificación y distribución sin historial**
- **Dónde:** `usp_DetalleCompra_ClasificarDestino` (1368), `usp_DistribucionCosto_Calcular` (1472).
- **Actual:** ninguna deja historial (las demás operaciones de compras sí).
- **Solución:** `usp_Historial_Registrar` con id de línea/costo, destino anterior y nuevo, criterio de reparto.

**CMP-04 · P2 · Asiento contable fuera de la transacción (NO cambiar el diseño)**
- **Dónde:** `usp_Compra_Registrar`, `usp_PagoProveedor_Registrar`, `usp_CostoAdicional_Registrar`, `usp_Gasto_Registrar`, `usp_Recepcion_Confirmar` y `usp_Asiento_ContabilizarAuto` (2790).
- **Actual:** la operación se confirma y **después** se llama a `usp_Asiento_ContabilizarAuto`, que captura cualquier error, lo deja en historial, y la operación queda en `vw_OperacionesSinAsiento` para que `usp_Asiento_GenerarPendientes` la reintente; el cierre de periodo se bloquea mientras haya pendientes.
- **Por qué NO meter el asiento en la misma transacción:** es una decisión de diseño (la venta o compra no debe bloquearse por un problema contable), y `usp_Asiento_ContabilizarAuto` ni siquiera actúa si ya hay una transacción abierta (`IF @@TRANCOUNT > 0 RETURN`). Moverlo rompería el flujo.
- **Lo que sí falta:** programar `usp_Asiento_GenerarPendientes` (`TRV-04`), una pantalla/alerta «Operaciones sin contabilizar» (lee `vw_OperacionesSinAsiento`) y que los reportes financieros avisen cuando hay pendientes.
- **Aceptación:** provocar un fallo contable (modelo inactivo) deja la compra grabada, una fila en historial y la operación en la vista; al corregir y ejecutar `GenerarPendientes`, el asiento se crea.

**CMP-05 · P1 · Devolución a proveedor: el lote debe pertenecer a la compra**
- **Dónde:** `usp_DevolucionProveedor_Registrar` (1627).
- **Actual:** valida que el lote exista y que el producto esté en la compra (`LEFT JOIN DetalleCompra … id_producto = l.id_producto`), pero no que el lote provenga de **esa** compra.
- **Problema:** si el mismo producto se compró en dos compras, se puede devolver un lote de la compra A imputándolo a la B; el stock baja del lote A, pero la nota de crédito descuenta de B.
- **Solución:** verificar el origen con `Lote.id_detalle_recepcion → DetalleRecepcion → Recepcion.id_compra = @id_compra` (la columna `Lote.id_detalle_recepcion` ya existe). Si el lote no viene de esa compra: `THROW 50001, N'El lote no pertenece a la compra indicada.', 1;`.
- **Aceptación:** devolver un lote de la compra A contra la compra B falla.

**CMP-06 · P2 · Devolución a proveedor: cantidad no limitada a lo comprado**
- **Dónde:** `usp_DevolucionProveedor_Registrar` (1627).
- **Problema:** la cantidad devuelta solo se limita por el stock del lote, no por lo que esa compra suministró ni por devoluciones anteriores.
- **Solución:** `cantidad + devuelto_antes ≤ cantidad recibida del lote en esa compra`.

**CMP-07 · P1 · Fecha de vencimiento de pago en la compra**
- **Dónde:** tabla `Compra` (tiene `condicion_pago`, no tiene vencimiento), `usp_Compra_Registrar` (1316).
- **Problema:** no se puede saber qué compras a crédito están vencidas ni hacer una antigüedad de saldos por pagar.
- **Solución:** `ALTER TABLE Compra ADD fecha_vencimiento DATE NULL`; `usp_Compra_Registrar` recibe `@dias_credito INT = NULL` al final (si es NULL, usa `Proveedor.dias_credito`, ver `PRC-09`) y calcula el vencimiento para compras a crédito.
- **Coordinación:** habilita el reporte de antigüedad de saldos por pagar (`REP-09`).

**CMP-08 · P2 · Anulación de compra inexistente**
- **Actual:** `Compra.estado` admite `Anulada` pero no hay procedimiento que la anule.
- **Solución:** `usp_Compra_Anular @id_compra, @motivo, @id_usuario`: solo si no tiene recepciones confirmadas ni pagos; revierte el asiento (`usp_Asiento_Revertir`), deja historial. Si ya hay recepciones o pagos, la salida es la devolución a proveedor.
- **Coordinación:** Contabilidad (adry-g1).

**CMP-09 · P2 · Compra y recepción con presentaciones**
- **Solución:** ver `TRV-07`: la compra y la recepción se registran en la presentación comprada y se convierten a unidad base al crear el lote; el costo unitario por unidad base = `costo_ajustado / factor`.

**CMP-10 · P3 · Consultas que faltan**
`usp_Recepcion_Consultar`, `usp_Gasto_Consultar`, `usp_PagoProveedor_Consultar` (`TRV-09`).

**CMP-11 · P2 · Solicitud de compra (pedidos)**
- **Dónde:** menú `compras/solicitud` del frontend; no existe en la base de datos.
- **Solución (decisión de negocio):** tablas `SolicitudCompra(id_solicitud, fecha, id_usuario, estado ['Pendiente','Aprobada','Rechazada','Convertida'], observacion)` y `DetalleSolicitudCompra(id_detalle, id_solicitud, id_producto, cantidad)`; procedimientos `usp_SolicitudCompra_Registrar/Aprobar/Rechazar/Listar` y conversión a compra (`usp_Compra_Registrar` con el detalle de la solicitud). Puede alimentarse de los productos bajo `stock_minimo`.

### 6.6 Inventario, lotes y vencimientos — responsable: JustaRivera

**INV-01 · P1 · El procedimiento auxiliar permite saltarse la aprobación de ajustes**
- **Dónde:** `usp_MovimientoInventario_Registrar` (≈1250; la comprobación está en ≈1264).
- **Actual:** para `AjusteEntrada`/`AjusteSalida` solo verifica que `@aprobado_por` no sea NULL. La validación estricta del permiso está únicamente en el envoltorio `usp_Inventario_Ajustar`.
- **Problema:** quien tenga `INVENTARIO_AJUSTAR` y pueda ejecutar el auxiliar directamente se pone a sí mismo como `@aprobado_por` y vacía un lote sin aprobación. El script 08 sí le niega `EXECUTE` al rol de la aplicación sobre este procedimiento, pero **aún no se ha aplicado**: hasta entonces el riesgo está abierto, y aunque se aplique conviene la validación interna.
- **Solución:** (1) en el auxiliar, verificar `fn_TienePermiso(@aprobado_por, 'INVENTARIO_AJUSTE_APROBAR') = 1` y, si existe, rechazar `@aprobado_por = @id_usuario` salvo parámetro; (2) además la guardia `@@NESTLEVEL` de `TRV-02`.
- **Aceptación:** llamar al auxiliar con un aprobador sin permiso falla con 50003; directo desde el cliente también falla.

**INV-02 · P1 · Un mismo usuario ejecuta y aprueba su propio ajuste**
- **Dónde:** `usp_Inventario_Ajustar` (1806).
- **Actual:** valida `INVENTARIO_AJUSTAR` en quien ejecuta y `INVENTARIO_AJUSTE_APROBAR` en el aprobador, pero **no compara ambos ids**. `Administradora` tiene los dos permisos.
- **Problema:** se pierde la separación de funciones; el historial dirá «aprobado por Administradora» aunque sea la misma persona.
- **Solución:** rechazar si `@id_usuario = @id_aprobador`, salvo que el parámetro nuevo `INVENTARIO_PERMITE_AUTOAPROBACION` = 1; en ese caso exigir motivo y registrar en historial «autoaprobado».
- **Decisión de negocio pendiente:** en una farmacia familiar con una sola administradora, la regla estricta bloquearía los ajustes. Definir el valor por defecto con la administración (ver sección 8).
- **Aceptación:** con el parámetro en 0, la administradora no puede aprobar su propio ajuste; en 1, sí, y el historial lo marca.

**INV-03 · P1 · `usp_Lote_Listar` cuenta como «disponible» lo que no se puede vender**
- **Dónde:** `usp_Lote_Listar` (1737).
- **Actual:** `disponible = cantidad - cantidad_reservada` para **todos** los lotes, sin mirar estado ni vencimiento.
- **Problema:** un lote `Vencido` con 50 unidades muestra `disponible = 50`; contradice a `usp_Inventario_ConsultarExistencias`, que sí excluye `Bloqueado` y `Vencido`.
- **Solución:** `disponible = CASE WHEN estado = 'Disponible' AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) THEN cantidad - cantidad_reservada ELSE 0 END` y una columna final `stock_no_vendible = CASE WHEN estado IN ('Bloqueado','Vencido') OR fecha_vencimiento < CAST(SYSDATETIME() AS DATE) THEN cantidad ELSE 0 END` (igual criterio que `usp_Inventario_ConsultarExistencias`; las unidades reservadas de un lote vendible no cuentan como no vendibles).
- **Aceptación:** lote vencido con 50 unidades → `disponible = 0`, `stock_no_vendible = 50`; coincide con `usp_Inventario_ConsultarExistencias`.

**INV-04 · P1 · Desbloquear un lote sin motivo ni historial**
- **Dónde:** `usp_Lote_Desbloquear` (1756) frente a `usp_Lote_Bloquear` (1746).
- **Actual:** recibe solo `@id_lote` y `@id_usuario`, actualiza el estado y termina.
- **Problema:** un lote bloqueado por sospecha de calidad vuelve al stock vendible sin dejar huella.
- **Solución:** parámetro `@motivo` obligatorio (opcional al final para no romper firma, pero rechazado si es vacío), y `usp_Historial_Registrar` con el id del lote, estado anterior/nuevo, cantidad y motivo (formato de `TRV-03`).
- **Aceptación:** desbloquear sin motivo falla; con motivo deja una fila de historial con el id del lote.

**INV-05 · P1 · `usp_Lote_MarcarVencidos` deja reservas atrapadas y no deja rastro**
- **Dónde:** `usp_Lote_MarcarVencidos` (1786).
- **Actual:** un único `UPDATE` marca `Vencido` los lotes cuya fecha pasó; no toca `cantidad_reservada`, no registra nada, no recibe usuario.
- **Problema:** las unidades reservadas por ventas pendientes quedan atrapadas como reserva «fantasma» hasta que alguien venda o cancele; no hay constancia de qué lote cambió ni cuándo.
- **Solución:** en una sola transacción: marcar `Vencido`; para esos lotes poner `cantidad_reservada = 0`; anular las ventas `Pendiente` afectadas **que no tengan cobros** (las que sí tienen cobros solo se avisan en historial); registrar en `HistorialActividad` una fila por lote (id, cantidad, estado anterior, reservas liberadas) y una fila resumen del lote de proceso, con el usuario de sistema (`TRV-04`).
- **Aceptación:** lote con 5 unidades reservadas y fecha vencida → tras el proceso: estado `Vencido`, `cantidad_reservada = 0`, venta pendiente anulada, historial por lote.

**INV-06 · P1 · Costo por lote** — ver `TRV-06`.

**INV-07 · P2 · Mermas y ajustes sin asiento contable**
- **Dónde:** `usp_Inventario_Ajustar`, `usp_Lote_MarcarVencidos`, `usp_Lote_Bloquear`.
- **Problema:** las pérdidas por merma, ajuste o vencimiento no se contabilizan.
- **Solución:** ver `CON-01` (cuenta «Pérdida por merma o vencimiento» y modelo de asiento).

**INV-08 · P3 · Liquidación por vencimiento**
Descuento automático a lotes próximos a vencer (usa `usp_Inventario_AlertasVencimiento` y FEFO): ver `PRO-11`.

### 6.7 Ventas y crédito — responsable: Jhonkendal

**VTA-01 · P2 · Revertir un cobro borra el cobro y solo deja historial**
- **Dónde:** `usp_Cobro_Revertir` (2041).
- **Actual:** solo funciona en ventas `Pendiente`; ejecuta `DELETE dbo.Cobro` y deja una línea de historial.
- **Problema:** no queda registro estructurado de la devolución del dinero (monto, medio, referencia, quién, cuándo, por qué).
- **Solución (la menos invasiva):** tabla `CobroRevertido(id_cobro_revertido, id_cobro, id_venta, id_medio, monto, referencia, fecha_cobro, fecha_reversion, motivo, id_usuario)` y copiar la fila antes del `DELETE`. No cambiar los demás procedimientos que suman cobros.
- **Aceptación:** revertir un cobro deja una fila en `CobroRevertido` y el historial.

**VTA-02 · P1 · Devoluciones: «Cambio» y «Nota de crédito» solo quedan anotados**
- **Dónde:** `usp_DevolucionVenta_Registrar` (2142).
- **Actual:** reintegra solo en efectivo (exige caja abierta); si la venta tiene deuda, primero rebaja la deuda; «Cambio» y «NotaCredito» solo guardan el `tipo_efecto`: no generan venta nueva ni saldo a favor, y no existe saldo a favor de clientes.
- **Solución:** tabla `SaldoFavorCliente(id, id_cliente, id_devolucion, monto, saldo, estado, fecha)`; `NotaCredito` crea saldo a favor (requiere cliente identificado) y `usp_Cobro_Registrar` acepta un medio de pago de tipo `SaldoFavor` que lo consume. «Cambio» = devolución + nueva venta (definir si es un solo flujo en pantalla).
- **Aceptación:** devolución con `NotaCredito` crea saldo a favor y se puede usar en una venta posterior hasta agotarlo.
- **Coordinación:** Contabilidad (`VTA-03`), Caja.

**VTA-03 · P1 · La devolución de venta no genera asiento contable**
- **Dónde:** `usp_DevolucionVenta_Registrar` (2142); `CK_Asiento_origen` (≈166) y `CK_Modelo_tipo` (≈125) no incluyen `DevolucionVenta`.
- **Problema:** los reportes financieros no reflejan la devolución.
- **Solución:** ver `CON-01`: agregar el tipo `DevolucionVenta` a los dos `CHECK`, a `usp_Asiento_Construir`/`usp_Asiento_GenerarInterno`, a `vw_OperacionesSinAsiento`, y sembrar su modelo (revierte ingreso e IVA si aplica y reposición de inventario y costo).
- **Coordinación:** adry-g1.

**VTA-04 · P2 · Corrección de errores después de cerrar la caja**
- **Dónde:** `usp_Venta_Anular` (2109).
- **Actual:** anula solo ventas `Confirmada` cuya caja siga **abierta**; si la caja cerró, rechaza y pide una devolución; tampoco anula si hay devoluciones o cobros de crédito posteriores.
- **Decisión pendiente:** definir el flujo oficial para errores detectados tras el cierre (devolución total + ajuste) y qué opciones muestra o bloquea la pantalla web (desactivar «Anular» cuando la caja cerró y ofrecer «Devolver»).
- **Nota adicional:** `usp_Venta_Anular` hace `DELETE dbo.CuentaPorCobrar` de la venta; la trazabilidad queda solo en el asiento revertido y el historial. Considerar marcarla `Anulada` en lugar de borrarla (P3).

**VTA-05 · P1 · Costo en el detalle de venta** — ver `TRV-06`.

**VTA-06 · P1 · Detalle de venta con presentación** — ver `TRV-07` (`DetalleVenta` guarda presentación, cantidad en presentación y cantidad en unidad base).

**VTA-07 · P1 · Crédito: mora, concurrencia y plazo por cliente**
- Ver `PRC-03` (mora), `PRC-08` (bloqueo de cliente) y `PRC-09` (`Cliente.dias_credito` en lugar del parámetro global).

**VTA-08 · P1 · Facturación**
- Ver `TRV-08`: decisión previa; después `Venta` recibe número y datos de la factura.

**VTA-09 · P2 · Pantalla «Listar ventas»**
- Usa `usp_Venta_Consultar` y `usp_Venta_ObtenerComprobante` (3 recordsets). Agregar paginación (`TRV-10`).

### 6.8 Promociones y descuentos — responsable: JavierCaceres43

**PRO-01 · P1 · El tope de descuento se salta con «Monto»**
- **Dónde:** `usp_Promocion_Registrar` (2274), `usp_Promocion_ConfigurarDescuento` (2295), `fn_PromocionVigente` (1846).
- **Actual:** el máximo `DESCUENTO_PROMO_MAX_PORC` (50) solo se valida cuando `tipo_descuento = 'Porcentaje'`. La función solo recorta el monto al precio del producto.
- **Problema:** una promoción de Bs 90 sobre un producto de Bs 100 es un 90 % de descuento y pasa.
- **Solución:** (1) en `usp_Promocion_AsignarProductos` y `usp_Promocion_ConfigurarDescuento`, para promociones de monto, calcular el porcentaje efectivo por producto (`valor / precio_venta * 100`) y rechazar si supera el máximo; (2) en `fn_PromocionVigente`, como red de seguridad, limitar el descuento unitario a `precio * max / 100`.
- **Aceptación:** asignar a un producto de Bs 100 una promoción de Bs 90 falla con 50001; la función nunca devuelve un descuento mayor al máximo.

**PRO-02 · P1 · Nada impide vender por debajo del costo**
- **Dónde:** `usp_Promocion_AsignarProductos` (2311), `usp_Promocion_ConfigurarDescuento` (2295), `fn_PromocionVigente`.
- **Actual:** el sistema tiene `MARGEN_MINIMO_PORC` y `Producto.precio_costo` (y, con `TRV-06`, costo por lote), pero las promociones no los usan.
- **Solución:** al asignar productos y al configurar el descuento, devolver una lista de **advertencias** (productos cuyo precio final queda bajo `costo × (1 + margen/100)`) y, con el parámetro `PROMO_PERMITE_BAJO_COSTO` = 0, rechazar los que quedan bajo el costo. Como red de seguridad, la función no aplica un descuento que deje el precio por debajo del costo.
- **Aceptación:** una promoción que deja un producto bajo costo se rechaza (o advierte, según el parámetro).

**PRO-03 · P1 · Se pueden editar promociones de campañas terminadas**
- **Dónde:** `usp_Promocion_ConfigurarDescuento` (2295), `usp_Promocion_AsignarProductos` (2311), `usp_Promocion_Modificar`, `usp_Promocion_Desactivar` (2327).
- **Actual:** no revisan el estado de la campaña.
- **Problema:** se puede cambiar el valor de una promoción **finalizada** o desactivada, y el historial y los reportes mostrarían un valor distinto al que realmente se aplicó; en una campaña **vigente** los cambios aplican de inmediato sin control.
- **Solución:** permitir cambios solo si la campaña está `Pendiente` o `Vigente`; en `Vigente`, dejar historial obligatorio con valor anterior y nuevo.
- **Aceptación:** editar una promoción de una campaña `Finalizada` falla con 50001.

**PRO-04 · P1 · Historial incompleto y con referencia equivocada**
- **Dónde:** `usp_Campana_Finalizar` (2264) y `usp_Promocion_Desactivar` (2327) pasan el motivo como referencia (`TRV-03`); `usp_Campana_Registrar`, `usp_Promocion_Registrar`, `usp_Promocion_Modificar`, `usp_Promocion_ConfigurarDescuento` y `usp_Promocion_AsignarProductos` **no** dejan historial.
- **Solución:** historial en todas, con el id; en `ConfigurarDescuento`, valor anterior y nuevo.

**PRO-05 · P1 · El inicio y fin de campañas depende de un proceso no programado**
- **Dónde:** `usp_Promocion_ActualizarVigencia` (≈2340).
- **Problema:** si no corre, una campaña `Pendiente` cuya fecha llegó **no empieza sola** (salvo activación manual). Afecta los precios cobrados.
- **Solución:** `TRV-04` (job nocturno). Además, `fn_PromocionVigente` ya exige `c.estado = 'Vigente'` y fechas dentro del rango.

**PRO-06 · P2 · El reporte de descuentos no dice si valió la pena**
- **Dónde:** `usp_Promocion_ReporteDescuentos` (2377).
- **Actual:** suma el descuento entregado, agrupando por **nombre** de promoción y de producto (mismo problema de `REP-01`).
- **Solución:** agrupar por `id_promocion` e `id_producto`; con `TRV-06`, mostrar costo y margen; agregar el comparativo contra un periodo anterior de igual duración (unidades y ventas netas).

**PRO-07 · P2 · No se puede editar una campaña**
- **Solución:** `usp_Campana_Modificar @id_campana, @nombre, @tipo, @fecha_inicio, @fecha_fin, @id_usuario` solo para campañas `Pendiente` o `Vigente` (en `Vigente`, solo extender `fecha_fin`), con las validaciones de fechas y el historial.

**PRO-08 · P3 · Tipo de campaña libre**
- **Dónde:** `Campana.tipo NVARCHAR(40)`. **Solución:** catálogo (`CHECK` o tabla `TipoCampana`).

**PRO-09 · P3 · Desempate no definido**
- **Dónde:** `fn_PromocionVigente`, `ORDER BY … DESC`. **Solución:** agregar `, pr.id_promocion` al `ORDER BY` para un resultado determinista.

**PRO-10 · P3 · Permisos de `usp_Promocion_Listar` mezclados**
- **Solución:** separar la lectura pública (vigentes, para el punto de venta) de la gestión (todas).

**PRO-11 · P2 · Funcionalidades nuevas de promociones**
- **Alcance por categoría o marca:** tabla `PromocionAlcance(id_promocion, tipo ['Producto','Categoria','Marca'], id_referencia, excluido)`; `fn_PromocionVigente` resuelve el producto por cualquiera de sus alcances.
- **Liquidación por vencimiento:** descuento automático según `fecha_vencimiento` del lote (usa FEFO); requiere que la función conozca el lote.
- **Por presentación** (`TRV-07`): decidir si el descuento aplica a caja, blíster o tableta.
- **Límites:** unidades máximas por venta, por cliente o por stock de la campaña.
- **Otros:** 2x1, combos, escalas por cantidad, por medio de pago (p. ej. QR), por horario o día, cupones, puntos de fidelidad.
- **Restricciones legales:** poder excluir productos controlados o con receta (`es_controlado`, `requiere_receta`, `CAT-02`); **confirmar con un responsable si hay restricciones para promocionar ciertos medicamentos.**
- **Simulación:** vista previa del margen resultante antes de activar la campaña.

### 6.9 Caja y tesorería — responsable: adry-g1

> **Estado:** este módulo **no fue analizado en detalle** por su responsable. Lo siguiente es lo verificado en el código y lo señalado desde Contabilidad. **Completar el análisis antes de implementar.**

**CAJ-01 · P1 · Falta listar y administrar cajas**
- **Dónde:** `usp_Caja_Registrar` (2410) es el único procedimiento de `Caja`.
- **Problema:** `usp_SesionCaja_Abrir` pide `@id_caja`, pero no hay forma de listar las cajas para elegir ni de deshabilitarlas. Además `usp_Caja_Registrar` exige el permiso `PARAMETROS_GESTIONAR`.
- **Solución:** `usp_Caja_Listar`, `usp_Caja_Deshabilitar` y revisar el permiso de registro.

**CAJ-02 · P2 · La diferencia de caja solo queda en historial**
- **Dónde:** `usp_SesionCaja_Cerrar` (2449).
- **Actual:** calcula la diferencia contra `fn_SaldoEsperadoCaja`, la guarda en `SesionCaja.diferencia`, exige explicación y la deja en historial. No genera asiento.
- **Solución:** `CON-01` (cuenta «Diferencias de caja» y modelo de asiento).

**CAJ-03 · P2 · Movimientos manuales sin asiento ni historial**
- **Dónde:** `usp_MovimientoCaja_Registrar` (2435).
- **Actual:** registra ingresos y egresos manuales (limita el egreso al efectivo disponible) sin historial y sin asiento.
- **Solución:** historial y modelo de asiento (`CON-01`).

**CAJ-04 · P2 · Medios de pago y cuentas bancarias incompletos**
- **Dónde:** `usp_MedioPago_*` (Registrar, Habilitar, Listar), `usp_CuentaBancaria_*` (Registrar, Listar).
- **Falta:** `usp_MedioPago_Modificar` (nombre, cuenta contable), `usp_CuentaBancaria_Modificar` e inactivar (el campo `estado` existe, no hay procedimiento).

**CAJ-05 · P2 · Depósitos de caja a banco y transferencias entre cuentas**
- **Falta:** tabla `MovimientoBancario` y procedimientos de depósito y transferencia, con su asiento.

**CAJ-06 · P3 · Conciliación bancaria y tipo de cambio**
- `CuentaBancaria.moneda` admite `BOB` y `USD`, pero no hay tabla de tipo de cambio ni diferencia cambiaria. Conciliación bancaria contra extracto.

### 6.10 Contabilidad — responsable: adry-g1

**CON-01 · P1 · Operaciones que no generan asiento**
- **Dónde:** `CK_Asiento_origen` (script 01, ≈166) permite solo `Venta, Compra, PagoProveedor, Gasto, CobroCredito, Depreciacion, Reversion, Ajuste, CostoTercero, CostoPropio`; `CK_Modelo_tipo` (≈125); `usp_Asiento_Construir` (2665); `usp_Asiento_GenerarInterno` (2707); `vw_OperacionesSinAsiento`.
- **Actual:** no tienen asiento: devolución de venta, devolución a proveedor, ajustes de inventario, lotes vencidos y mermas, diferencia de caja, movimientos manuales de caja, baja de activo fijo, cuentas incobrables y anulación de compra.
- **Solución (por cada tipo):** (1) agregar el tipo al `CHECK` de `Asiento` y de `ModeloContable`; (2) sembrar el modelo con sus cuentas; (3) agregar las bases de cálculo a `usp_Asiento_GenerarInterno`; (4) agregar el tipo a `vw_OperacionesSinAsiento`; (5) llamar a `usp_Asiento_ContabilizarAuto` desde el procedimiento operativo después de confirmar. Cuentas nuevas necesarias: Pérdida por merma o vencimiento, Diferencias de caja, Devoluciones sobre ventas, Previsión de incobrables, y las de impuestos tras `TRV-08`.
- **Aceptación:** cada operación confirmada produce su asiento balanceado, o queda en la vista de pendientes si el modelo falta.
- **Coordinación:** Ventas, Compras, Inventario, Caja.

**CON-02 · P1 · El costo de ventas no usa el costo real** — ver `TRV-06` (`usp_Asiento_GenerarInterno` ≈2719).

**CON-03 · P1 · `usp_Asiento_GenerarInterno` no valida permisos**
- **Dónde:** `usp_Asiento_GenerarInterno` (2707); el comentario dice que se restringe en el script 08, que **sí existe pero no se ha aplicado** (niega `EXECUTE` sobre este procedimiento al rol de la aplicación).
- **Solución:** `TRV-01` y `TRV-02`.

**CON-04 · P1 · Reversión de asientos**
- **Dónde:** `usp_Asiento_Revertir` (2847).
- **Actual:** usa la fecha de **hoy** y valida solo el periodo del mes actual; no toca `ActivoFijo.depreciacion_acumulada` si el asiento era de depreciación; no bloquea ni marca la operación de origen.
- **Problemas:** (1) un asiento de un periodo cerrado se revierte en otro periodo sin rastro claro; (2) revertir una depreciación deja los activos desactualizados (el libro y el activo dicen cosas distintas); (3) se puede revertir el asiento de una compra o pago y la operación origen sigue «normal» (y `usp_Asiento_Construir` rechaza regenerarla por «ya contabilizada»).
- **Solución:** (1) la reversión debe registrar la fecha original y, si el periodo original está cerrado, exigir permiso de reapertura o un asiento de ajuste en el periodo vigente con referencia explícita; (2) si `tipo_origen = 'Depreciacion'`, devolver las cuotas a cada activo (requiere `CON-08`); (3) marcar la operación origen como revertida o impedir su edición/reproceso.
- **Aceptación:** revertir una depreciación restaura `depreciacion_acumulada` de cada activo.

**CON-05 · P1 · Mayor y balance de comprobación sin saldo inicial** — ver `REP-02` y `REP-03` (`usp_Reporte_Mayor` 2963, `usp_Reporte_BalanceComprobacion` 2975).

**CON-06 · P2 · Numeración legal de asientos**
- **Actual:** solo `id_asiento` autoincremental. **Solución:** `Asiento.numero` correlativo por tipo y periodo, único, asignado al contabilizar bajo bloqueo; el libro diario lo muestra.

**CON-07 · P2 · Separación de funciones contables**
- **Actual:** ya existen permisos separados (`CONTABILIDAD_GESTIONAR`, `PERIODOS_GESTIONAR`), pero el rol `Responsable contable` los agrupa; `usp_Asiento_Revertir` admite `CONTABILIDAD_GESTIONAR` o `VENTAS_ANULAR`. No hay aprobación de asientos.
- **Solución:** permiso `CONTABILIDAD_APROBAR` y estados `Borrador → Aprobado → Contabilizado` para los asientos manuales (`usp_Asiento_RegistrarAjuste`); matriz rol-permiso en `SEG-05`.

**CON-08 · P2 · Depreciación: detalle por activo y primer mes**
- **Dónde:** `usp_ActivoFijo_CalcularDepreciacion` (2915).
- **Actual:** genera un único asiento por mes y suma la cuota de todos los activos; incluye el mes completo en el mes de adquisición (`fecha_adquisicion <= fin de mes`); no existe detalle por activo.
- **Solución:** tabla `DepreciacionActivo(id, id_activo, anio, mes, cuota, id_asiento)`; permitir auditar y revertir por activo; opcionalmente cuota proporcional el primer mes. Habilita `CON-04` (2).

**CON-09 · P2 · Cierre de periodo**
- **Dónde:** `usp_PeriodoContable_Cerrar` (2637).
- **Actual:** solo bloquea si hay operaciones sin asiento.
- **Solución:** además verificar que la depreciación del mes esté calculada y que el debe y el haber del periodo cuadren.

**CON-10 · P2 · Plan de cuentas y gestión de cuentas**
- **Actual:** 13 cuentas de ejemplo (Caja, Bancos, Cuentas por cobrar, Inventario, Activos fijos, Depreciación acumulada, Cuentas por pagar, Capital, Ventas, entre otras). Procedimientos: Registrar, Bloquear y Listar.
- **Falta (cuentas):** capital social, utilidades acumuladas, resultado de la gestión; IVA, IT y retenciones por pagar; sueldos, alquileres, servicios básicos; pérdida por merma, diferencias de caja, devoluciones sobre ventas; previsión de incobrables y descuentos.
- **Falta (procedimientos):** modificar nombre y tipo, desbloquear, jerarquía (cuenta padre y nivel), marcar si es imputable o de grupo, y validar que no se cambie el tipo o la naturaleza si ya tiene movimientos.

**CON-11 · P2 · Periodos y cierre de gestión**
- **Actual:** solo los periodos 2026 se siembran, **pero** `usp_Asiento_Construir` y `usp_Asiento_Revertir` crean el periodo (como `Abierto`) si no existe.
- **Falta:** cierre de gestión (traspaso de resultados a patrimonio), asiento de apertura y creación explícita de los 12 periodos de una gestión nueva (opcional).

**CON-12 · P3 · Modelos contables**
- **Actual:** Configurar (crea versión), Activar, Listar. **Falta:** desactivar/descartar un borrador, clonar una versión para editarla, simular el asiento antes de activar; asientos con más de un modelo por operación o modelos condicionales (contado/crédito).

**CON-13 · P3 · Activos fijos**
- **Actual:** Registrar, Calcular depreciación, Dar de baja, Listar. `usp_ActivoFijo_DarDeBaja` (2935) **solo cambia el estado**.
- **Falta:** dar de baja con asiento (costo, depreciación acumulada, pérdida o ganancia), modificar datos, valor residual, categoría, otros métodos de depreciación (hoy solo línea recta), revalorización y venta de activo.

**CON-14 · P2 · Estados financieros e impuestos**
- **Falta:** Balance General, Estado de Resultados, Flujo de Efectivo, Estado de cambios en el patrimonio, comparativos entre periodos, presupuesto vs real, centros de costo, auxiliares y antigüedad de saldos. En lo impositivo (a confirmar con el contador): IVA débito y crédito fiscal, IT, retenciones, libros de compras y ventas, relación con la facturación electrónica.

**CON-15 · P3 · Otras funcionalidades**
Tipo de cambio y diferencia cambiaria; anticipos de clientes y a proveedores; notas de crédito y débito como documentos contables; descuentos por pronto pago; cuentas contables por categoría de producto (hoy toda venta va a una sola cuenta); reapertura controlada de periodo con registro de qué se modificó; bitácora contable con valor anterior y nuevo; exportación a PDF/Excel e impresión del libro diario numerado.

### 6.11 Reportes operativos — responsable: JavierCaceres43

**REP-01 · P1 · Los reportes agrupan por nombre y no por id**
- **Dónde:** `usp_Reporte_Ventas` (2989), `usp_Reporte_Compras` (3004), `usp_Reporte_Inventario` (3016). `usp_Promocion_ReporteDescuentos` ya se corrigió en promociones (migración 043, PRO-06).
- **Actual:** `GROUP BY p.nombre`. En `Producto` lo irrepetible es **nombre + marca + presentación**.
- **Problema:** dos productos con el mismo nombre y distinta presentación se suman como uno solo.
- **Solución:** agrupar por `id_producto` y devolver nombre, marca y presentación.
- **Aceptación:** dos productos «Paracetamol 500 mg» (caja y blíster) aparecen en filas separadas.

**REP-02 · P1 · El Mayor no trae saldo inicial**
- **Dónde:** `usp_Reporte_Mayor` (2963).
- **Actual:** el saldo acumulado empieza en 0 en `@desde`.
- **Solución:** primera fila «Saldo anterior» = suma de movimientos anteriores a `@desde` (con la naturaleza de la cuenta), y acumular desde ahí.
- **Aceptación:** consultar el mismo rango dentro de un mes con movimientos anteriores da el mismo saldo final que consultar desde el inicio.

**REP-03 · P1 · El balance de comprobación no verifica que cuadre**
- **Dónde:** `usp_Reporte_BalanceComprobacion` (2975).
- **Actual:** no devuelve fila de totales ni indicador de cuadre; solo cuentas con movimiento en el rango; no acumula desde el inicio.
- **Solución:** fila de totales (debe y haber), indicador `cuadra BIT`, opción de saldos acumulados desde el inicio de la gestión y de incluir cuentas sin movimiento.

**REP-04 · P2 · «Por medio de pago» de ventas es inconsistente**
- **Dónde:** `usp_Reporte_Ventas` (3.er resultado).
- **Actual:** usa `v.estado <> 'Anulada'` (incluye cobros de ventas aún `Pendiente`) y mezcla cobros del día con cobros posteriores de crédito (`posterior = 1`); no cuadra con las ventas por día.
- **Solución:** filtrar `v.estado = 'Confirmada'` y separar o etiquetar los cobros posteriores.

**REP-05 · P2 · Las devoluciones de venta no se descuentan**
- **Dónde:** `usp_Reporte_Ventas`. **Solución:** restar `DevolucionVenta`/`DetalleDevVenta` (por producto y por día) para mostrar ventas netas.

**REP-06 · P1 · Valorización de inventario** — ver `TRV-06` (`usp_Reporte_Inventario` 3016): valorizar con el costo del lote, separar vencidos y bloqueados, mostrar reservado.

**REP-07 · P2 · Reporte de compras**
- **Dónde:** `usp_Reporte_Compras` (3004). **Problema:** no considera devoluciones a proveedor, filtra por fecha de factura (no de recepción) e incluye compras aún no recibidas. **Solución:** descontar devoluciones y permitir elegir la fecha base (factura o recepción) y el estado.

**REP-08 · P2 · Contrato de resultados múltiples**
- **Problema:** cada reporte devuelve varios `SELECT` y no está documentado. **Solución:** el backend los devuelve con nombre (`{ porDia, porProducto, porMedioPago }`) y este documento/anexo los describe.

**REP-09 · P2 · Reportes que faltan**
- **Antigüedad de saldos por cobrar** (viable hoy: `CuentaPorCobrar` tiene saldo y vencimiento).
- **Antigüedad de saldos por pagar** (requiere `CMP-07`).
- **Utilidad y margen por producto** (requiere `TRV-06`).
- Ventas por vendedor, por cliente y por categoría.
- Cierres de caja y diferencias por sesión (`SesionCaja.diferencia`).
- Gastos por periodo.
- Estados financieros y comparativos (`CON-14`, responsable adry-g1).
- Exportación a Excel y PDF (la resuelve la aplicación web).

---

## 7. Orden recomendado de implementación

**Idea central:** se hace primero lo que **todos los demás módulos usan**, y al final lo que solo consume datos, para no rehacer trabajo.

| Fase | Qué | Hallazgos | Quién |
|---|---|---|---|
| **0 · Decisiones** | Fraccionamiento, facturación/impuestos, controlados y recetas, crédito (¿se fía?), autoaprobación de ajustes, significado de «atributo» y «solicitud de compra» | `TRV-07`, `TRV-08`, sección 8 | Equipo + administración + contador |
| **1 · Base técnica** | Subir el SQL a `database/`, levantar SQL Server, correr 01–06 y las pruebas 07, roles de SQL (08), guardia de internos, jobs | `TRV-01`, `TRV-02`, `TRV-04`, `TRV-11` | Owner |
| **2 · Migración de esquema única** | Todos los cambios de **tablas**: presentaciones y `es_fraccionable`, datos farmacéuticos, `costo_unitario` en `Lote` y `DetalleVenta`, `Compra.fecha_vencimiento`, contacto y plazos de clientes/proveedores, `Cliente.tipo_documento`, `Parametro` con rangos, tablas nuevas (`CobroRevertido`, `SaldoFavorCliente`, `HistorialPrecio`, `DepreciacionActivo`, `PromocionAlcance`, etc.), nuevos `CHECK` de asientos, nuevos permisos | `TRV-06`, `TRV-07`, `SEG-02`, `CAT-02`, `CMP-07`, `PRC-04`, `PRC-09`, `VTA-01`, `VTA-02`, `CON-01`, `CON-08` | Owner (único con acceso), propuesta de cada responsable |
| **3 · Seguridad y backend base** | Autenticación real, permisos por usuario, helper `callProc`, middleware de errores, protección de rutas, menú por módulo | `SEG-01`…`SEG-06`, `FE-01`, `FE-02`, `FE-04`, `TRV-09` | tatuse + owner |
| **4 · Catálogo y proveedores/clientes** | Productos con presentaciones, categorías, códigos; proveedores y clientes con contacto y crédito | `CAT-*`, `PRC-*` | Owner |
| **5 · Inventario y compras** | Lotes con costo, ajustes con aprobación, vencimientos; compras en unidad base, recepción, devoluciones | `INV-*`, `CMP-*` | JustaRivera |
| **6 · Ventas y crédito** | Punto de venta con presentaciones, devoluciones con saldo a favor, crédito con mora | `VTA-*` | Jhonkendal |
| **7 · Promociones** | Reglas de tope y costo, historial, alcance por categoría | `PRO-*` | Owner |
| **8 · Caja y contabilidad** | Asientos para todas las operaciones, numeración, cierre, depreciación, plan de cuentas | `CAJ-*`, `CON-*` | adry-g1 |
| **9 · Reportes** | Corregir los 6 reportes y agregar los nuevos | `REP-*` | Owner |

**Reglas de la secuencia:** no empezar la fase N+1 de un módulo sin que su migración de la fase 2 esté aplicada; correr `07_prueba_flujo_completo.sql` sobre una base de pruebas reconstruida al cerrar cada fase; dejar para el final lo P3 (no bloquea nada).

---

## 8. Decisiones de negocio — CERRADAS (25/11/2026)

> ✅ **Estado: CERRADAS.** El owner (`@JavierCaceres43`) aprobó D-01 a D-10 y
> sus aclaraciones. La fuente de verdad es **`docs/DECISIONES_NEGOCIO.md`**.
> La tabla original se conserva abajo solo como referencia histórica.
>
> Resumen: fraccionamiento con unidad base (sin media tableta); **sin campos ni
> integración SIAT**; receta Opción A con libro físico en paralelo; crédito solo
> institucional con bloqueo por mora; promociones solo OTC con descuentos por
> parámetro; autoaprobación solo de Administradora hasta Bs 200 mediante permiso
> `AJUSTES_APROBAR` (sin rol Owner); atributos farmacológicos y solicitudes de
> compra; prohibido editar ventas cerradas; 1 sucursal con USD solo como medio de
> pago; ficha de cliente dual.

Preguntar a la administración (la dueña de la farmacia) y registrar la respuesta en este documento:

| # | Pregunta | Afecta |
|---|---|---|
| D-01 | ¿Se vende por caja, blíster, tableta, tira, frasco, ampolla suelta? ¿La tableta suelta cuesta más por unidad que la caja? ¿Se vende media tableta? ¿El stock inicial se cuenta en cajas o en unidades? | `TRV-07` |
| D-02 | ¿Cómo se factura (sistema propio o de terceros)? ¿Qué impuestos se registran y cómo? | `TRV-08`, `CON-14`, `VTA-08` |
| D-03 | ¿Qué productos requieren receta o son controlados? ¿Qué registro se lleva? | `CAT-02`, `PRO-11` |
| D-04 | ¿La farmacia vende a crédito? ¿A quiénes, con qué plazo y límite habitual? ¿Se bloquea por mora? | `PRC-01`, `PRC-03`, `PRC-09` |
| D-05 | ¿Hay promociones hoy? ¿De qué tipo (porcentaje, 2x1, por vencimiento) y quién decide cuánto descontar? | `PRO-*` |
| D-06 | ¿Una sola persona (la administradora) puede ejecutar y aprobar sus propios ajustes de inventario? | `INV-02` |
| D-07 | ¿Qué significa «Gestión atributo» en el menú? ¿Se necesitan solicitudes de compra? | `FE-03`, `CAT-02`, `CMP-11` |
| D-08 | Flujo para corregir un error detectado después de cerrar la caja | `VTA-04` |
| D-09 | ¿Cuántas cajas y sucursales hay? ¿Se maneja dólar? | `CAJ-01`, `CAJ-06` |
| D-10 | ¿Se necesita guardar datos de clientes para recetas o historial de compras? | `PRC-04`, `PRC-09` |

---

## 9. Lista de verificación antes de abrir un PR

- [ ] La rama es `feature/<modulo>-<id-hallazgo>` y viene actualizada con `main`.
- [ ] Solo toqué archivos de mi módulo (o avisé al responsable de lo demás).
- [ ] No cambié firmas de procedimientos existentes (solo parámetros opcionales al final).
- [ ] Hay una migración numerada, idempotente, y su prueba en `database/tests/`.
- [ ] El procedimiento valida permiso, usa `THROW 5000x` y deja historial con el **id** afectado.
- [ ] El backend no contiene lógica de negocio ni toma `id_usuario` del cliente.
- [ ] `npm run build` del frontend pasa.
- [ ] Los criterios de **Aceptación** del hallazgo se cumplen contra SQL Server real.
- [ ] El PR indica el ID del hallazgo y marca «Cambio de base de datos» si corresponde.
