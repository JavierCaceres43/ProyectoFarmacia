import { Router } from 'express';
import { health, healthDatabase } from './health.controller.js';

const router = Router();
router.get('/health', health);
router.get('/health/database', healthDatabase);

export default router;
