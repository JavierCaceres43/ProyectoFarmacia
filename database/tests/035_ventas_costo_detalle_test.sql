/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-05 (costo en detalle de venta)
   Caso 1: registrar venta guarda costo_unitario del lote.
   Caso 2: producto sin stock -> 50002.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO
DECLARE @admin INT, @ses INT, @venta INT, @n INT, @msg NVARCHAR(400);
BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ VTA-05: no existe admin.', 1;
    SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE id_usuario = @admin AND estado = N'Abierta' ORDER BY id_sesion DESC);
    IF @ses IS NULL THROW 51000, N'FALLÓ VTA-05: abra una sesión para el admin.', 1;

    BEGIN TRAN;
        EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses,
             @detalle = N'[{"id_producto":2,"cantidad":1,"descuento_manual":0}]';
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @admin);
        IF NOT EXISTS (SELECT 1 FROM dbo.DetalleVenta WHERE id_venta = @venta AND costo_unitario IS NOT NULL)
            THROW 51000, N'FALLÓ VTA-05 1a: costo_unitario debía quedar registrado.', 1;
        IF EXISTS (SELECT 1 FROM dbo.DetalleVenta d JOIN dbo.Lote l ON l.id_lote = d.id_lote JOIN dbo.Producto p ON p.id_producto = d.id_producto
                   WHERE d.id_venta = @venta AND d.costo_unitario <> COALESCE(l.costo_unitario, p.precio_costo))
            THROW 51000, N'FALLÓ VTA-05 1b: el costo debía coincidir con el del lote.', 1;
    ROLLBACK;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses,
                 @detalle = N'[{"id_producto":3,"cantidad":1,"descuento_manual":0}]';
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50002 THROW 51000, N'FALLÓ VTA-05 2a: producto sin stock debía fallar con 50002.', 1;
        IF CHARINDEX(N'Stock insuficiente', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ VTA-05 2b: mensaje inesperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VTA-05';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO