USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 048: PRO-11b - Simulacion de una promocion.
--
-- Lectura por promocion. No cambia datos. Cobertura final:
--   ProductoPromocion(excluido = 0)
--   U PromocionAlcance(excluido = 0; Categoria / Marca)
--   \ ProductoPromocion(excluido = 1)
-- Mismas reglas que fn_PromocionVigente:
--   maxpct (DESCUENTO_PROMO_MAX_PORC acotado), cap_eff, piso,
--   bruto Porcentaje/Monto, descuento = min(bruto, cap_eff).
-- Si precio_venta <= piso no habria descuento aplicable; en la
-- simulacion se muestra la fila sin descontar (descuento = 0).
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Simular
    @id_promocion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar promociones.', 1;

    DECLARE @tipo NVARCHAR(12), @valor DECIMAL(12,2);
    SELECT @tipo = tipo_descuento, @valor = valor FROM dbo.Promocion WHERE id_promocion = @id_promocion;
    IF @tipo IS NULL THROW 50001, N'La promoción no existe.', 1;

    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;

    ;WITH cobertura AS (
        SELECT id_producto FROM dbo.ProductoPromocion
        WHERE id_promocion = @id_promocion AND excluido = 0
        UNION
        SELECT p.id_producto FROM dbo.Producto p
        WHERE EXISTS (
                SELECT 1 FROM dbo.PromocionAlcance a
                WHERE a.id_promocion = @id_promocion AND a.excluido = 0
                  AND ((a.tipo = N'Categoria' AND a.id_referencia = p.id_categoria)
                    OR (a.tipo = N'Marca' AND a.marca = p.marca)))
    ), incluidos AS (
        SELECT i.id_producto FROM cobertura i
        WHERE NOT EXISTS (
                SELECT 1 FROM dbo.ProductoPromocion pp_x
                WHERE pp_x.id_promocion = @id_promocion AND pp_x.id_producto = i.id_producto AND pp_x.excluido = 1)
    )
    SELECT prod.id_producto, prod.nombre, prod.marca, prod.presentacion,
           prod.precio_venta, ap.descuento_aplicado AS descuento, pf.precio_final,
           prod.precio_costo, pf.precio_final - prod.precio_costo AS margen,
           CASE WHEN pf.precio_final = 0 THEN NULL
                ELSE CAST((pf.precio_final - prod.precio_costo) * 100.0 / pf.precio_final AS DECIMAL(9,2))
           END AS margen_pct,
           CASE WHEN pf.precio_final <= prod.precio_costo THEN N'Sin margen'
                WHEN pf.precio_final = pi.piso THEN N'Queda en el piso'
                WHEN pf.precio_final < pi.piso THEN N'Por debajo del piso'
                ELSE NULL
           END AS advertencia
    FROM incluidos i
    JOIN dbo.Producto prod ON prod.id_producto = i.id_producto
    CROSS APPLY (SELECT CASE WHEN prod.precio_minimo_venta IS NULL OR prod.precio_minimo_venta < prod.precio_costo
                           THEN prod.precio_costo ELSE prod.precio_minimo_venta END AS piso) pi
    CROSS APPLY (SELECT CAST(FLOOR((prod.precio_venta - pi.piso) * 100.0) / 100.0 AS DECIMAL(12,2)) AS maxdesc_piso) cp
    CROSS APPLY (SELECT CASE WHEN ROUND(prod.precio_venta * @maxpct / 100.0, 2) < cp.maxdesc_piso
                            THEN ROUND(prod.precio_venta * @maxpct / 100.0, 2) ELSE cp.maxdesc_piso END AS cap_eff) ce
    CROSS APPLY (SELECT CAST(CASE WHEN @tipo = N'Porcentaje' THEN ROUND(prod.precio_venta * @valor / 100.0, 2)
                                  WHEN @valor > prod.precio_venta THEN prod.precio_venta ELSE @valor END AS DECIMAL(12,2)) AS bruto) b
    CROSS APPLY (SELECT CAST(CASE WHEN b.bruto > ce.cap_eff THEN ce.cap_eff ELSE b.bruto END AS DECIMAL(12,2)) AS descuento_unitario) d
    CROSS APPLY (SELECT CASE WHEN prod.precio_venta > pi.piso THEN d.descuento_unitario ELSE 0 END AS descuento_aplicado) ap
    CROSS APPLY (SELECT prod.precio_venta - ap.descuento_aplicado AS precio_final) pf
    ORDER BY prod.nombre, prod.presentacion;
END;
GO
