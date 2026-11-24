import { Routes, Route } from 'react-router-dom'
import Home from './pages/Home.jsx'
import Login from './pages/Login.jsx'
import Dashboard from './pages/Dashboard.jsx'
import ModulePlaceholder from './pages/ModulePlaceholder.jsx'
import DashboardLayout from './layouts/DashboardLayout.jsx'
import RequireAuth from './components/RequireAuth.jsx'
import { moduleRoutes } from './modules/routes.js'

function App() {
  return (
    <Routes>
      <Route path="/" element={<Home />} />
      <Route path="/login" element={<Login />} />

      <Route path="/dashboard" element={<RequireAuth><DashboardLayout /></RequireAuth>}>
        <Route index element={<Dashboard />} />

        {/* Rutas registradas automáticamente por cada módulo */}
        {moduleRoutes.map((route) => (
          <Route key={route.path} path={route.path} element={route.element} />
        ))}

        {/* Cualquier ruta de módulo aún no implementada */}
        <Route path="*" element={<ModulePlaceholder />} />
      </Route>

      <Route path="*" element={<Home />} />
    </Routes>
  )
}

export default App
