/* =====================================================================
   FARMACIA MAMAN - Prueba CONT-01
   Casos:
     1. Cerrar un periodo dos veces: la segunda falla con 50001 y el
        mensaje existente ("ya está cerrado"); una sola fila de historial
        con la referencia = id_periodo.
     2. Bloquear una cuenta dos veces: la segunda falla con 50001 y
        "ya está bloqueada"; una sola fila de historial.
     3. Configurar dos veces el mismo modelo con líneas idénticas:
        no se crea otra versión y se devuelve el id_modelo existente.
     4. Revertir un asiento dos veces: la segunda falla con 50001 de
        negocio (no 2627 ni 500) y no se crea otra reversión.

   SET XACT_ABORT OFF en la prueba. Cada caso usa BEGIN TRAN ... ROLLBACK.
   Los CATCH internos solo capturan ERROR_NUMBER() y ERROR_MESSAGE();
   el ROLLBACK de los casos con XACT_ABORT ON va FUERA del CATCH.
   El CATCH exterior revierte y relanza. Los mensajes se verifican con
   CHARINDEX. No se dejan datos.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT;
DECLARE @err INT, @msg NVARCHAR(4000);
DECLARE @anio SMALLINT = 2097, @mes TINYINT = 3, @id_periodo INT;
DECLARE @hist_before INT, @hist_after1 INT;
DECLARE @codigo NVARCHAR(20) = N'CONT01-BLOQ', @id_cuenta INT;
DECLARE @id_cuenta_modelo INT, @lineas NVARCHAR(MAX), @id_modelo1 INT, @id_modelo2 INT;
DECLARE @versiones_antes INT, @versiones_despues INT;
DECLARE @hist_modelo_antes INT, @hist_modelo_despues INT;
DECLARE @cta_debe INT, @cta_haber INT, @per_asiento INT, @id_asiento INT, @reversiones INT;
DECLARE @res TABLE(id_modelo INT, version INT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ CONT-01: no existe el usuario admin.', 1;

    SET @cta_debe = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'1.1.1');
    SET @cta_haber = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'4.1.1');
    IF @cta_debe IS NULL OR @cta_haber IS NULL THROW 51000, N'FALLÓ CONT-01: faltan las cuentas sembradas 1.1.1 o 4.1.1.', 1;

    /* ---------- Caso 1: cerrar dos veces -> 50001, mensaje y una sola fila de historial ---------- */
    PRINT N'CONT-01 1: cerrar periodo dos veces';
    BEGIN TRAN;
        INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio);
        SET @id_periodo = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Contabilidad' AND accion = N'Periodo cerrado'
                              AND referencia = CAST(@id_periodo AS NVARCHAR(20)));
        EXEC dbo.usp_PeriodoContable_Cerrar @anio = @anio, @mes = @mes, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.PeriodoContable WHERE id_periodo = @id_periodo) <> N'Cerrado'
            THROW 51000, N'FALLÓ CONT-01 1a: el periodo debía quedar Cerrado.', 1;
        SET @hist_after1 = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Contabilidad' AND accion = N'Periodo cerrado'
                              AND referencia = CAST(@id_periodo AS NVARCHAR(20)));
        IF @hist_after1 <> @hist_before + 1
            THROW 51000, N'FALLÓ CONT-01 1b: debía registrarse una sola fila de historial.', 1;
        IF @hist_after1 <> 1
            THROW 51000, N'FALLÓ CONT-01 1c: la referencia del historial debía ser el id_periodo.', 1;

        SET @err = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_PeriodoContable_Cerrar @anio = @anio, @mes = @mes, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @err = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

    IF @err <> 50001
        THROW 51000, N'FALLÓ CONT-01 1d: el segundo cierre debía fallar con 50001.', 1;
    IF CHARINDEX(N'ya está cerrado', ISNULL(@msg,N'')) = 0
        THROW 51000, N'FALLÓ CONT-01 1e: el mensaje debía indicar que el periodo ya está cerrado.', 1;
    IF @hist_after1 <> @hist_before + 1
        THROW 51000, N'FALLÓ CONT-01 1f: no debía registrarse una segunda fila de historial.', 1;

    /* ---------- Caso 2: bloquear dos veces -> 50001 "ya está bloqueada" ---------- */
    PRINT N'CONT-01 2: bloquear cuenta dos veces';
    BEGIN TRAN;
        EXEC dbo.usp_CuentaContable_Registrar @codigo = @codigo, @nombre = N'CONT-01 cuenta',
             @tipo = N'Activo', @naturaleza = N'Deudora', @id_usuario = @admin;
        SET @id_cuenta = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = @codigo);
        IF @id_cuenta IS NULL THROW 51000, N'FALLÓ CONT-01 2a: no se pudo crear la cuenta de prueba.', 1;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Contabilidad' AND accion = N'Cuenta contable bloqueada'
                              AND referencia = CAST(@id_cuenta AS NVARCHAR(20)));
        EXEC dbo.usp_CuentaContable_Bloquear @id_cuenta = @id_cuenta, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta) <> N'Bloqueada'
            THROW 51000, N'FALLÓ CONT-01 2b: la cuenta debía quedar Bloqueada.', 1;
        SET @hist_after1 = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Contabilidad' AND accion = N'Cuenta contable bloqueada'
                              AND referencia = CAST(@id_cuenta AS NVARCHAR(20)));
        IF @hist_after1 <> @hist_before + 1
            THROW 51000, N'FALLÓ CONT-01 2c: debía registrarse una sola fila de historial.', 1;
        IF @hist_after1 <> 1
            THROW 51000, N'FALLÓ CONT-01 2d: la referencia del historial debía ser el id_cuenta.', 1;

        SET @err = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_CuentaContable_Bloquear @id_cuenta = @id_cuenta, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @err = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

    IF @err <> 50001
        THROW 51000, N'FALLÓ CONT-01 2e: el segundo bloqueo debía fallar con 50001.', 1;
    IF CHARINDEX(N'ya está bloqueada', ISNULL(@msg,N'')) = 0
        THROW 51000, N'FALLÓ CONT-01 2f: el mensaje debía indicar que la cuenta ya está bloqueada.', 1;
    IF @hist_after1 <> @hist_before + 1
        THROW 51000, N'FALLÓ CONT-01 2g: no debía registrarse una segunda fila de historial.', 1;

    /* ---------- Caso 3: configurar el mismo modelo dos veces -> sin nueva versión ---------- */
    PRINT N'CONT-01 3: configurar modelo idéntico dos veces';
    BEGIN TRAN;
        EXEC dbo.usp_CuentaContable_Registrar @codigo = N'CONT01-MOV', @nombre = N'CONT-01 modelo',
             @tipo = N'Gasto', @naturaleza = N'Deudora', @id_usuario = @admin;
        SET @id_cuenta_modelo = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'CONT01-MOV');
        IF @id_cuenta_modelo IS NULL THROW 51000, N'FALLÓ CONT-01 3a: no se pudo crear la cuenta del modelo.', 1;

        SET @lineas = N'[{"id_cuenta":' + CAST(@id_cuenta_modelo AS NVARCHAR(10))
                    + N',"lado":"D","base":"IMPORTE"},{"id_cuenta":null,"lado":"H","base":"IMPORTE"}]';

        DELETE @res;
        INSERT @res EXEC dbo.usp_ModeloContable_Configurar N'Gasto', @lineas, @admin;
        SET @id_modelo1 = (SELECT id_modelo FROM @res);
        IF @id_modelo1 IS NULL THROW 51000, N'FALLÓ CONT-01 3b: la primera configuración no devolvió id_modelo.', 1;

        EXEC dbo.usp_ModeloContable_Activar @id_modelo = @id_modelo1, @id_usuario = @admin;
        SET @versiones_antes = (SELECT COUNT(*) FROM dbo.ModeloContable WHERE tipo_operacion = N'Gasto');
        SET @hist_modelo_antes = (SELECT COUNT(*) FROM dbo.HistorialActividad
                                  WHERE modulo = N'Contabilidad' AND accion = N'Modelo contable configurado'
                                    AND referencia = CAST(@id_modelo1 AS NVARCHAR(20)));

        DELETE @res;
        INSERT @res EXEC dbo.usp_ModeloContable_Configurar N'Gasto', @lineas, @admin;
        SET @id_modelo2 = (SELECT id_modelo FROM @res);
        SET @versiones_despues = (SELECT COUNT(*) FROM dbo.ModeloContable WHERE tipo_operacion = N'Gasto');
        SET @hist_modelo_despues = (SELECT COUNT(*) FROM dbo.HistorialActividad
                                    WHERE modulo = N'Contabilidad' AND accion = N'Modelo contable configurado'
                                      AND referencia = CAST(@id_modelo1 AS NVARCHAR(20)));
    ROLLBACK;

    IF @id_modelo2 <> @id_modelo1
        THROW 51000, N'FALLÓ CONT-01 3c: la configuración idéntica debía devolver el id_modelo existente.', 1;
    IF @versiones_despues <> @versiones_antes
        THROW 51000, N'FALLÓ CONT-01 3d: no debía crearse una versión nueva.', 1;
    IF @hist_modelo_despues <> @hist_modelo_antes
        THROW 51000, N'FALLÓ CONT-01 3e: no debía registrarse historial de una nueva versión.', 1;

    /* ---------- Caso 4: revertir dos veces -> 50001 controlado, no 2627/500 ---------- */
    PRINT N'CONT-01 4: revertir asiento dos veces';
    BEGIN TRAN;
        INSERT dbo.PeriodoContable(mes,anio) VALUES (12,2099);
        SET @per_asiento = SCOPE_IDENTITY();

        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
        VALUES (CAST('20991231' AS DATE),100,100,N'Ajuste',90001,N'CONT-01 asiento de prueba',@per_asiento);
        SET @id_asiento = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
            (@id_asiento,@cta_debe,100,0),(@id_asiento,@cta_haber,0,100);

        EXEC dbo.usp_Asiento_Revertir @id_asiento = @id_asiento, @motivo = N'CONT-01 reversión', @id_usuario = @admin;
        SET @reversiones = (SELECT COUNT(*) FROM dbo.Asiento WHERE tipo_origen = N'Reversion' AND id_origen = @id_asiento);
        IF @reversiones <> 1
            THROW 51000, N'FALLÓ CONT-01 4a: debía crearse una sola reversión.', 1;
        IF (SELECT estado FROM dbo.Asiento WHERE id_asiento = @id_asiento) <> N'Revertido'
            THROW 51000, N'FALLÓ CONT-01 4b: el asiento original debía quedar Revertido.', 1;

        SET @err = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Asiento_Revertir @id_asiento = @id_asiento, @motivo = N'CONT-01 segunda reversión', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @err = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

    IF @err <> 50001
        THROW 51000, N'FALLÓ CONT-01 4c: la segunda reversión debía fallar con 50001 (no 2627 ni 500).', 1;
    IF CHARINDEX(N'Solo se puede revertir', ISNULL(@msg,N'')) = 0
        THROW 51000, N'FALLÓ CONT-01 4d: el mensaje de negocio no es el esperado.', 1;
    IF @reversiones <> 1
        THROW 51000, N'FALLÓ CONT-01 4e: no debía crearse una segunda reversión.', 1;

    PRINT N'PRUEBAS COMPLETADAS CONT-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO