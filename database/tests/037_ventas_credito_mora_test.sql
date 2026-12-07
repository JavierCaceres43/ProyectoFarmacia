/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-07 (mora y plazo por cliente)
   Caso 1: cliente con deuda vencida -> confirmar a crédito falla 50004.
   Caso 2: sin mora, el vencimiento usa Cliente.dias_credito.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO
DECLARE @admin INT, @ses INT, @cliente INT, @ventaA INT, @ventaB INT, @ventaC INT;
DECLARE @n INT, @msg NVARCHAR(400), @ven DATE;
BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE id_usuario = @admin AND estado = N'Abierta' ORDER BY id_sesion DESC);
    SET @cliente = (SELECT TOP 1 id_cliente FROM dbo.Cliente WHERE estado = N'Habilitado' AND limite_credito >= 10);
    IF @admin IS NULL OR @ses IS NULL OR @cliente IS NULL THROW 51000, N'FALLÓ VTA-07: faltan datos base.', 1;

    /* ---------- Caso 1: mora ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses, @id_cliente = @cliente,
             @detalle = N'[{"id_producto":2,"cantidad":1,"descuento_manual":0}]';
        SET @ventaA = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @admin);
        INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
        VALUES (@cliente,@ventaA,1,1,DATEADD(DAY,-1,CAST(SYSDATETIME() AS DATE)),N'Vencida');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses, @id_cliente = @cliente,
             @detalle = N'[{"id_producto":2,"cantidad":1,"descuento_manual":0}]';
        SET @ventaB = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @admin AND id_venta <> @ventaA);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Venta_Confirmar @id_venta = @ventaB, @id_usuario = @admin, @a_credito = 1;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50004 THROW 51000, N'FALLÓ VTA-07 1a: mora debía fallar con 50004.', 1;
        IF ISNULL(@msg,N'') <> N'El cliente tiene deudas vencidas; no se puede vender a crédito.'
            THROW 51000, N'FALLÓ VTA-07 1b: mensaje inesperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 2: plazo por cliente ---------- */
    BEGIN TRAN;
        UPDATE dbo.Cliente SET dias_credito = 7 WHERE id_cliente = @cliente;
        EXEC dbo.usp_Venta_Registrar @id_usuario = @admin, @id_sesion = @ses, @id_cliente = @cliente,
             @detalle = N'[{"id_producto":2,"cantidad":1,"descuento_manual":0}]';
        SET @ventaC = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @admin);
        EXEC dbo.usp_Venta_Confirmar @id_venta = @ventaC, @id_usuario = @admin, @a_credito = 1;
        SET @ven = (SELECT vencimiento FROM dbo.CuentaPorCobrar WHERE id_venta = @ventaC);
        IF @ven <> DATEADD(DAY,7,CAST(SYSDATETIME() AS DATE))
            THROW 51000, N'FALLÓ VTA-07 2a: el vencimiento debía usar dias_credito del cliente.', 1;
        IF (SELECT estado FROM dbo.Venta WHERE id_venta = @ventaC) <> N'Confirmada'
            THROW 51000, N'FALLÓ VTA-07 2b: la venta debía quedar Confirmada.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VTA-07';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO