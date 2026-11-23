const API_URL = import.meta.env.VITE_API_URL || 'http://localhost:3000/api';

export async function apiFetch(path, options = {}) {
  const url = `${API_URL}${path.startsWith('/') ? path : '/' + path}`;
  const res = await fetch(url, {
    headers: { 'Content-Type': 'application/json', ...(options.headers || {}) },
    ...options,
  });
  let data = null;
  try {
    data = await res.json();
  } catch {
    data = null;
  }
  if (!res.ok) {
    const msg = data?.error || `Error ${res.status}`;
    throw new Error(msg);
  }
  return data;
}

export const healthApi = {
  server: () => apiFetch('/health'),
  database: () => apiFetch('/health/database'),
};

export const productosApi = {
  listar: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.texto) qs.set('texto', params.texto);
    if (params.idCategoria) qs.set('id_categoria', params.idCategoria);
    if (params.soloHabilitados !== undefined) qs.set('solo_habilitados', params.soloHabilitados);
    const query = qs.toString();
    return apiFetch(`/productos${query ? '?' + query : ''}`);
  },
};
