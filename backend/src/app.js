import express from 'express';
import cors from 'cors';
import { env } from './config/env.js';
import { validateEnv } from './config/env.js';
import healthRoutes from './modules/health/health.routes.js';
import catalogoRoutes from './modules/catalogo/catalogo.routes.js';
import { notFound, errorHandler } from './middlewares/errorHandler.js';

validateEnv();

const app = express();
app.use(cors({ origin: env.corsOrigin }));
app.use(express.json());

// Rutas base
app.use('/api', healthRoutes);
app.use('/api', catalogoRoutes);

app.use(notFound);
app.use(errorHandler);

export default app;
