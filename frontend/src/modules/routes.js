// Registro automático de rutas por módulo.
//
// Cada carpeta dentro de src/modules/ puede tener un archivo routes.jsx que
// exporte por defecto un arreglo de rutas relativas a /dashboard.
//
// Al agregar un módulo nuevo con su routes.jsx NO hace falta editar App.jsx.

const files = import.meta.glob('./*/routes.jsx', { eager: true })

export const moduleRoutes = Object.values(files).flatMap(
  (mod) => mod.default ?? [],
)
