/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-05
   Consultas de saldo devuelven vacio si el id no existe.
   usp_Proveedor_ConsultarSaldo y usp_Cliente_ConsultarSaldo deben
   verificar la existencia del id y lanzar 50001 con el mensaje del
   resto del sistema; con un id valido deben seguir devolviendo la fila.

   Casos:
     a) Cliente existente: devuelve 1 fila con saldo 0 y credito
        disponible igual al limite.
     b) Cliente inexistente (999999): 50001 "El cliente no existe.".
     c) Proveedor existente: devuelve 1 fila con saldo 0 y compras 0.
     d) Proveedor inexistente (999999): 50001 "El proveedor no existe.".
     e) Usuario sin permiso (-1): 50003 en ambos, incluso con un id
        inexistente (el permiso se valida antes que la existencia).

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
DECLARE @cli INT, @prov INT;
DECLARE @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-05: no existe el usuario admin.', 1;

    /* ---------- Caso a: cliente existente ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_a (id_cliente INT);
        INSERT INTO #res_a (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC05 Cliente', @documento = N'DOC-PRC05-C',
             @limite_credito = 100, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_a);
        DROP TABLE #res_a;

        CREATE TABLE #tmp_a (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            limite_credito DECIMAL(12,2), saldo_adeudado DECIMAL(14,2),
            credito_disponible DECIMAL(14,2));
        INSERT INTO #tmp_a
        EXEC dbo.usp_Cliente_ConsultarSaldo @id_cliente = @cli, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #tmp_a) <> 1
            THROW 51000, N'FALLÓ PRC-05 a1: el cliente existente debía devolver una fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_a
                       WHERE id_cliente = @cli AND saldo_adeudado = 0 AND credito_disponible = 100)
            THROW 51000, N'FALLÓ PRC-05 a2: el saldo del cliente no es el esperado.', 1;
        DROP TABLE #tmp_a;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: cliente inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_ConsultarSaldo @id_cliente = 999999, @id_usuario_consulta = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-05 b1: cliente inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El cliente no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-05 b2: mensaje de cliente inexistente no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: proveedor existente ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_c (id_proveedor INT);
        INSERT INTO #res_c (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'PRC05 Proveedor', @nit = N'NIT-PRC05', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM #res_c);
        DROP TABLE #res_c;

        CREATE TABLE #tmp_c (
            id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            saldo_por_pagar DECIMAL(14,2), compras INT);
        INSERT INTO #tmp_c
        EXEC dbo.usp_Proveedor_ConsultarSaldo @id_proveedor = @prov, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #tmp_c) <> 1
            THROW 51000, N'FALLÓ PRC-05 c1: el proveedor existente debía devolver una fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_c
                       WHERE id_proveedor = @prov AND saldo_por_pagar = 0 AND compras = 0)
            THROW 51000, N'FALLÓ PRC-05 c2: el saldo del proveedor no es el esperado.', 1;
        DROP TABLE #tmp_c;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: proveedor inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_ConsultarSaldo @id_proveedor = 999999, @id_usuario_consulta = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-05 d1: proveedor inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El proveedor no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-05 d2: mensaje de proveedor inexistente no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: sin permiso -> 50003 antes de la existencia ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_ConsultarSaldo @id_cliente = 999999, @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-05 e1: sin permiso debía fallar con 50003 (cliente).', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_ConsultarSaldo @id_proveedor = 999999, @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-05 e2: sin permiso debía fallar con 50003 (proveedor).', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-05 (SALDO CON ID INEXISTENTE)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
