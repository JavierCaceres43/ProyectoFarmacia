USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 044: PRO-09 - Desempate no definido en fn_PromocionVigente.
--
-- Cuando el ORDER BY queda empatado en el descuento,
-- TOP (1) sin desempate puede devolver cualquiera (depende del plan).
-- Se agrega pr.id_promocion como desempate final determinista,
-- conservando el criterio principal (mayor descuento unitario) y
-- todos los topes de PRO-01 / PRO-02 y la mejor promocion vigente.
-- Misma firma; misma salida; solo cambia el ORDER BY.
-- ============================================================

CREATE OR ALTER FUNCTION dbo.fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))
RETURNS TABLE AS
RETURN
    SELECT TOP (1) pr.id_promocion, d.descuento_unitario
    FROM dbo.Promocion pr
    JOIN dbo.Campana c ON c.id_campana = pr.id_campana
    JOIN dbo.ProductoPromocion pp ON pp.id_promocion = pr.id_promocion AND pp.id_producto = @id_producto AND pp.excluido = 0
    JOIN dbo.Producto p ON p.id_producto = pp.id_producto
    CROSS APPLY (SELECT dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) AS pct) x
    CROSS APPLY (SELECT CASE WHEN x.pct < 0 THEN 0 WHEN x.pct > 100 THEN 100 ELSE x.pct END AS maxpct) m
    CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                           THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
    CROSS APPLY (SELECT CAST(FLOOR((@precio - pi.piso) * 100.0) / 100.0 AS DECIMAL(12,2)) AS maxdesc_piso) cp
    CROSS APPLY (SELECT CASE WHEN ROUND(@precio * m.maxpct / 100.0, 2) < cp.maxdesc_piso
                            THEN ROUND(@precio * m.maxpct / 100.0, 2) ELSE cp.maxdesc_piso END AS cap_eff) ce
    CROSS APPLY (SELECT CAST(CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN ROUND(@precio * pr.valor / 100.0, 2)
                                  WHEN pr.valor > @precio THEN @precio ELSE pr.valor END AS DECIMAL(12,2)) AS bruto) b
    CROSS APPLY (SELECT CAST(CASE WHEN b.bruto > ce.cap_eff THEN ce.cap_eff ELSE b.bruto END AS DECIMAL(12,2)) AS descuento_unitario) d
    WHERE pr.estado = N'Activa' AND c.estado = N'Vigente'
      AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
      AND @precio > pi.piso
    ORDER BY b.bruto DESC, pr.id_promocion;
GO
