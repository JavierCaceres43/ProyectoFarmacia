USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 031: arreglo del aviso de stock al deshabilitar producto.
-- Misma firma que la migracion 021.
-- - Ventas pendientes: se cuentan con COUNT(DISTINCT v.id_venta); siempre bloquean.
-- - Stock: se cuenta SUM(Lote.cantidad) de TODOS los lotes y se avisa con
--   50002 (no 50001), sin mencionar nombres de parametros.
-- - El aviso llega al frontend como HTTP 409 / codigo 50002 para que la
--   pantalla pueda pedir la confirmacion al usuario.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Producto_Deshabilitar
    @id_producto INT, @id_usuario INT, @confirmar_con_stock BIT = 0
AS BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    DECLARE @ventas_pendientes INT = (
        SELECT COUNT(DISTINCT v.id_venta)
        FROM dbo.Venta v
        JOIN dbo.DetalleVenta dv ON dv.id_venta = v.id_venta
        WHERE dv.id_producto = @id_producto AND v.estado = N'Pendiente'
    );
    IF @ventas_pendientes > 0
    BEGIN
        DECLARE @msg NVARCHAR(2048) = CONCAT(N'No se puede deshabilitar el producto: tiene ', @ventas_pendientes, N' venta(s) pendiente(s). Anúlelas o confírmelas primero.');
        THROW 50001, @msg, 1;
    END;

    DECLARE @stock_total INT = COALESCE((SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @id_producto), 0);
    DECLARE @ref NVARCHAR(200) = CAST(@id_producto AS NVARCHAR(20));
    IF @stock_total > 0 AND @confirmar_con_stock = 0
    BEGIN
        SET @msg = CONCAT(N'El producto tiene ', @stock_total, N' unidad(es) en stock. Confirme que desea deshabilitarlo de todos modos.');
        THROW 50002, @msg, 1;
    END;

    BEGIN TRAN;
        UPDATE dbo.Producto SET estado = N'Deshabilitado' WHERE id_producto = @id_producto;
        IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;

        IF @confirmar_con_stock = 1 AND @stock_total > 0
            SET @ref = LEFT(CONCAT(N'Producto ', @id_producto, N': deshabilitado con ', @stock_total, N' unidades en stock'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto deshabilitado', @ref;
    COMMIT;
END;
GO
