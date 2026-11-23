import { buscarProductos } from './catalogo.service.js';

export async function getProductos(req, res, next) {
  try {
    const { texto, id_categoria, solo_habilitados } = req.query;
    const data = await buscarProductos({
      texto: texto || null,
      idCategoria: id_categoria ? Number(id_categoria) : null,
      soloHabilitados: solo_habilitados === undefined ? true : solo_habilitados !== 'false',
    });
    res.json({ ok: true, data });
  } catch (err) {
    next(err);
  }
}
