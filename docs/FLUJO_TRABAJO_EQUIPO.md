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
- Endpoints de infraestructura:
  - `GET /api/health`
  - `GET /api/health/database`
  - `GET /api/productos` (ejemplo en el módulo `catalogo`).
- Base de datos: `FarmaciaMaman` en SQL Server local.

El proyecto **no** está terminado. Cada módulo debe implementar sus propios
endpoints y pantallas siguiendo el patrón que dejó `catalogo` como ejemplo.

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

En `backend/src/app.js` se montan las rutas bajo `/api`. Si tu módulo necesita
registrar un router nuevo, coordínalo con el responsable de infraestructura para
no pisar el trabajo de otros. El patrón ya existente es:

```js
import ventasRoutes from './modules/ventas/ventas.routes.js'
app.use('/api', ventasRoutes)
```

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
- `backend/src/app.js` (salvo para registrar tu router, con aviso previo)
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
- Frontend: http://127.0.0.1:5173
- Prueba de productos: http://127.0.0.1:5173/dashboard/catalogo/productos

Después de un `git pull` que cambie código del backend, reinicia el backend. El
frontend con Vite se recarga automáticamente.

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
