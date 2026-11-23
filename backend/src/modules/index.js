import { readdirSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import path from 'node:path';

// Descubre automáticamente los routers <modulo>.routes.js de cada carpeta.
// Así ningún integrante necesita editar app.js para registrar su módulo.
const __dirname = path.dirname(fileURLToPath(import.meta.url));

export async function registrarModulos(app) {
  const carpetas = readdirSync(__dirname, { withFileTypes: true })
    .filter((entrada) => entrada.isDirectory())
    .map((entrada) => entrada.name);

  for (const carpeta of carpetas) {
    const ruta = path.join(__dirname, carpeta, `${carpeta}.routes.js`);
    try {
      const mod = await import(pathToFileURL(ruta).href);
      if (mod.default && (typeof mod.default === 'function' || typeof mod.default === 'object')) {
        app.use('/api', mod.default);
      }
    } catch (err) {
      if (err?.code !== 'ERR_MODULE_NOT_FOUND' || !String(err.message).includes(`${carpeta}.routes.js`)) {
        console.error(`[modules] Error al cargar ${carpeta}.routes.js:`, err.message);
      }
    }
  }
}
