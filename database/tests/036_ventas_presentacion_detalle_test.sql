/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-06 (presentación en detalle de venta)
   Caso 1: registrar con presentación guarda id_presentacion y cantidad_base.
   Caso 2: presentación inexistente -> 50001.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO
DECLARE @admin INT, @ses INT, @pres INT, @venta INT, @n INT, @msg NVARCHAR(400), @json NVARCHAR(MAX);
BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE id_usuario = @admin AND estado = N'Abierta' ORDER BY id_sesion DESC);
    SET @pres = (SELECT TOP 1 id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = 2 AND factor = 1 AND estado = N'Habilitada');
    IF @admin IS NULL OR @ses IS NULL OR @pres IS NULL THROW 51000, N'FALLÓ VTA-06: faltan datos base.', 1;

    BEGIN TRAN;
        SET @json = N'[{"id_producto":2,"cantidad":2,"descuento_manual":0,"id_presentacion":' + CAST(@pres AS NVARCHAR(10)) + N'}]';
        EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses, @detalle = @json;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @admin);
        IF NOT EXISTS (SELECT 1 FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_presentacion = @pres AND cantidad_base = 2)
            THROW 51000, N'FALLÓ VTA-06 1a: presentación o cantidad_base incorrectos.', 1;
    ROLLBACK;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses,
                 @detalle = N'[{"id_producto":2,"cantidad":1,"descuento_manual":0,"id_presentacion":999999}]';
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ VTA-06 2a: debía fallar con 50001.', 1;
        IF ISNULL(@msg,N'') <> N'La presentación no existe o no pertenece al producto.'
            THROW 51000, N'FALLÓ VTA-06 2b: mensaje inesperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VTA-06';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO