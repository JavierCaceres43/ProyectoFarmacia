const API_URL = import.meta.env.VITE_API_URL || 'http://localhost:3000/api';

export class ApiError extends Error {
  constructor(mensaje, status = null, codigo = null) {
    super(mensaje);
    this.name = 'ApiError';
    this.status = status;
    this.codigo = codigo;
  }
}

function mensajeError(data, status) {
  if (typeof data?.error === 'string') return data.error;
  if (typeof data?.error?.mensaje === 'string') return data.error.mensaje;
  return `Error ${status}`;
}

export async function apiFetch(path, options = {}) {
  const url = `${API_URL}${path.startsWith('/') ? path : '/' + path}`;
  let res;
  try {
    res = await fetch(url, {
      credentials: 'include',
      headers: { 'Content-Type': 'application/json', ...(options.headers || {}) },
      ...options,
    });
  } catch {
    throw new ApiError('No se pudo conectar con el servidor.');
  }

  let data = null;
  try {
    data = await res.json();
  } catch {
    data = null;
  }

  if (!res.ok) {
    const error = new ApiError(mensajeError(data, res.status), res.status, data?.error?.codigo || null);
    if (res.status === 401 && path !== '/auth/login' && path !== '/auth/session') {
      window.dispatchEvent(new CustomEvent('farmacia:session-expired'));
    }
    throw error;
  }
  return data;
}

export const authApi = {
  login: (usuario, contrasena) => apiFetch('/auth/login', {
    method: 'POST',
    body: JSON.stringify({ usuario, contrasena }),
  }),
  logout: () => apiFetch('/auth/logout', { method: 'POST' }),
  session: () => apiFetch('/auth/session'),
  cambiarContrasena: (actual, nueva) => apiFetch('/auth/cambiar-contrasena', {
    method: 'POST',
    body: JSON.stringify({ actual, nueva }),
  }),
};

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
