# Rutas por módulo

Cada módulo vive en su propia carpeta y registra sus pantallas en `routes.jsx`.
**No hace falta editar `src/App.jsx`**: `src/modules/routes.js` carga automáticamente
todos los `routes.jsx` con `import.meta.glob`.

## Contrato

`routes.jsx` debe exportar por defecto un arreglo de rutas:

```jsx
import ListarVentas from './pages/ListarVentas.jsx'
import DetalleVenta from './pages/DetalleVenta.jsx'

export default [
  { path: 'ventas/listar', element: <ListarVentas /> },
  { path: 'ventas/:id', element: <DetalleVenta /> },
]
```

- Las rutas son **relativas a `/dashboard`**.
- La URL final de `ventas/listar` es `/dashboard/ventas/listar`.
- Los `path` deben empezar con el nombre de la carpeta del módulo
  (`ventas/...`, `caja/...`, `inventario/...`) para evitar choques entre equipos.

## Estructura recomendada de un módulo

```
src/modules/ventas/
├── routes.jsx
├── pages/
│   ├── ListarVentas.jsx
│   └── DetalleVenta.jsx
└── components/
    └── TablaVentas.jsx
```

## Página provisional

Mientras un módulo no registre rutas, cualquier URL bajo `/dashboard/...` muestra
la pantalla **"Módulo en construcción"**. Al agregar la ruta real, esta tiene
prioridad automáticamente.

## Menú lateral

El menú actual está en `src/components/Sidebar.jsx` (archivo compartido). Sus
enlaces ya apuntan a rutas de ejemplo:

| Opción | URL |
|---|---|
| Solicitud de compra | `/dashboard/compras/solicitud` |
| Datos personales | `/dashboard/seguridad/datos-personales` |
| Gestión usuario | `/dashboard/seguridad/usuarios` |
| Listar ventas | `/dashboard/ventas/listar` |
| Gestión producto | `/dashboard/catalogo/productos` |
| Gestión atributo | `/dashboard/catalogo/atributos` |
| Gestión lote | `/dashboard/inventario/lotes` |
| Gestión proveedor | `/dashboard/proveedores-clientes/proveedores` |

Si necesitas cambiar el menú, coordina con el responsable del repositorio para
evitar conflictos.
