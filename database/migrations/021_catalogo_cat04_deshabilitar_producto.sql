USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 021: CAT-04 - deshabilitar producto con stock o ventas pendientes.
-- En usp_Producto_Deshabilitar:
--   - si existe una Venta Pendiente con el producto, THROW 50001 (bloqueo inmediato);
--   - si hay stock (SUM(Lote.cantidad) > 0) y @confirmar_con_stock = 0, THROW 50001
--     avisando la cantidad disponible;
--   - si @confirmar_con_stock = 1, permite deshabilitar a pesar del stock.
--   - se agrega el parametro opcional @confirmar_con_stock BIT = 0 al final; la
--     firma no cambia en los parametros existentes.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Producto_Deshabilitar
    @id_producto INT, @id_usuario INT, @confirmar_con_stock BIT = 0
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    IF EXISTS (
        SELECT 1 FROM dbo.DetalleVenta dv
        JOIN dbo.Venta v ON v.id_venta = dv.id_venta
        WHERE dv.id_producto = @id_producto AND v.estado = N'Pendiente'
    )
        THROW 50001, N'No se puede deshabilitar el producto: tiene ventas pendientes.', 1;

    DECLARE @stock INT = COALESCE((SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @id_producto), 0);
    IF @stock > 0 AND @confirmar_con_stock = 0
    BEGIN
        DECLARE @msg_stock NVARCHAR(200) = N'El producto tiene stock disponible (' + CAST(@stock AS NVARCHAR(20)) + N' unidades). Confirme con @confirmar_con_stock = 1 para deshabilitar.';
        THROW 50001, @msg_stock, 1;
    END;

    UPDATE dbo.Producto SET estado = N'Deshabilitado' WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;

    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto deshabilitado', @id_producto;
END;
GO
