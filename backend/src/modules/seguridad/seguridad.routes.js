import { Router } from 'express';
import { requirePermission } from '../../middlewares/session.js';
import {
  getPerfil,
  getPermisos,
  getPermisosRol,
  getRoles,
  getUsuarios,
  postDeshabilitarUsuario,
  postHabilitarUsuario,
  postRestablecerContrasena,
  postRol,
  postUsuario,
  putPerfil,
  putPermisosRol,
  putUsuario,
} from './seguridad.controller.js';

const router = Router();
const gestionarUsuarios = requirePermission('USUARIOS_GESTIONAR');
const gestionarRoles = requirePermission('ROLES_GESTIONAR');

router.get('/seguridad/perfil', getPerfil);
router.put('/seguridad/perfil', putPerfil);
router.get('/seguridad/usuarios', gestionarUsuarios, getUsuarios);
router.post('/seguridad/usuarios', gestionarUsuarios, postUsuario);
router.put('/seguridad/usuarios/:id', gestionarUsuarios, putUsuario);
router.post('/seguridad/usuarios/:id/habilitar', gestionarUsuarios, postHabilitarUsuario);
router.post('/seguridad/usuarios/:id/deshabilitar', gestionarUsuarios, postDeshabilitarUsuario);
router.post('/seguridad/usuarios/:id/contrasena', gestionarUsuarios, postRestablecerContrasena);
router.get('/seguridad/roles', gestionarRoles, getRoles);
router.post('/seguridad/roles', gestionarRoles, postRol);
router.get('/seguridad/permisos', gestionarRoles, getPermisos);
router.get('/seguridad/roles/:id/permisos', gestionarRoles, getPermisosRol);
router.put('/seguridad/roles/:id/permisos', gestionarRoles, putPermisosRol);

export default router;
