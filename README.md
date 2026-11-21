# Sistema de Gestión de Farmacia

Aplicación web para la gestión integral de una farmacia: seguridad, catálogo, proveedores, compras, inventario por lotes, ventas, promociones, caja, contabilidad, reportes y administración.

## Stack

- **Frontend:** React 19 + Vite (JavaScript, CSS puro)
- **Backend:** Node.js + Express (por definir)
- **Base de datos:** SQL Server
- **Control de versiones:** Git + GitHub

## Estructura del proyecto

```
ProyFarmacia/
├── backend/
│   ├── src/
│   │   ├── config/          Conexión a SQL Server y configuración
│   │   ├── middlewares/     Autenticación, errores, validaciones
│   │   ├── shared/          Utilidades comunes
│   │   └── modules/         Un folder por módulo (rutas, controladores, servicios)
│   │       ├── seguridad/
│   │       ├── catalogo/
│   │       ├── proveedores-clientes/
│   │       ├── compras/
│   │       ├── inventario/
│   │       ├── ventas/
│   │       ├── promociones/
│   │       ├── caja/
│   │       ├── contabilidad/
│   │       ├── reportes/
│   │       └── administracion/
│   └── .env.example
├── frontend/
│   ├── src/
│   │   ├── components/      Componentes compartidos (Sidebar, Logo, etc.)
│   │   ├── pages/           Pantallas base (Home, Login, Dashboard)
│   │   ├── layouts/
│   │   ├── services/        Cliente para consumir la API
│   │   └── modules/         Un folder por módulo (páginas y componentes)
│   └── .env.example
├── database/                Scripts SQL Server
├── .gitignore
├── .gitattributes
└── README.md
```

## Requisitos

- Node.js 20+ (probado con 24)
- npm 10+
- SQL Server (para el backend)

## Cómo levantar el frontend

```bash
cd frontend
npm install
npm run dev
```

Abre http://127.0.0.1:5173

Build de producción:

```bash
cd frontend
npm run build
```

## Rutas por módulo (frontend)

Cada módulo registra sus pantallas en `frontend/src/modules/<modulo>/routes.jsx` y se monta automáticamente bajo `/dashboard`. **No se edita `frontend/src/App.jsx`.**

```jsx
// frontend/src/modules/ventas/routes.jsx
import ListarVentas from './pages/ListarVentas.jsx'

export default [
  { path: 'ventas/listar', element: <ListarVentas /> },
]
```

La URL resultante es `/dashboard/ventas/listar`. Mientras no exista la ruta real se muestra la pantalla "Módulo en construcción". Más detalles en [`frontend/src/modules/README.md`](frontend/src/modules/README.md).

## Backend

Pendiente de implementación. Cuando se cree:

```bash
cd backend
npm install
```

Copiar `backend/.env.example` a `backend/.env` y completar las credenciales. **El archivo `.env` no se sube al repositorio.**

## Flujo de trabajo con Git (main + feature)

La rama `main` siempre debe quedar estable. Cada tarea se hace en su propia rama:

```bash
git checkout main
git pull origin main
git checkout -b feature/<modulo>-<tema>

# ...trabajar en el módulo...

git add .
git commit -m "feat(<modulo>): descripción corta"
git push -u origin feature/<modulo>-<tema>
```

Luego se abre un **Pull Request hacia `main`**. Solo el responsable revisa y aprueba el merge.

### Reglas del equipo

- No hacer push directo a `main`.
- Una rama por tarea; se elimina después del merge.
- Antes de empezar una tarea: `git pull origin main`.
- No subir `.env` ni `node_modules`.
- Mantener cada cambio dentro de la carpeta del módulo asignado.
- Los archivos compartidos (`frontend/src/App.jsx`, `frontend/src/index.css`, `frontend/src/components/Sidebar.jsx`) se coordinan antes de modificarlos.

## Convención de commits

Formato: `tipo(modulo): descripción`

Tipos: `feat`, `fix`, `docs`, `refactor`, `style`, `test`, `chore`.

Ejemplos:

- `feat(ventas): agregar listado de ventas`
- `fix(caja): corregir cierre de sesión`
- `docs: actualizar README`

## Módulos y responsables

| Módulo | Carpeta | Responsable |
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

## Crear el repositorio remoto (primera vez)

1. Crear un repositorio **vacío** en GitHub (sin README ni `.gitignore`).
2. Conectar y subir:

```bash
git remote add origin https://github.com/<usuario>/<repositorio>.git
git push -u origin main
```

Después, cada integrante clona el repositorio:

```bash
git clone https://github.com/<usuario>/<repositorio>.git
cd ProyFarmacia
```
