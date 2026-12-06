/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-08
   Concurrencia en el credito.

   Casos:
     a) Venta a credito dentro del limite -> confirmada y con CxC.
     b) Venta a credito que supera el limite -> 50004.
     c) Contrato: usp_Venta_Confirmar debe tomar UPDLOCK sobre Cliente
        ANTES de sumar la deuda; sin la migracion no lo hace (caso que
        demuestra la dependencia de la migracion).

   Todo en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos solo
   capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH externo
   con ROLLBACK y THROW. SET XACT_ABORT OFF (los procedimientos si lo
   tienen, por eso cada caso que falla va en su propio BEGIN TRAN con el
   ROLLBACK fuera del CATCH).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @vend INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @def NVARCHAR(MAX);
DECLARE @pUPDLOCK INT, @pAdeudado INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    SET @vend  = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'vendedora');
    IF @admin IS NULL OR @vend IS NULL THROW 51000, N'FALLÓ PRC-08: faltan usuarios de prueba.', 1;

    /* ---------- Caso a: venta a credito dentro del limite ---------- */
    BEGIN TRAN;
        DECLARE @cat INT = (SELECT TOP 1 id_categoria FROM dbo.Categoria);
        INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,estado,id_categoria)
        VALUES (N'PRC08 Prod A', N'Gen', N'Unidad', 1, 10, 1, 0, N'Habilitado', @cat);
        DECLARE @prodA INT = SCOPE_IDENTITY();
        INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad,cantidad_reservada,estado)
        VALUES (@prodA, N'PRC08-LA', DATEADD(DAY,30,CAST(SYSDATETIME() AS DATE)), 100, 2, N'Disponible');
        DECLARE @loteA INT = SCOPE_IDENTITY();
        INSERT dbo.Cliente(nombre,documento,limite_credito)
        VALUES (N'PRC08 Cliente A', N'DOC-PRC08-A', 100);
        DECLARE @cliA INT = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado)
        VALUES ((SELECT TOP 1 id_caja FROM dbo.Caja), @vend, 100, N'Abierta');
        DECLARE @sesA INT = SCOPE_IDENTITY();
        INSERT dbo.Venta(total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
        VALUES (20,0,N'Pendiente',N'Contado',@vend,@sesA,@cliA);
        DECLARE @ventaA INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
        VALUES (@ventaA,@prodA,@loteA,2,10,0,0);

        EXEC dbo.usp_Venta_Confirmar @id_venta = @ventaA, @id_usuario = @vend, @a_credito = 1;

        IF (SELECT estado FROM dbo.Venta WHERE id_venta = @ventaA) <> N'Confirmada'
            THROW 51000, N'FALLÓ PRC-08 a1: la venta dentro del limite debía confirmarse.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.CuentaPorCobrar WHERE id_venta = @ventaA AND saldo = 20)
            THROW 51000, N'FALLÓ PRC-08 a2: debía generarse la cuenta por cobrar por 20.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: supera el limite -> 50004 ---------- */
    BEGIN TRAN;
        DECLARE @prodB INT, @loteB INT, @cliB INT, @sesB INT, @ventaB INT;
        INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,estado,id_categoria)
        VALUES (N'PRC08 Prod B', N'Gen', N'Unidad', 1, 10, 1, 0, N'Habilitado', @cat);
        SET @prodB = SCOPE_IDENTITY();
        INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad,cantidad_reservada,estado)
        VALUES (@prodB, N'PRC08-LB', DATEADD(DAY,30,CAST(SYSDATETIME() AS DATE)), 100, 2, N'Disponible');
        SET @loteB = SCOPE_IDENTITY();
        INSERT dbo.Cliente(nombre,documento,limite_credito)
        VALUES (N'PRC08 Cliente B', N'DOC-PRC08-B', 10);
        SET @cliB = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado)
        VALUES ((SELECT TOP 1 id_caja FROM dbo.Caja), @vend, 100, N'Abierta');
        SET @sesB = SCOPE_IDENTITY();
        INSERT dbo.Venta(total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
        VALUES (20,0,N'Pendiente',N'Contado',@vend,@sesB,@cliB);
        SET @ventaB = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
        VALUES (@ventaB,@prodB,@loteB,2,10,0,0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Venta_Confirmar
             @id_venta = @ventaB, @id_usuario = @vend, @a_credito = 1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50004 THROW 51000, N'FALLÓ PRC-08 b1: debía rechazar por límite con 50004.', 1;
        IF CHARINDEX(N'La venta supera el límite de crédito del cliente.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-08 b2: mensaje de límite excedido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: contrato UPDLOCK sobre Cliente ---------- */
    BEGIN TRAN;
        SET @def = (SELECT definition FROM sys.sql_modules WHERE object_id = OBJECT_ID(N'dbo.usp_Venta_Confirmar'));
        SET @pUPDLOCK  = CHARINDEX(N'Cliente WITH (UPDLOCK)', ISNULL(@def,N''));
        SET @pAdeudado = CHARINDEX(N'DECLARE @adeudado', ISNULL(@def,N''));
        IF @pUPDLOCK = 0
            THROW 51000, N'FALLÓ PRC-08 c1: usp_Venta_Confirmar debe bloquear Cliente con UPDLOCK.', 1;
        IF @pAdeudado = 0 OR @pAdeudado < @pUPDLOCK
            THROW 51000, N'FALLÓ PRC-08 c2: la deuda debe sumarse después de tomar el UPDLOCK.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-08 (CONCURRENCIA EN CRÉDITO)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
