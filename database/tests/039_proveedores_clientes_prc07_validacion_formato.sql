/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-07
   Validacion de formato (NIT del proveedor y documento del cliente).

   Casos:
     a) Proveedor con NIT con caracteres invalidos -> 50001
        "El NIT del proveedor solo admite letras, numeros y guiones.".
     b) Cliente con documento con caracteres invalidos -> 50001
        "El documento del cliente solo admite letras, numeros y guiones.".
     d) Proveedor con NIT valido -> alta exitosa (caso que funciona).

   Todo en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos solo
   capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH externo
   con ROLLBACK y THROW. No se usa SET XACT_ABORT ON (los procedimientos
   si lo tienen, por eso cada caso que falla va en su propio BEGIN TRAN
   con el ROLLBACK fuera del CATCH).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT;
DECLARE @idprov Int;
DECLARE @n Int, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-07: no existe el usuario admin.', 1;

    /* ---------- Caso a: NIT con caracteres invalidos -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'PRC07 Proveedor', @nit = N'NIT 07 ABC', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-07 a1: NIT con caracteres invalidos debía fallar con 50001.', 1;
        IF CHARINDEX(N'El NIT del proveedor solo admite letras, numeros y guiones.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-07 a2: mensaje de NIT inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: documento con caracteres invalidos -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC07 Cliente', @documento = N'DOC 07 X', @limite_credito = 0, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-07 b1: documento con caracteres inválidos debía fallar con 50001.', 1;
        IF CHARINDEX(N'El documento del cliente solo admite letras, numeros y guiones.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-07 b2: mensaje de documento inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: NIT valido -> alta exitosa ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_p (id_proveedor Int);
        INSERT INTO #res_p (id_proveedor) EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'PRC07 Proveedor', @nit = N'123456789', @id_usuario = @admin;
        SET @idprov = (SELECT id_proveedor FROM #res_p);
        DROP TABLE #res_p;
        IF @idprov IS NULL THROW 51000, N'FALLÓ PRC-07 d1: el proveedor con NIT valido no se registro.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-07 (VALIDACION DE FORMATO)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
