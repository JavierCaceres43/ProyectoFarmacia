# Guía de contribución — Sistema de Gestión de Farmacia

## 1. Requisitos

- Node.js 20+ (probado con 24)
- npm 10+
- Git
- GitHub Desktop (recomendado) o GitHub CLI (`gh`)
- SQL Server (solo el owner lo gestiona)

## 2. Clonar el proyecto

```bash
git clone https://github.com/JavierCaceres43/ProyectoFarmacia.git
cd ProyectoFarmacia
cd frontend
npm install
npm run dev
```

## 3. Estructura del proyecto

```
ProyFarmacia/
├── backend/      API Node.js + Express (por implementar)
├── frontend/     React 19 + Vite (CSS puro)
├── database/     Scripts SQL Server
└── .github/      CODEOWNERS, plantillas de PR e Issues
```

Cada módulo tiene su propia carpeta en `frontend/src/modules/` y `backend/src/modules/`:

```
seguridad, catalogo, proveedores-clientes, compras, inventario,
ventas, promociones, caja, contabilidad, reportes, administracion
```

## 4. Módulos y responsables

| Integrante | Módulos | Carpetas |
|---|---|---|
| **JavierCaceres43** (owner) | Catálogo, Proveedores y clientes, Promociones, Reportes | `catalogo`, `proveedores-clientes`, `promociones`, `reportes` |
| **adry-g1** | Caja y tesorería, Contabilidad | `caja`, `contabilidad` |
| **Jhonkendal** | Ventas y crédito | `ventas` |
| **JustaRivera** | Compras y gastos, Inventario / lotes / vencimientos | `compras`, `inventario` |
| **tatuse** | Administración y Seguridad | `administracion`, `seguridad` |

## 5. Permisos y roles

| Rol en GitHub | Quién | Puede | No puede |
|---|---|---|---|
| **Admin** | JavierCaceres43 | Todo: settings, invitaciones, rulesets, aprobar/mergear PRs, bypass en `main`, aplicar cambios de BD | — |
| **Write** | adry-g1, Jhonkendal, JustaRivera, tatuse | Clonar, crear ramas, commitear, pushear ramas `feature/*`, abrir PRs | Pushear a `main`, aprobar/mergear PRs, cambiar settings, invitar, modificar BD |

## 6. Reglas de trabajo

1. **Nunca** hacer push directo a `main` (está protegido). Todo entra por Pull Request.
2. Cada quien trabaja **solo** en sus carpetas de módulo (frontend y backend).
3. Ramas: `feature/<modulo>-<tema>` (ej. `feature/ventas-listado`).
4. Commits: `feat(<modulo>): descripción corta`.
5. **No** subir `.env`, `node_modules`, contraseñas ni credenciales.
6. Antes de empezar: `git pull origin main`.
7. PR con descripción, módulo, cómo probar y captura si aplica.
8. Los archivos compartidos se coordinan antes de tocarlos.

## 7. Archivos compartidos (coordinación obligatoria)

Estos archivos los toca solo el owner (Javier). Si alguien necesita modificarlos, **avisa primero**:

- `frontend/src/App.jsx`
- `frontend/src/index.css`
- `frontend/src/main.jsx`
- `frontend/src/components/Sidebar.jsx`
- `frontend/package.json`
- `backend/src/app.js`
- `backend/package.json`
- `database/` (scripts SQL)
- `README.md`
- `CONTRIBUTING.md`

## 8. Coordinación entre módulos

| Si alguien necesita… | Debe coordinar con |
|---|---|
| Productos o clientes (en ventas/compras) | Javier (`catalogo`, `proveedores-clientes`) |
| Cobros o pagos que afecten caja / contabilidad | adry-g1 |
| Asientos contables generados por ventas o compras | adry-g1 |
| Alertas de vencimiento en reportes | Javier |
| Roles/permisos para una pantalla | tatuse |
| Cambio de esquema o script SQL | Javier (único con acceso a SQL Server) |
| Cambiar `App.jsx`, `index.css`, `Sidebar.jsx` o agregar dependencias | Javier |

Regla práctica:
- **Leer** datos de otro módulo → no pides permiso, solo coordinas que exista el endpoint.
- **Escribir** en otro módulo → coordinas el contrato con el dueño.
- **Cambiar código o la BD** → pides permiso.

## 9. Flujo de entrega

```bash
git checkout main
git pull origin main
git checkout -b feature/ventas-listado

# trabajar en frontend/src/modules/ventas/ y backend/src/modules/ventas/

git add .
git commit -m "feat(ventas): agregar listado"
git push -u origin feature/ventas-listado
```

Luego abre el **Pull Request → `main`**. El owner (Javier) revisa y aprueba.

## 10. Rutas por módulo (frontend)

Cada módulo registra sus pantallas en `frontend/src/modules/<modulo>/routes.jsx` y se monta automáticamente bajo `/dashboard`. **No se edita `App.jsx`.** Ver `frontend/src/modules/README.md`.

## 11. Convención de commits

Formato: `tipo(modulo): descripción`

Tipos: `feat`, `fix`, `docs`, `refactor`, `style`, `test`, `chore`.

Ejemplos:
- `feat(ventas): agregar listado de ventas`
- `fix(caja): corregir cierre de sesión`
- `docs: actualizar CONTRIBUTING`

## 12. Checklist antes de abrir un PR

- [ ] `npm run build` pasa (frontend)
- [ ] Probé el cambio en local
- [ ] No subí `.env` ni `node_modules`
- [ ] No modifiqué archivos de otros módulos
- [ ] Si toqué archivos compartidos, avisé al owner
- [ ] Si cambié la BD, Javier aplicó el script
- [ ] La rama viene actualizada con `main`

## 13. Dudas

Pregunta en el grupo o abre un Issue en GitHub. Para cambios de BD o archivos compartidos, contacta directamente a **JavierCaceres43**.
