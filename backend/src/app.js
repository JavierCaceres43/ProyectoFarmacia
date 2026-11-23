import express from 'express';
import cors from 'cors';
import { env, validateEnv } from './config/env.js';
import { registrarModulos } from './modules/index.js';
import { notFound, errorHandler } from './middlewares/errorHandler.js';

validateEnv();

const app = express();
app.use(cors({ origin: env.corsOrigin }));
app.use(express.json());

// Los routers de cada módulo se registran automáticamente.
await registrarModulos(app);

app.use(notFound);
app.use(errorHandler);

export default app;
