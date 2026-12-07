/* =====================================================================
   FARMACIA MAMAN - Prueba VTA-02 (Saldo a favor)
   Caso 1: cobro con saldo a favor descuenta el saldo y crea el cobro.
   Caso 2: monto mayor al saldo -> 50001.
   Caso 3: saldo de otro cliente -> 50001.
   Todo dentro de BEGIN TRAN ... ROLLBACK.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO
DECLARE @admin INT, @ses INT, @cliente INT, @otro INT, @medio INT;
DECLARE @venta INT, @saldo INT, @n INT, @msg NVARCHAR(400);
BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    SET @cliente = (SELECT TOP 1 id_cliente FROM dbo.Cliente WHERE estado = N'Habilitado');
    SET @otro = (SELECT TOP 1 id_cliente FROM dbo.Cliente WHERE id_cliente <> @cliente);
    SET @medio = (SELECT TOP 1 id_medio FROM dbo.MedioPago WHERE tipo = N'SaldoFavor' AND estado = N'Habilitado');
    IF @admin IS NULL OR @cliente IS NULL OR @medio IS NULL THROW 51000, N'FALLÓ VTA-02: faltan datos base.', 1;
    SET @ses = (SELECT TOP 1 id_sesion FROM dbo.SesionCaja WHERE estado = N'Abierta');
    IF @ses IS NULL THROW 51000, N'FALLÓ VTA-02: abra una sesión de caja.', 1;

    /* ---------- Caso 1: consumo correcto ---------- */
    BEGIN TRAN;
        INSERT dbo.Venta(id_usuario,id_sesion,id_cliente,total,estado,condicion)
        VALUES (@admin,@ses,@cliente,10,N'Pendiente',N'Contado');
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.SaldoFavorCliente(id_cliente,monto,saldo,estado)
        VALUES (@cliente,10,10,N'Vigente');
        SET @saldo = SCOPE_IDENTITY();
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = 6,
             @id_usuario = @admin, @id_saldo = @saldo;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @venta AND id_medio = @medio AND monto = 6)
            THROW 51000, N'FALLÓ VTA-02 1a: debía crearse el cobro.', 1;
        IF (SELECT saldo FROM dbo.SaldoFavorCliente WHERE id_saldo = @saldo) <> 4
            THROW 51000, N'FALLÓ VTA-02 1b: el saldo debía quedar en 4.', 1;
        IF (SELECT estado FROM dbo.SaldoFavorCliente WHERE id_saldo = @saldo) <> N'Vigente'
            THROW 51000, N'FALLÓ VTA-02 1c: el saldo debía seguir Vigente.', 1;
    ROLLBACK;

    /* ---------- Caso 2: monto mayor al saldo -> 50001 ---------- */
    BEGIN TRAN;
        INSERT dbo.Venta(id_usuario,id_sesion,id_cliente,total,estado,condicion)
        VALUES (@admin,@ses,@cliente,10,N'Pendiente',N'Contado');
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.SaldoFavorCliente(id_cliente,monto,saldo,estado) VALUES (@cliente,5,5,N'Vigente');
        SET @saldo = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = 6,
                 @id_usuario = @admin, @id_saldo = @saldo;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ VTA-02 2a: debía fallar con 50001.', 1;
        IF ISNULL(@msg,N'') <> N'El cobro supera el saldo a favor.'
            THROW 51000, N'FALLÓ VTA-02 2b: mensaje inesperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 3: saldo de otro cliente -> 50001 ---------- */
    IF @otro IS NOT NULL
    BEGIN
        BEGIN TRAN;
            INSERT dbo.Venta(id_usuario,id_sesion,id_cliente,total,estado,condicion)
            VALUES (@admin,@ses,@cliente,10,N'Pendiente',N'Contado');
            SET @venta = SCOPE_IDENTITY();
            INSERT dbo.SaldoFavorCliente(id_cliente,monto,saldo,estado) VALUES (@otro,10,10,N'Vigente');
            SET @saldo = SCOPE_IDENTITY();
            SET @n = 0; SET @msg = NULL;
            BEGIN TRY
                EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = 5,
                     @id_usuario = @admin, @id_saldo = @saldo;
            END TRY
            BEGIN CATCH
                SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
                IF XACT_STATE() <> 0 ROLLBACK;
            END CATCH
            IF @n <> 50001 THROW 51000, N'FALLÓ VTA-02 3a: debía fallar con 50001.', 1;
            IF ISNULL(@msg,N'') <> N'El saldo a favor no pertenece al cliente de la venta.'
                THROW 51000, N'FALLÓ VTA-02 3b: mensaje inesperado.', 1;
        IF @@TRANCOUNT > 0 ROLLBACK;
    END

    PRINT N'PRUEBAS COMPLETADAS VTA-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO