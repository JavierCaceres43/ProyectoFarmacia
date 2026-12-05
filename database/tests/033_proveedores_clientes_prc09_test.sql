/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-09 (Cliente)
   usp_Cliente_Registrar/Modificar/Listar con datos de contacto,
   tipo de documento y plazo.

   Casos:
     a) Registrar con todos los campos: se guardan recortados y el tipo
        de documento se normaliza a mayusculas.
     b) Registrar con la firma antigua (nombre, documento, id_usuario)
        sigue funcionando y deja el plazo en NULL.
     c) nombre vacio, documento vacio, tipo de documento invalido,
        dias_credito -1 y correo invalido: 50001 con el mensaje esperado.
     d) documento repetido: 50001.
     e) Modificar con NULL conserva contacto, tipo y plazo; con '' borra;
        con dias_credito 0 lo asigna.
     f) Listar devuelve las columnas nuevas y los valores guardados.
     g) Historial: Registrar y Modificar dejan fila; la referencia de
        Modificar incluye "datos de contacto actualizados".
     h) Usuario inexistente (id -1): 50003 en Registrar, Modificar y Listar.

   Todo en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos solo
   capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH externo
   con ROLLBACK y THROW. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT;
DECLARE @cli INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hist_before INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-09: no existe el usuario admin.', 1;

    /* ---------- Caso a: registrar con todos los campos ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_a (id_cliente INT);
        INSERT INTO #res_a (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'  Cliente PRC09 A  ', @documento = N'  DOC-PRC09-A  ',
             @limite_credito = 250, @id_usuario = @admin,
             @tipo_documento = N'ci', @complemento = N'  1A  ',
             @razon_social = N'  Razon A  ', @telefono = N'  70000000  ',
             @direccion = N'  Calle 1  ', @correo = N'  a@b.com  ',
             @dias_credito = 15;
        SET @cli = (SELECT id_cliente FROM #res_a);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-09 a1: no se conservó id_cliente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND nombre = N'Cliente PRC09 A'
                         AND documento = N'DOC-PRC09-A' AND limite_credito = 250
                         AND tipo_documento = N'CI' AND complemento = N'1A'
                         AND razon_social = N'Razon A' AND telefono = N'70000000'
                         AND direccion = N'Calle 1' AND correo = N'a@b.com'
                         AND dias_credito = 15)
            THROW 51000, N'FALLÓ PRC-09 a2: los campos no se guardaron recortados.', 1;
        DROP TABLE #res_a;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: firma antigua sigue funcionando ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_b (id_cliente INT);
        INSERT INTO #res_b (id_cliente)
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente Firma Antigua', @documento = N'DOC-FA', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_b);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-09 b1: la firma antigua no funcionó.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND nombre = N'Cliente Firma Antigua'
                         AND documento = N'DOC-FA' AND limite_credito = 0
                         AND tipo_documento IS NULL AND dias_credito IS NULL)
            THROW 51000, N'FALLÓ PRC-09 b2: los datos por defecto no son los esperados.', 1;
        DROP TABLE #res_b;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: validaciones 50001 ---------- */
    /* nombre vacio */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'   ', @documento = N'DOC-C1', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c1: nombre vacío debía fallar con 50001.', 1;
        IF CHARINDEX(N'El nombre del cliente no puede estar vacío.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c2: mensaje de nombre vacío no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* documento vacio */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente C2', @documento = N'   ', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c3: documento vacío debía fallar con 50001.', 1;
        IF CHARINDEX(N'El documento del cliente no puede estar vacío.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c4: mensaje de documento vacío no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* tipo de documento invalido */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente C5', @documento = N'DOC-C5', @id_usuario = @admin, @tipo_documento = N'RUC'; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c5: tipo inválido debía fallar con 50001.', 1;
        IF CHARINDEX(N'El tipo de documento debe ser CI, NIT, CEX, PAS u OTRO.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c6: mensaje de tipo inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* dias_credito -1 */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente C7', @documento = N'DOC-C7', @id_usuario = @admin, @dias_credito = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c7: días -1 debía fallar con 50001.', 1;
        IF CHARINDEX(N'Los días de crédito no pueden ser negativos.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c8: mensaje de días negativos no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* correo invalido */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente C9', @documento = N'DOC-C9', @id_usuario = @admin, @correo = N'sin-arroba'; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c9: correo inválido debía fallar con 50001.', 1;
        IF CHARINDEX(N'El correo electrónico no tiene un formato válido.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c10: mensaje de correo inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: documento repetido ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente Dup 1', @documento = N'DOC-DUP', @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente Dup 2', @documento = N'DOC-DUP', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 d1: documento repetido debía fallar con 50001.', 1;
        IF CHARINDEX(N'Ya existe un cliente con ese documento.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 d2: mensaje de documento duplicado no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: Modificar NULL conserva, '' borra, 0 asigna ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_e (id_cliente INT);
        INSERT INTO #res_e (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'Cliente Mod', @documento = N'DOC-MOD', @limite_credito = 100,
             @id_usuario = @admin, @tipo_documento = N'CI', @complemento = N'2B',
             @razon_social = N'Razon Mod', @telefono = N'123',
             @direccion = N'Dir X', @correo = N'x@y.com', @dias_credito = 7;
        SET @cli = (SELECT id_cliente FROM #res_e);
        DROP TABLE #res_e;

        -- NULL conserva todo
        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'Cliente Mod 2', @documento = N'DOC-MOD',
             @limite_credito = 100, @id_usuario = @admin,
             @tipo_documento = NULL, @complemento = NULL, @razon_social = NULL,
             @telefono = NULL, @direccion = NULL, @correo = NULL, @dias_credito = NULL;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND tipo_documento = N'CI' AND complemento = N'2B'
                         AND razon_social = N'Razon Mod' AND telefono = N'123'
                         AND direccion = N'Dir X' AND correo = N'x@y.com' AND dias_credito = 7)
            THROW 51000, N'FALLÓ PRC-09 e1: NULL no conservó los valores.', 1;

        -- '' borra; dias_credito 0 lo asigna
        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'Cliente Mod 2', @documento = N'DOC-MOD',
             @limite_credito = 100, @id_usuario = @admin,
             @telefono = N'', @correo = N'', @dias_credito = 0;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND telefono IS NULL AND correo IS NULL
                         AND dias_credito = 0 AND razon_social = N'Razon Mod')
            THROW 51000, N'FALLÓ PRC-09 e2: '' no borró o 0 no se asignó.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f: Listar devuelve columnas nuevas ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'Cliente Listar PRC09', @documento = N'DOC-LIST-PRC09',
             @id_usuario = @admin, @tipo_documento = N'PAS', @complemento = N'X9',
             @razon_social = N'Razon Listar', @telefono = N'999',
             @direccion = N'Dir Listar', @correo = N'l@l.com', @dias_credito = 30;

        CREATE TABLE #tmp_f (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT, dias_credito INT,
            total_filas INT);
        INSERT INTO #tmp_f
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'DOC-LIST-PRC09', @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM #tmp_f
                       WHERE nombre = N'Cliente Listar PRC09' AND tipo_documento = N'PAS'
                         AND complemento = N'X9' AND razon_social = N'Razon Listar'
                         AND telefono = N'999' AND direccion = N'Dir Listar'
                         AND correo = N'l@l.com' AND dias_credito = 30)
            THROW 51000, N'FALLÓ PRC-09 f1: Listar no devolvió las columnas nuevas.', 1;
        DROP TABLE #tmp_f;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g: historial ---------- */
    BEGIN TRAN;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Clientes' AND accion = N'Cliente registrado');
        CREATE TABLE #res_g (id_cliente INT);
        INSERT INTO #res_g (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'Cliente Hist PRC09', @documento = N'DOC-HIST-PRC09',
             @id_usuario = @admin, @telefono = N'111';
        SET @cli = (SELECT id_cliente FROM #res_g);
        DROP TABLE #res_g;

        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Clientes' AND accion = N'Cliente registrado') <= @hist_before
            THROW 51000, N'FALLÓ PRC-09 g1: Registrar debía dejar historial.', 1;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'Cliente Hist PRC09', @documento = N'DOC-HIST-PRC09',
             @limite_credito = 0, @id_usuario = @admin, @telefono = N'222';

        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente modificado'
                         AND CHARINDEX(N'datos de contacto actualizados', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-09 g2: la referencia no indica el cambio de contacto.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso h: usuario inexistente id -1 -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'X', @documento = N'DOC-X', @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 h1: Registrar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Modificar @id_cliente = 1, @nombre = N'X', @documento = N'DOC-X', @limite_credito = 0, @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 h2: Modificar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 h3: Listar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-09 (CLIENTE)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
