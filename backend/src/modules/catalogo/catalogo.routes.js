import { Router } from 'express';
import { getProductos } from './catalogo.controller.js';

import { requirePermission } from '../../middlewares/session.js';

const router = Router();
router.get('/productos', requirePermission('PRODUCTOS_CONSULTAR', 'PRODUCTOS_GESTIONAR'), getProductos);

export default router;
