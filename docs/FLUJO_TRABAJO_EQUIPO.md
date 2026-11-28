# Flujo de trabajo del equipo — Farmacia Maman

Este documento es la guía oficial para que cada integrante trabaje en su módulo.
Está escrito para personas **y para agentes OpenCode**: la raíz del repositorio
contiene `AGENTS.md`, que indica a OpenCode que debe leer este archivo antes de
hacer cambios.

Si algo en este documento contradice al código, gana el código (regla 10 de
`AGENTS.md`). Anótalo en el PR para corregir el documento.

---

## 1. Estado actual de la base técnica

La arquitectura React → Express → SQL Server ya está funcionando:

- Backend: `backend/src/server.js`, puerto `3000`.
- Pool de SQL Server: `backend/src/config/db.js` (autenticación SQL con `sa`).
- Cliente HTTP del frontend: `frontend/src/services/api.js`.
- **Autenticación real (PR #20):** JWT en cookie `httpOnly`, permisos desde SQL,
  cambio forzado de clave y cierre por inactividad.
- Endpoints de infraestructura:
  - `GET /api/health` (público)
  - `GET /api/health/database` (público)
  - `POST /api/auth/login` (público)
  - `GET /api/productos` (ejemplo en `catalogo`, **requiere sesión**).
- Base de datos: `FarmaciaMaman` en SQL Server local.

El proyecto **no** está terminado. Cada módulo debe implementar sus propios
endpoints y pantallas siguiendo el patrón que dejó `catalogo` como ejemplo.

> ⚠️ **La API ya no es pública**: casi todas las rutas exigen sesión. Si tu
> endpoint responde `SESSION_REQUIRED`, no es un bug: falta iniciar sesión.
> Ver la sección **10.1** para la solución rápida.

---

## 2. Dónde puede trabajar cada persona

### Backend

```
backend/src/modules/<modulo>/
├── <modulo>.routes.js
├── <modulo>.controller.js
└── <modulo>.service.js
```

Ejemplo para ventas:

```
backend/src/modules/ventas/
├── ventas.routes.js
├── ventas.controller.js
└── ventas.service.js
```

Los routers se registran **automáticamente**: `backend/src/modules/index.js`
descubre todos los archivos `<modulo>.routes.js` de cada carpeta y los monta
bajo `/api`. **Nadie necesita editar `backend/src/app.js`.**

Solo crea tu archivo:

```js
// backend/src/modules/ventas/ventas.routes.js
import { Router } from 'express';
import { listar } from './ventas.controller.js';

const router = Router();
router.get('/ventas', listar);

export default router;
```

Y quedará disponible en `GET /api/ventas`. El nombre del archivo debe coincidir
con el de la carpeta (`ventas/ventas.routes.js`, `caja/caja.routes.js`, etc.).

### Frontend

```
frontend/src/modules/<modulo>/
├── routes.jsx
├── menu.js
├── pages/
└── components/
```

Las rutas se montan automáticamente bajo `/dashboard` mediante
`frontend/src/modules/routes.js`. **No se edita `frontend/src/App.jsx`.**

Ejemplo de `routes.jsx`:

```jsx
import ListarVentas from './pages/ListarVentas.jsx'

export default [
  { path: 'ventas/listar', element: <ListarVentas /> },
]
```

La URL final es `/dashboard/ventas/listar`.

### Lo que NO se toca sin coordinación

- `frontend/src/App.jsx`
- `frontend/src/index.css`
- `frontend/src/components/Sidebar.jsx`
- `backend/src/app.js` (ya no hace falta tocarlo: los routers se registran solos)
- Carpetas `backend/src/modules/<otro-modulo>/` y
  `frontend/src/modules/<otro-modulo>/`
- `database/install/` (nunca se edita)

---

## 3. Flujo Git (rama por hallazgo)

Regla: **un hallazgo = una rama = un PR**.

```bash
# 1. Siempre desde main actualizado
git checkout main
git pull origin main

# 2. Crear rama con el id del hallazgo
git checkout -b feature/<modulo>-<id-hallazgo>

# Ejemplos:
# git checkout -b feature/catalogo-CAT-01
# git checkout -b feature/ventas-VEN-01
# git checkout -b feature/inventario-INV-05
```

Commits:

```bash
git add <solo-tus-archivos>
git commit -m "feat(modulo): descripción corta"
# o para correcciones:
# git commit -m "fix(modulo): ID descripción corta"
```

Push y PR:

```bash
git push -u origin feature/<modulo>-<id-hallazgo>
```

Luego se abre un **Pull Request hacia `main`**. Solo el responsable aprueba el
merge. No se hace push directo a `main`.

> Los agentes OpenCode **no** ejecutan `git add`, `git commit` ni `git push`.
> Esos comandos los hace la persona. Tampoco se usa `git add .`.

## 3.1 Modelo de trabajo: cada integrante commitea, el responsable aprueba

El responsable del repositorio (JavierCaceres43) **solo revisa y aprueba los PR
en GitHub**. Cada integrante hace todo lo demás en su propia rama.

### Configuración que hace el responsable UNA sola vez

1. **Invitar a los integrantes como collaborators** en GitHub:
   `Settings` → `Collaborators` → agregar usuario → permiso **Write**.
   Sin esto no pueden hacer `push` de sus ramas.

2. **Proteger la rama `main`**:
   `Settings` → `Branches` → `Add branch ruleset` para `main`:
   - Require a pull request before merging ✅
   - Require approvals: **1** ✅
   - Do not allow bypassing the above settings ✅

   Así nadie hace push directo a `main` y todo PR necesita la aprobación del
   responsable.

3. **Asegurar que `main` ya contiene la estructura modular**: Sidebar con
   `import.meta.glob`, los `menu.js` de cada módulo, el registro automático de
   routers en backend y este documento.

### Lo que hace cada integrante (sin excepciones)

```bash
git checkout main
git pull origin main
git checkout -b feature/<modulo>-<id-hallazgo>

# Edita SOLO sus carpetas:
#   backend/src/modules/<modulo>/
#   frontend/src/modules/<modulo>/
#   database/migrations/ y database/tests/ (si aplica)

git add <solo-sus-archivos>
git commit -m "feat(<modulo>): descripción corta"
git push -u origin feature/<modulo>-<id-hallazgo>
```

Luego abre un PR a `main`. No hace merge. No toca `main`.

### Lo que hace el responsable

Solo entra a GitHub, revisa el PR y hace **Approve + Merge**.

---

## 4. Actualizarse cuando otro módulo entra a `main`

Después de que se aprueba un PR de otro compañero:

```bash
git checkout main
git pull origin main
git checkout feature/<tu-modulo>-<id>
git merge main
```

Si hay conflictos, resuélvelos en tu rama y vuelve a probar.

Luego actualiza tu base de datos local (sección 6).

Cuanto más tardes en hacer `merge main`, más conflictos aparecerán. Hazlo seguido.

---

## 5. Reglas para cambios en la base de datos

Todo cambio a la base va en una migración numerada. **Nunca se edita
`database/install/`.**

### Crear la migración

```
database/migrations/NNN_modulo_descripcion.sql
```

Donde `NNN` es el siguiente número disponible (actualmente hay hasta `010`, así
que la próxima es `011`).

La migración empieza siempre con:

```sql
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
```

Debe ser idempotente:

- `CREATE OR ALTER PROCEDURE` para procedimientos.
- `IF NOT EXISTS` para inserciones.
- `IF COL_LENGTH(...) IS NULL` para agregar columnas.

### No cambiar firmas

Si modificas un procedimiento existente:

- Mismo nombre.
- Mismo orden y tipo de parámetros.
- Solo se pueden **agregar parámetros opcionales al final** con valor por defecto.

### Convenciones SQL

- Errores de negocio: `THROW 50001`–`50005`.
- Permisos: `dbo.fn_TienePermiso`.
- Historial: `dbo.usp_Historial_Registrar`.
- Detalles por JSON: `OPENJSON`.
- Transacciones: `SET XACT_ABORT ON`.
- Tablas temporales `#tmp`: columnas de texto con `COLLATE DATABASE_DEFAULT`.
- Buscar texto con `CHARINDEX`, no con `LIKE`.
- `THROW` interpreta `%`: escapar `%%` en mensajes y
  `REPLACE(nombre,N'%',N'%%')` en nombres.

### Codificación

Archivos UTF-8 con BOM (`EF BB BF`). PowerShell 5.1 escribe ANSI por defecto,
así que hay que forzar la codificación al crearlos.

### Prueba obligatoria

```
database/tests/NNN_modulo_hallazgo_test.sql
```

Imitar `database/tests/006_inventario_inv04_test.sql`:

- `SET XACT_ABORT OFF`.
- `BEGIN TRAN ... ROLLBACK`.
- CATCH internos solo capturan `ERROR_NUMBER()` y `ERROR_MESSAGE()` sin `ROLLBACK`.
- CATCH externo hace `ROLLBACK` y `THROW`.
- Si el procedimiento tiene `XACT_ABORT ON`, cada caso que falla va en su propio
  `BEGIN TRAN` con el `ROLLBACK` fuera del CATCH.
- Verificar el **mensaje**, no solo el número.

### Ejecutar scripts

Siempre `sqlcmd.exe` (con extensión):

```powershell
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman `
  -i database\migrations\011_modulo_cambio.sql `
  -o "$env:TEMP\011_modulo_cambio.log"
```

### Demostrar que la prueba falla sin la migración

1. Renombrar la migración a `.off`.
2. `rebuild.ps1 -Force` → la prueba debe fallar.
3. Restaurar la migración.
4. `rebuild.ps1 -Force -ConPrueba` → debe pasar.

Comparar la migración contra la definición anterior con `Compare-Object`.

### Números duplicados de migración

Si dos personas eligen el mismo `NNN`, gana quien hace el merge primero. El otro
renombra su migración y su prueba al siguiente número disponible antes de
actualizar su PR.

---

## 6. Reconstruir / actualizar la base de datos

Como `rebuild.ps1` borra y reconstruye la base, hay que **avisar al grupo** antes
de ejecutarlo.

### Con datos de prueba

```powershell
cd C:\Users\shirley\Desktop\ProyFarmacia
powershell -ExecutionPolicy Bypass -File database\scripts\rebuild.ps1 -Force -ConPrueba
```

### Sin datos de prueba

```powershell
powershell -ExecutionPolicy Bypass -File database\scripts\rebuild.ps1 -Force
```

### Solo aplicar una migración nueva (sin borrar datos)

```powershell
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman `
  -i database\migrations\011_modulo_cambio.sql `
  -o "$env:TEMP\011_modulo_cambio.log"
```

---

## 7. Configuración local (.env)

Cada persona copia los ejemplos y completa sus valores. **El `.env` no se sube al
repositorio** (ya está en `.gitignore`).

Backend:

```bash
cd backend
copy .env.example .env
```

```env
PORT=3000
NODE_ENV=development

DB_SERVER=localhost
DB_PORT=1433
DB_INSTANCE=
DB_NAME=FarmaciaMaman
DB_USER=sa
DB_PASSWORD=<tu-contraseña-local>
DB_ENCRYPT=true
DB_TRUST_SERVER_CERTIFICATE=true

DEFAULT_CONSULTA_USER_ID=1
CORS_ORIGIN=http://localhost:5173
```

Frontend:

```bash
cd frontend
copy .env.example .env
```

```env
VITE_API_URL=http://localhost:3000/api
```

---

## 8. Cómo levantar el proyecto

```bash
# Backend
cd backend
npm install
npm run dev
```

```bash
# Frontend (otra terminal)
cd frontend
npm install
npm run dev
```

URLs:

- Backend health: http://localhost:3000/api/health
- Backend BD: http://localhost:3000/api/health/database
- Frontend: http://localhost:5173
- Prueba de productos: http://localhost:5173/dashboard/catalogo/productos

> Usa **`localhost`**, no `127.0.0.1`: Vite escucha en IPv6 `[::1]` y el
> `127.0.0.1` puede dar error de conexión.

Después de un `git pull` que cambie código del backend, reinicia el backend. El
frontend con Vite se recarga automáticamente.

---

## 8.1 🚨 SOLUCIÓN RÁPIDA: "No hay una sesión activa" / `SESSION_REQUIRED`

> **Esta sección es para que OpenCode la encuentre y responda de inmediato.**
> Si un integrante dice que su endpoint responde
> `{"ok":false,"error":{"codigo":"SESSION_REQUIRED",...}}` o `401`, **no es un
> bug**: la API ahora exige login (PR #20). La solución es iniciar sesión.

### Diagnóstico rápido

| Síntoma | Causa | Solución |
|---|---|---|
| `SESSION_REQUIRED` en cualquier ruta | No hay cookie de sesión | Hacer login (abajo) |
| `PASSWORD_CHANGE_REQUIRED` | La clave inicial debe cambiarse | Cambiar clave (abajo) |
| `ACCOUNT_LOCKED` | 3 intentos fallidos bloquearon la cuenta | Esperar ~15 min (reloj de SQL) o desbloquear con SQL |
| `Expected property name or '}' in JSON` | PowerShell 5.1 come las comillas de `curl` | Usar el script `login.ps1` o `--data @archivo` |
| `too many arguments` en `usp_Usuario_CambiarContrasena` | Falta aplicar la migración `011` | Correr `rebuild.ps1 -Force -ConPrueba` |
| `403 FORBIDDEN` | El usuario no tiene el permiso | Revisar `RolesPermisos` en el dashboard |

### Forma MÁS RÁPIDA: script `backend/scripts/login.ps1`

```powershell
cd C:\Users\shirley\Desktop\ProyFarmacia\backend
.\scripts\login.ps1 -Usuario admin -Contrasena "TuClave"
```

El script:
- evita el problema de comillas de PowerShell (escribe JSON con UTF-8 sin BOM),
- guarda la cookie en `backend/cookies.txt`,
- consulta `/api/productos` al final para confirmar que la sesión funciona,
- borra los JSON temporales solo,
- no guarda contraseñas en archivos.

Si además hay que cambiar la clave:

```powershell
.\scripts\login.ps1 -Usuario admin -Contrasena "TuClave" `
  -CambiarClave -Nueva "OtraClaveSegura123"
```

### Configuración inicial (automática)

La base se siembra con `admin` y el texto
`REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION`. **No hay que ejecutar nada manual:**

1. Pon `ADMIN_PASSWORD=<clave-acordada>` en tu `backend/.env`.
2. Arranca el backend (`npm run dev`).
3. Si el admin tiene la contraseña pendiente, el backend la fija solo y deja
   `debe_cambiar_clave = 0`. Es **idempotente**: si ya está configurada, no hace nada.

Así la clave sobrevive a cualquier `rebuild.ps1 -Force`: tras reconstruir, basta
con arrancar el backend. Los compañeros **no crean usuarios ni contraseñas nuevas**.

Si prefieres hacerlo manual, el script sigue disponible:
```powershell
cd C:\Users\shirley\Desktop\ProyFarmacia\backend
$env:ADMIN_PASSWORD="MiClave12345"
node scripts\crear-admin.js
```
> La clave debe tener entre 8 y 128 caracteres. Usa solo ASCII (sin tildes/ñ).

### Acceso rápido desde el navegador (solo desarrollo)

Pon `VITE_DEV_ADMIN_PASSWORD=<clave-acordada>` en tu `frontend/.env`. Aparece un
botón **«Entrar como admin (desarrollo)»** que inicia sesión con un clic, sin
escribir usuario ni contraseña. El botón **no existe en producción**
(`import.meta.env.DEV`).

> `ADMIN_PASSWORD` y `VITE_DEV_ADMIN_PASSWORD` van solo en `.env` locales
> (ignorados por Git). No son la contraseña de SQL Server (`farmacia_app`).

#### ⚠️ Después de un `rebuild.ps1 -Force` hay que reaplicar el script 08

`rebuild.ps1` borra la base y la recrea, por lo que **también se borran** los roles
`rol_farmacia_app` / `rol_farmacia_procesos`, sus membresías y los usuarios de BD
`farmacia_app` / `farmacia_procesos` (los *logins* de servidor sí sobreviven).
Tras cada rebuild, ejecuta **una vez**:

```powershell
cd C:\Users\shirley\Desktop\ProyFarmacia
sqlcmd.exe -S localhost -E -C -d FarmaciaMaman -i database\install\08_seguridad_roles_sql.sql -b
sqlcmd.exe -S localhost -E -C -d FarmaciaMaman -Q "IF NOT EXISTS(SELECT 1 FROM sys.database_principals WHERE name=N'farmacia_app') CREATE USER farmacia_app FOR LOGIN farmacia_app; IF NOT EXISTS(SELECT 1 FROM sys.database_principals WHERE name=N'farmacia_procesos') CREATE USER farmacia_procesos FOR LOGIN farmacia_procesos; ALTER ROLE rol_farmacia_app ADD MEMBER farmacia_app; ALTER ROLE rol_farmacia_procesos ADD MEMBER farmacia_procesos;" -b
```

Luego arranca el backend: el auto-bootstrap configura la clave del admin solo.
(Esto es temporal: lo ideal sería que `rebuild.ps1` aplicara el 08 automáticamente,
pero ese script es compartido y no se modifica sin coordinación.)

### Login manual (sin script) — ojo con PowerShell

En PowerShell 5.1 **no** escribas:
```powershell
curl.exe -d '{"usuario":"admin",...}'   # ❌ pierde las comillas
```

Usa un archivo JSON:

```powershell
$json = '{"usuario":"admin","contrasena":"MiClave12345"}'
[System.IO.File]::WriteAllText("$PWD\login.json", $json, [System.Text.UTF8Encoding]::new($false))
curl.exe -c cookies.txt -s -X POST http://localhost:3000/api/auth/login `
  -H "Content-Type: application/json" --data "@login.json"
```

O el stop-parsing de PowerShell:

```powershell
curl.exe --% -c cookies.txt -s -X POST http://localhost:3000/api/auth/login -H "Content-Type: application/json" -d "{\"usuario\":\"admin\",\"contrasena\":\"MiClave12345\"}"
```

### Rutas públicas (NO necesitan sesión)

```
/api/health
/api/health/database
/api/auth/login
/api/auth/logout
```

Todo lo demás (`/api/productos`, `/api/seguridad/*`, `/api/administracion/*`,
los módulos de cada responsable) **requiere sesión** y permiso.

### Verificar que la sesión funciona

```powershell
curl.exe -b cookies.txt -s http://localhost:3000/api/productos
```

Debe responder `{"ok":true,"data":[...]}`. Si la base está limpia, `data: []`
es correcto.

### Para endpoints nuevos de tu módulo

1. El navegador ya envía la cookie (`api.js` usa `credentials: 'include'`).
   Usa siempre `apiFetch` de `frontend/src/services/api.js`, nunca `fetch` suelto.
2. El backend ya recibe `req.user` con `id_usuario`, `rol` y `permisos`.
   **Nunca** tomes `id_usuario` del body: inyéctalo desde `req.user`.
3. Protege la ruta con `requirePermission('TU_PERMISO')` si aplica.

### Nota sobre el desfase de hora de SQL Server

Se detectó que el reloj de SQL Server local estaba **4 horas atrasado** frente al
sistema. Eso afecta `usp_Usuario_RegistrarIngreso` (bloqueos por intentos
fallidos), vencimientos de lotes y campañas. Si un bloqueo no se libera cuando
debería, verifica con:

```powershell
sqlcmd.exe -S localhost -U sa -P <tu-clave> -C -d FarmaciaMaman -Q "SELECT GETDATE() AS hora_sql;"
```

y compáralo con la hora del sistema. No cambies reglas de negocio por esto:
solo reporta el hallazgo.

---

## 9. Instrucciones específicas para OpenCode

Cuando uses OpenCode dentro de este repositorio:

1. Lee primero `AGENTS.md` y este documento.
2. Antes de escribir, muestra un plan: qué archivos tocas y qué prueba harás.
3. Lee la firma real del procedimiento y busca quién lo llama. No inventes
   columnas, tablas ni parámetros.
4. Copia la definición completa actual y cambia solo lo necesario; misma firma.
5. Trabaja solo en la carpeta de tu módulo.
6. Usa `sqlcmd.exe` con extensión, nunca `sqlcmd`.
7. Lee archivos de texto con UTF-8 explícito.
8. **No ejecutes `git add`, `git commit` ni `git push`.** La persona lo hace.
9. **Nunca hagas `git add .`.**
10. No subas `.env` ni contraseñas al repositorio.
11. No des por terminado un hallazgo hasta que pase contra un SQL Server real.
12. Si algo de `AGENTS.md` contradice el código, gana el código: anótalo en el PR.
13. **Si reportan `SESSION_REQUIRED`, `401`, `PASSWORD_CHANGE_REQUIRED` o un error
    de JSON en `curl` de PowerShell, lee la sección 8.1 primero** y da la solución
    rápida (`scripts/login.ps1`). No propongas cambiar el middleware ni quitar la
    autenticación: esas rutas son públicas por diseño.

---

## 10. Checklist antes de pedir PR

- [ ] Mi rama se llama `feature/<modulo>-<id-hallazgo>`.
- [ ] Hice `git pull` de `main` y `merge main` en mi rama.
- [ ] Solo toqué archivos de mi módulo (y migración/prueba si aplica).
- [ ] No modifiqué `database/install/`.
- [ ] No cambié firmas de procedimientos.
- [ ] Si hay cambio SQL: migración `NNN_...sql` idempotente + prueba en `database/tests/`.
- [ ] Probé con SQL Server real (`rebuild.ps1 -ConPrueba` cuando aplica).
- [ ] Verifiqué el mensaje de error, no solo el número.
- [ ] No subí `.env` ni contraseñas.
- [ ] Commits con formato `feat(modulo): ...` o `fix(modulo): ID ...`.
- [ ] PR hacia `main`, sin push directo.
