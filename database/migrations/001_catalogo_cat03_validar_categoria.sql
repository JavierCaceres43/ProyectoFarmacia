USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 001: CAT-03 - Modificar producto no valida la categoria
-- usp_Producto_Modificar debe aplicar la misma validacion que
-- usp_Producto_Registrar: la categoria debe existir y estar habilitada.
-- Idempotente: CREATE OR ALTER.
-- ============================================================

-- CU-09: los cambios de precio no alteran ventas pasadas (DetalleVenta guarda su precio_original)
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Modificar
    @id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4),
    @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT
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
    UPDATE dbo.Producto SET nombre=@nombre, marca=@marca, presentacion=@presentacion, precio_costo=COALESCE(@precio_costo,0),
        precio_venta=@precio_venta, controla_lote=@controla_lote, stock_minimo=COALESCE(@stock_minimo,0), id_categoria=@id_categoria
    WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @id_producto;
END;
GO
