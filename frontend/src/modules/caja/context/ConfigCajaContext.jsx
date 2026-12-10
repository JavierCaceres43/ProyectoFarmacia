import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';

const CLAVE = 'farmacia_maman_caja_config_v1';

export const DENOMINACIONES = [200, 100, 50, 20, 10, 5, 2, 1, 0.5, 0.2, 0.1];

export const CONFIG_CAJA_POR_DEFECTO = {
  nombreFarmacia: 'Farmacia Maman',
  conceptosRapidos: [
    { etiqueta: 'Gasto menor', tipo: 'Egreso', concepto: 'Gasto menor' },
    { etiqueta: 'Pago a proveedor', tipo: 'Egreso', concepto: 'Pago a proveedor' },
    { etiqueta: 'Retiro para depósito', tipo: 'Egreso', concepto: 'Retiro para depósito' },
    { etiqueta: 'Fondo adicional', tipo: 'Ingreso', concepto: 'Fondo adicional' },
    { etiqueta: 'Otro', tipo: 'Ingreso', concepto: 'Otro' },
  ],
  denominacionesActivas: [...DENOMINACIONES],
  toleranciaArqueo: 0,
  prefijoComprobante: 'CAJA-',
};

function texto(valor, maximo, defecto) {
  if (typeof valor !== 'string') return defecto;
  const limpio = valor.trim().slice(0, maximo);
  return limpio || defecto;
}

/** Valida todo lo que se lee de localStorage o se pasa a actualizar(). */
export function sanitizarConfigCaja(valores = {}) {
  const defecto = CONFIG_CAJA_POR_DEFECTO;
  const nombre = typeof valores.nombreFarmacia === 'string' ? valores.nombreFarmacia.trim() : '';
  const conceptos = Array.isArray(valores.conceptosRapidos)
    ? valores.conceptosRapidos.slice(0, 12).map((concepto) => ({
      etiqueta: texto(concepto?.etiqueta, 24, ''),
      tipo: ['Ingreso', 'Egreso'].includes(concepto?.tipo) ? concepto.tipo : 'Egreso',
      concepto: typeof concepto?.concepto === 'string' ? concepto.concepto.trim().slice(0, 80) : '',
    })).filter((concepto) => concepto.etiqueta && concepto.concepto)
    : [];
  const denominaciones = Array.isArray(valores.denominacionesActivas)
    ? DENOMINACIONES.filter((d) => valores.denominacionesActivas.some((activa) => Number(activa) === d))
    : [];
  const tolerancia = Number(valores.toleranciaArqueo);

  return {
    nombreFarmacia: nombre.length >= 1 && nombre.length <= 60 ? nombre : defecto.nombreFarmacia,
    conceptosRapidos: conceptos.length > 0 ? conceptos : defecto.conceptosRapidos,
    denominacionesActivas: denominaciones.length > 0 ? denominaciones : [...DENOMINACIONES],
    toleranciaArqueo: Number.isFinite(tolerancia) && tolerancia >= 0 && tolerancia <= 10000
      ? Math.round(tolerancia * 100) / 100
      : defecto.toleranciaArqueo,
    prefijoComprobante: typeof valores.prefijoComprobante === 'string'
      ? valores.prefijoComprobante.trim().slice(0, 10)
      : defecto.prefijoComprobante,
  };
}

function leerConfig() {
  try {
    const guardado = JSON.parse(localStorage.getItem(CLAVE) || 'null');
    if (guardado && typeof guardado === 'object' && !Array.isArray(guardado)) {
      return sanitizarConfigCaja({ ...CONFIG_CAJA_POR_DEFECTO, ...guardado });
    }
  } catch {
    // Configuración corrupta: se aplican los valores por defecto.
  }
  return sanitizarConfigCaja(CONFIG_CAJA_POR_DEFECTO);
}

const ConfigContext = createContext(null);

export function ConfigCajaProvider({ children }) {
  const [config, setConfig] = useState(leerConfig);

  useEffect(() => {
    try {
      localStorage.setItem(CLAVE, JSON.stringify(config));
    } catch {
      // Almacenamiento no disponible: la configuración sigue activa en memoria.
    }
  }, [config]);

  const actualizar = useCallback((cambios) => {
    setConfig((actual) => sanitizarConfigCaja({ ...actual, ...cambios }));
  }, []);

  const restablecer = useCallback(() => setConfig(sanitizarConfigCaja(CONFIG_CAJA_POR_DEFECTO)), []);

  const valor = useMemo(() => ({ config, actualizar, restablecer }), [config, actualizar, restablecer]);

  return <ConfigContext.Provider value={valor}>{children}</ConfigContext.Provider>;
}

export function useConfigCaja() {
  const contexto = useContext(ConfigContext);
  if (!contexto) throw new Error('useConfigCaja debe usarse dentro de ConfigCajaProvider');
  return contexto;
}
