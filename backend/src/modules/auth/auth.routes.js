import { Router } from 'express';
import { getSesion, postCambiarContrasena, postLogin, postLogout } from './auth.controller.js';

const router = Router();
router.post('/auth/login', postLogin);
router.post('/auth/logout', postLogout);
router.get('/auth/session', getSesion);
router.post('/auth/cambiar-contrasena', postCambiarContrasena);

export default router;
