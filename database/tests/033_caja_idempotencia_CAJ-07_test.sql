/* =====================================================================
   FARMACIA MAMAN - Prueba CAJ-07 (idempotencia de Caja)
   Casos (todos dentro de BEGIN TRAN ... ROLLBACK):
     1. Transferencia reenviada con la misma clave: mismos ids,
        reutilizado = 1, solo dos piernas en MovimientoBancario.
     2. Depósito desde caja reenviado con la misma clave: mismos ids,
        reutilizado = 1, un solo MovimientoCaja y un solo movimiento bancario.
     3. Reutilizar la clave de transferencia para un depósito falla con
        50001 y mensaje de negocio.
   SET XACT_ABORT OFF. Los CATCH internos solo capturan número y mensaje;
   el CATCH exterior revierte y relanza. No quedan datos.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @usuario INT;
DECLARE @err INT, @msg NVARCHAR(4000);
DECLARE @sufijo NVARCHAR(36) = REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N'');
DECLARE @clave_trans NVARCHAR(100) = N'CAJ07-TRANSFER-' + @sufijo;
DECLARE @clave_dep NVARCHAR(100) = N'CAJ07-DEP-' + @sufijo;
DECLARE @id_caja INT, @cta1 INT, @cta2 INT, @id_sesion INT;
DECLARE @salida1 INT, @entrada1 INT, @grupo1 UNIQUEIDENTIFIER, @salida2 INT, @entrada2 INT, @grupo2 UNIQUEIDENTIFIER;
DECLARE @reutiliza_trans BIT, @mov1 INT, @movcaja1 INT, @mov2 INT, @movcaja2 INT, @reutiliza_dep BIT;
DECLARE @piernas INT, @movs_caja INT, @movs_banc INT, @claves INT;
DECLARE @res TABLE(id_salida INT, id_entrada INT, id_grupo_transferencia UNIQUEIDENTIFIER, reutilizado BIT);
DECLARE @resdep TABLE(id_movimiento INT, id_movimiento_caja INT, reutilizado BIT);

BEGIN TRY
    BEGIN TRAN;
        -- Usuario temporal para no depender de sesiones abiertas de usuarios reales.
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, id_rol)
        VALUES (N'CAJ-07 prueba', N'caj07_' + @sufijo, N'x', N'Habilitado', 1);
        SET @usuario = SCOPE_IDENTITY();
        INSERT dbo.Caja(nombre) VALUES (N'CAJ-07 prueba');
        SET @id_caja = SCOPE_IDENTITY();
        INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable)
        VALUES (N'Banco CAJ-07 A', N'CAJ07-A', N'BOB', 2);
        SET @cta1 = SCOPE_IDENTITY();
        INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable)
        VALUES (N'Banco CAJ-07 B', N'CAJ07-B', N'BOB', 2);
        SET @cta2 = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@id_caja,@usuario,100);
        SET @id_sesion = SCOPE_IDENTITY();

        PRINT N'CAJ-07 1: transferencia con idempotencia';
        DELETE @res;
        INSERT @res EXEC dbo.usp_MovimientoBancario_Transferencia
            @id_cuenta_origen = @cta1, @id_cuenta_destino = @cta2, @monto = 25,
            @id_usuario = @usuario, @referencia = N'T031', @clave_idempotencia = @clave_trans;
        SELECT @salida1 = id_salida, @entrada1 = id_entrada, @grupo1 = id_grupo_transferencia FROM @res;
        IF @salida1 IS NULL OR @entrada1 IS NULL OR @grupo1 IS NULL
            THROW 51000, N'FALLÓ CAJ-07 1a: la primera transferencia no devolvió identificadores.', 1;

        DELETE @res;
        INSERT @res EXEC dbo.usp_MovimientoBancario_Transferencia
            @id_cuenta_origen = @cta1, @id_cuenta_destino = @cta2, @monto = 25,
            @id_usuario = @usuario, @referencia = N'T031', @clave_idempotencia = @clave_trans;
        SELECT @salida2 = id_salida, @entrada2 = id_entrada, @grupo2 = id_grupo_transferencia,
               @reutiliza_trans = reutilizado FROM @res;
        IF @salida2 <> @salida1 OR @entrada2 <> @entrada1 OR @grupo2 <> @grupo1
            THROW 51000, N'FALLÓ CAJ-07 1b: el reenvío debía devolver los mismos identificadores.', 1;
        IF @reutiliza_trans <> 1
            THROW 51000, N'FALLÓ CAJ-07 1c: el reenvío debía marcar reutilizado = 1.', 1;
        SET @piernas = (SELECT COUNT(*) FROM dbo.MovimientoBancario WHERE id_grupo_transferencia = @grupo1);
        IF @piernas <> 2
            THROW 51000, N'FALLÓ CAJ-07 1d: debía haber exactamente dos piernas de transferencia.', 1;

        PRINT N'CAJ-07 2: depósito desde caja con idempotencia';
        DELETE @resdep;
        INSERT @resdep EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja
            @id_cuenta = @cta1, @id_sesion = @id_sesion, @monto = 50,
            @id_usuario = @usuario, @clave_idempotencia = @clave_dep;
        SELECT @mov1 = id_movimiento, @movcaja1 = id_movimiento_caja FROM @resdep;
        IF @mov1 IS NULL OR @movcaja1 IS NULL
            THROW 51000, N'FALLÓ CAJ-07 2a: el primer depósito no devolvió identificadores.', 1;

        DELETE @resdep;
        INSERT @resdep EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja
            @id_cuenta = @cta1, @id_sesion = @id_sesion, @monto = 50,
            @id_usuario = @usuario, @clave_idempotencia = @clave_dep;
        SELECT @mov2 = id_movimiento, @movcaja2 = id_movimiento_caja, @reutiliza_dep = reutilizado FROM @resdep;
        IF @mov2 <> @mov1 OR @movcaja2 <> @movcaja1
            THROW 51000, N'FALLÓ CAJ-07 2b: el reenvío debía devolver los mismos identificadores.', 1;
        IF @reutiliza_dep <> 1
            THROW 51000, N'FALLÓ CAJ-07 2c: el reenvío debía marcar reutilizado = 1.', 1;
        SET @movs_caja = (SELECT COUNT(*) FROM dbo.MovimientoCaja WHERE id_sesion = @id_sesion);
        SET @movs_banc = (SELECT COUNT(*) FROM dbo.MovimientoBancario WHERE id_sesion = @id_sesion);
        IF @movs_caja <> 1 OR @movs_banc <> 1
            THROW 51000, N'FALLÓ CAJ-07 2d: el reenvío no debía crear otro egreso ni otro movimiento bancario.', 1;
        SET @claves = (SELECT COUNT(*) FROM dbo.MovimientoBancarioIdempotencia WHERE clave IN (@clave_trans, @clave_dep));
        IF @claves <> 2
            THROW 51000, N'FALLÓ CAJ-07 2e: debía haber exactamente dos claves de idempotencia.', 1;

        PRINT N'CAJ-07 3: clave reutilizada para otra operación';
        SET @err = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja
                @id_cuenta = @cta1, @id_sesion = @id_sesion, @monto = 10,
                @id_usuario = @usuario, @clave_idempotencia = @clave_trans;
        END TRY
        BEGIN CATCH
            SET @err = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

    IF @err <> 50001
        THROW 51000, N'FALLÓ CAJ-07 3a: la clave ajena debía fallar con 50001.', 1;
    IF CHARINDEX(N'ya se us', ISNULL(@msg,N'')) = 0
        THROW 51000, N'FALLÓ CAJ-07 3b: el mensaje debía indicar que la clave ya se usó.', 1;

    PRINT N'PRUEBAS COMPLETADAS CAJ-07';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO