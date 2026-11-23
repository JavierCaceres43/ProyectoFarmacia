USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 003: PRO-02 - Precio minimo de venta por producto
-- Agrega Producto.precio_minimo_venta (piso de venta) y lo valida
-- contra el costo real. Ninguna promocion puede dejar el precio
-- final por debajo del piso (minimo o, si no hay minimo, el costo).
-- Idempotente: CREATE OR ALTER, IF COL_LENGTH.
-- ============================================================

/* ---------- Columna ---------- */
IF COL_LENGTH('dbo.Producto','precio_minimo_venta') IS NULL
    ALTER TABLE dbo.Producto ADD precio_minimo_venta DECIMAL(12,2) NULL;
GO

/* ---------- CU-07: Alta de producto ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Registrar
    @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2),
    @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT, @precio_minimo_venta DECIMAL(12,2) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF @precio_minimo_venta IS NOT NULL AND @precio_minimo_venta > @precio_venta THROW 50001, N'El precio mínimo de venta no puede ser mayor que el precio de venta.', 1;
    IF @precio_minimo_venta IS NOT NULL AND @precio_minimo_venta < COALESCE(@precio_costo, 0) THROW 50001, N'El precio mínimo de venta no puede ser menor que el costo real del producto.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada') THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion) THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria,precio_minimo_venta)
    VALUES (@nombre,@marca,@presentacion,COALESCE(@precio_costo,0),@precio_venta,@controla_lote,COALESCE(@stock_minimo,0),@id_categoria,@precio_minimo_venta);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto registrado', @id;
    SELECT @id AS id_producto;
END;
GO

/* ---------- CU-09: Modificar producto ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Modificar
    @id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4),
    @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT,
    @precio_minimo_venta DECIMAL(12,2) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada')
        THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion AND id_producto <> @id_producto)
        THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    IF @controla_lote = 0 AND EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @id_producto AND fecha_vencimiento IS NOT NULL AND cantidad > 0)
        THROW 50001, N'No se puede dejar de controlar lote mientras existan lotes con vencimiento y stock.', 1;
    DECLARE @min_eff DECIMAL(12,2) = COALESCE(@precio_minimo_venta, (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @id_producto));
    IF @min_eff IS NOT NULL AND @min_eff > @precio_venta THROW 50001, N'El precio mínimo de venta no puede ser mayor que el precio de venta.', 1;
    IF @min_eff IS NOT NULL AND @min_eff < COALESCE(@precio_costo, 0) THROW 50001, N'El precio mínimo de venta no puede ser menor que el costo real del producto.', 1;
    UPDATE dbo.Producto SET nombre=@nombre, marca=@marca, presentacion=@presentacion, precio_costo=COALESCE(@precio_costo,0),
        precio_venta=@precio_venta, controla_lote=@controla_lote, stock_minimo=COALESCE(@stock_minimo,0), id_categoria=@id_categoria,
        precio_minimo_venta = COALESCE(@precio_minimo_venta, precio_minimo_venta)
    WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @id_producto;
END;
GO

/* ---------- Mejor promoción vigente para un producto (descuento por unidad) ---------- */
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
    -- PRO-02: ninguna promocion puede dejar el precio final por debajo del piso (minimo o costo)
    IF EXISTS (
        SELECT 1
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND (
                CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
    ) BEGIN
        DECLARE @prod2 NVARCHAR(150), @piso2 DECIMAL(12,2), @final2 DECIMAL(12,2);
        SELECT TOP (1) @prod2 = REPLACE(p.nombre, N'%', N'%%'),
                       @piso2 = CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo THEN p.precio_costo ELSE p.precio_minimo_venta END,
                       @final2 = CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END END
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND (
                CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
        ORDER BY p.nombre;
        DECLARE @msg2 NVARCHAR(400) = CONCAT(N'La promoción dejaría el precio de "', @prod2, N'" por debajo del mínimo autorizado (', @piso2, N').');
        THROW 50001, @msg2, 1;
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
    -- PRO-02: ninguna promocion puede dejar el precio final por debajo del piso (minimo o costo)
    IF EXISTS (
        SELECT 1
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE x.excluido = 0
          AND (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
    ) BEGIN
        DECLARE @prod3 NVARCHAR(150), @piso3 DECIMAL(12,2);
        SELECT TOP (1) @prod3 = REPLACE(p.nombre, N'%', N'%%'),
                       @piso3 = CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo THEN p.precio_costo ELSE p.precio_minimo_venta END
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE x.excluido = 0
          AND (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
        ORDER BY p.nombre;
        DECLARE @msg3 NVARCHAR(400) = CONCAT(N'La promoción dejaría el precio de "', @prod3, N'" por debajo del mínimo autorizado (', @piso3, N').');
        THROW 50001, @msg3, 1;
    END
    BEGIN TRAN;
        DELETE dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) SELECT @id_promocion, id_producto, excluido FROM #p;
    COMMIT;
END;
GO
