import express from 'express';
import cors from 'cors';
import cookieParser from 'cookie-parser';
import { env, validateEnv } from './config/env.js';
import { registrarModulos } from './modules/index.js';
import { sessionMiddleware } from './middlewares/session.js';
import { notFound, errorHandler } from './middlewares/errorHandler.js';

validateEnv();

const app = express();
app.use(cors({ origin: env.corsOrigin, credentials: true }));
app.use(express.json());
app.use(cookieParser());
app.use(sessionMiddleware);

await registrarModulos(app);

app.use(notFound);
app.use(errorHandler);

export default app;
