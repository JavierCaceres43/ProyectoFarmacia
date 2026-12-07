/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-01 (CobroRevertido)
   Revertir un cobro de una venta pendiente deja una fila en CobroRevertido
   y elimina el cobro. Cubre motivo vacio (50001) y exito.
   Todo dentro de BEGIN TRAN ... ROLLBACK.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @ses INT, @venta INT, @cobro INT, @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ VTA-01: no existe el usuario admin.', 1;

    /* ---------- Caso 1: motivo vacio -> 50001 sin borrar el cobro ---------- */
    BEGIN TRAN;
        SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE id_caja = 1 AND estado = N'Abierta');
        IF @ses IS NULL
        BEGIN
            INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
            VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
            SET @ses = SCOPE_IDENTITY();
        END
        INSERT dbo.Venta(id_usuario, id_sesion, total, estado, condicion)
        VALUES (@admin, @ses, 10, N'Pendiente', N'Contado');
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.Cobro(id_venta, id_medio, id_sesion, monto) VALUES (@venta, 1, @ses, 10);
        SET @cobro = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Cobro_Revertir @id_cobro = @cobro, @motivo = N'', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ VTA-01 1a: motivo vacío debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El motivo es obligatorio.'
            THROW 51000, N'FALLÓ VTA-01 1b: mensaje inesperado para motivo vacío.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 2: exito -> fila en CobroRevertido y cobro borrado ---------- */
    BEGIN TRAN;
        SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE id_caja = 1 AND estado = N'Abierta');
        IF @ses IS NULL
        BEGIN
            INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
            VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
            SET @ses = SCOPE_IDENTITY();
        END
        INSERT dbo.Venta(id_usuario, id_sesion, total, estado, condicion)
        VALUES (@admin, @ses, 10, N'Pendiente', N'Contado');
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.Cobro(id_venta, id_medio, id_sesion, monto) VALUES (@venta, 1, @ses, 10);
        SET @cobro = SCOPE_IDENTITY();

        EXEC dbo.usp_Cobro_Revertir @id_cobro = @cobro, @motivo = N'Prueba VTA-01', @id_usuario = @admin;

        IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_cobro = @cobro)
            THROW 51000, N'FALLÓ VTA-01 2a: el cobro debía borrarse.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.CobroRevertido WHERE id_cobro = @cobro AND id_venta = @venta AND monto = 10 AND motivo = N'Prueba VTA-01' AND id_usuario = @admin)
            THROW 51000, N'FALLÓ VTA-01 2b: debía existir la fila de reversión.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE modulo = N'Ventas' AND accion = N'Cobro revertido en venta pendiente'
                        AND CHARINDEX(CAST(@venta AS NVARCHAR(20)), referencia) > 0)
            THROW 51000, N'FALLÓ VTA-01 2c: debía quedar historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VTA-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO