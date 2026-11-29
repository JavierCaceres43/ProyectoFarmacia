USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 025: CAT-09 - sugerencia de precios.
-- En usp_Producto_SugerirPrecios:
--   - se lee MARGEN_MINIMO_PORC con fn_ParametroDec (admite decimales).
--   - se agrega margen_real_porc = (venta - costo) / venta * 100.
--   - se renombra margen_actual_porc a recargo_sobre_costo_porc.
--   - se incluyen productos con costo 0 marcados con sin_costo = 1.
-- La firma no cambia.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Producto_SugerirPrecios
    @margen_porc DECIMAL(6,2) = NULL, @solo_problemas BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_GESTIONAR', N'COMPRAS_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar costos y precios.', 1;

    DECLARE @m DECIMAL(6,2) = COALESCE(@margen_porc, dbo.fn_ParametroDec(N'MARGEN_MINIMO_PORC', 10));

    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_costo, p.precio_venta,
           CAST(CASE WHEN p.precio_costo > 0
                     THEN (p.precio_venta - p.precio_costo) * 100.0 / p.precio_costo
                END AS DECIMAL(8,2)) AS recargo_sobre_costo_porc,
           CAST(CASE WHEN p.precio_venta > 0
                     THEN (p.precio_venta - p.precio_costo) * 100.0 / p.precio_venta
                END AS DECIMAL(8,2)) AS margen_real_porc,
           CAST(ROUND(p.precio_costo * (1 + @m / 100.0), 2) AS DECIMAL(12,2)) AS precio_sugerido,
           CAST(CASE WHEN p.precio_costo > 0 AND p.precio_venta >= p.precio_costo * (1 + @m / 100.0) THEN 1
                     ELSE 0 END AS BIT) AS cubre_costo,
           CAST(CASE WHEN p.precio_costo = 0 OR p.precio_costo IS NULL THEN 1 ELSE 0 END AS BIT) AS sin_costo
    FROM dbo.Producto p
    WHERE p.estado = N'Habilitado'
      AND (@solo_problemas = 0
           OR p.precio_costo = 0
           OR p.precio_venta < p.precio_costo * (1 + @m / 100.0))
    ORDER BY p.nombre;
END;
GO
