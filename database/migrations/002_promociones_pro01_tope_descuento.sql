USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 002: PRO-01 - El tope de descuento se salta con "Monto"
-- El maximo DESCUENTO_PROMO_MAX_PORC solo se validaba para Porcentaje.
-- Ahora:
--   1) usp_Promocion_AsignarProductos y usp_Promocion_ConfigurarDescuento
--      rechazan una promocion de Monto cuyo porcentaje efectivo por producto
--      (valor * 100 / precio_venta) supere el maximo.
--   2) fn_PromocionVigente, como red de seguridad, recorta el descuento
--      unitario a precio * maximo / 100.
-- Sin cambios de firma. Idempotente: CREATE OR ALTER.
-- ============================================================

/* ---------- Mejor promoción vigente para un producto (descuento por unidad) ---------- */
CREATE OR ALTER FUNCTION dbo.fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))
RETURNS TABLE AS
RETURN
    SELECT TOP (1) pr.id_promocion, d.descuento_unitario
    FROM dbo.Promocion pr
    JOIN dbo.Campana c ON c.id_campana = pr.id_campana
    JOIN dbo.ProductoPromocion pp ON pp.id_promocion = pr.id_promocion AND pp.id_producto = @id_producto AND pp.excluido = 0
    CROSS APPLY (SELECT dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) AS pct) x
    CROSS APPLY (SELECT CASE WHEN x.pct < 0 THEN 0 WHEN x.pct > 100 THEN 100 ELSE x.pct END AS maxpct) m
    CROSS APPLY (SELECT CAST(CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN ROUND(@precio * pr.valor / 100.0, 2)
                                  WHEN pr.valor > @precio THEN @precio ELSE pr.valor END AS DECIMAL(12,2)) AS bruto) b
    CROSS APPLY (SELECT CAST(CASE WHEN b.bruto > ROUND(@precio * m.maxpct / 100.0, 2)
                                  THEN ROUND(@precio * m.maxpct / 100.0, 2) ELSE b.bruto END AS DECIMAL(12,2)) AS descuento_unitario) d
    WHERE pr.estado = N'Activa' AND c.estado = N'Vigente'
      AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
    ORDER BY b.bruto DESC;
GO

-- CU-40: devuelve precio original, descuento y precio final de ejemplo para un producto
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ConfigurarDescuento @id_promocion INT, @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT, @id_producto_ejemplo INT = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    -- PRO-01: para Monto, el porcentaje efectivo de cada producto asignado no puede superar el maximo
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;
    IF @tipo_descuento = N'Monto' AND EXISTS (
        SELECT 1
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'), @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END
    UPDATE dbo.Promocion SET tipo_descuento = @tipo_descuento, valor = @valor WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
    SELECT p.id_producto, p.nombre, p.precio_venta AS precio_original,
           CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS descuento,
           p.precio_venta - CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS precio_final
    FROM dbo.Producto p WHERE p.id_producto = @id_producto_ejemplo;
END;
GO

-- CU-39: reemplaza los productos de la promoción. Ejemplo: [{"id_producto":1,"excluido":false}]
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_AsignarProductos @id_promocion INT, @productos NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @id_promocion) THROW 50001, N'La promoción no existe.', 1;
    IF ISJSON(@productos) <> 1 THROW 50001, N'La lista de productos debe ser un JSON válido.', 1;
    CREATE TABLE #p(id_producto INT, excluido BIT);
    INSERT #p SELECT DISTINCT id_producto, COALESCE(excluido,0) FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', excluido BIT '$.excluido');
    IF EXISTS (SELECT 1 FROM #p x LEFT JOIN dbo.Producto p ON p.id_producto = x.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    -- PRO-01: para Monto, el porcentaje efectivo de cada producto no puede superar el maximo
    DECLARE @tipo NVARCHAR(12), @valor DECIMAL(12,2);
    SELECT @tipo = tipo_descuento, @valor = valor FROM dbo.Promocion WHERE id_promocion = @id_promocion;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;
    IF @tipo = N'Monto' AND EXISTS (
        SELECT 1
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE x.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'), @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE x.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END
    BEGIN TRAN;
        DELETE dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) SELECT @id_promocion, id_producto, excluido FROM #p;
    COMMIT;
END;
GO
