import { Router } from 'express';
import { getProductos } from './catalogo.controller.js';

const router = Router();
router.get('/productos', getProductos);

export default router;
