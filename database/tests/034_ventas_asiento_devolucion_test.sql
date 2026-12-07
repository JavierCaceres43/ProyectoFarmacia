/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-03 (asiento de devolución)
   Caso 1: generar asiento de una devolución existente -> debe = haber.
   Caso 2: devolución inexistente -> 50001 "La devolución no existe.".
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO
DECLARE @admin INT, @dev INT, @asiento INT, @debe DECIMAL(14,2), @haber DECIMAL(14,2), @n INT, @msg NVARCHAR(400);
BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    SET @dev = (SELECT TOP 1 id_devolucion FROM dbo.DevolucionVenta ORDER BY id_devolucion);
    IF @admin IS NULL OR @dev IS NULL THROW 51000, N'FALLÓ VTA-03: ejecute rebuild.ps1 -ConPrueba.', 1;

    BEGIN TRAN;
        EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen = N'DevolucionVenta', @id_origen = @dev, @id_usuario = @admin, @devolver = 0;
        SET @asiento = (SELECT MAX(id_asiento) FROM dbo.Asiento WHERE tipo_origen = N'DevolucionVenta' AND id_origen = @dev);
        IF @asiento IS NULL THROW 51000, N'FALLÓ VTA-03 1a: no se generó el asiento.', 1;
        SET @debe = (SELECT total_debe FROM dbo.Asiento WHERE id_asiento = @asiento);
        SET @haber = (SELECT total_haber FROM dbo.Asiento WHERE id_asiento = @asiento);
        IF @debe <= 0 OR @debe <> @haber THROW 51000, N'FALLÓ VTA-03 1b: el asiento no cuadra.', 1;
        IF (SELECT COUNT(*) FROM dbo.DetalleAsiento WHERE id_asiento = @asiento) < 2
            THROW 51000, N'FALLÓ VTA-03 1c: el asiento debe tener al menos dos líneas.', 1;
    ROLLBACK;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen = N'DevolucionVenta', @id_origen = -1, @id_usuario = @admin, @devolver = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ VTA-03 2a: debía fallar con 50001.', 1;
        IF ISNULL(@msg,N'') <> N'La devolución no existe.' THROW 51000, N'FALLÓ VTA-03 2b: mensaje inesperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VTA-03';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO