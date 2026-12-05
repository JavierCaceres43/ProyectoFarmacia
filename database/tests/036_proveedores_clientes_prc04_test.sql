/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-04
   Clientes sin documento y unicidad por (documento, tipo, complemento).

   Casos:
     a) Alta con documento NULL: se guarda NULL y el historial dice
        "(sin documento)".
     b) Alta con documento en blanco ('   '): se guarda NULL.
     c) Dos clientes sin documento conviven sin chocar.
     d) Mismo documento + mismo tipo + distinto complemento: permitido.
     e) Mismo documento + distinto tipo: permitido.
     f) Mismo documento + mismo tipo + mismo complemento: 50001 con el
        mensaje "Ya existe un cliente con ese documento, tipo y
        complemento.".
     g) Modificar: '' quita el documento (queda NULL), luego se vuelve a
        asignar; y modificar hacia un duplicado exacto falla con 50001.
     h) Listar devuelve documento NULL y total_filas.
     i) El indice UX_Cliente_documento_tipo_complemento existe con las
        tres columnas y el filtro; el indice anterior ya no existe.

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
DECLARE @cli INT, @cli2 INT;
DECLARE @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-04: no existe el usuario admin.', 1;

    /* ---------- Caso a: alta con documento NULL ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_a (id_cliente INT);
        INSERT INTO #res_a (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 Sin Doc A', @documento = NULL, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_a);
        DROP TABLE #res_a;
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-04 a1: no se obtuvo id_cliente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND documento IS NULL)
            THROW 51000, N'FALLÓ PRC-04 a2: el documento debía quedar NULL.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente registrado'
                         AND CHARINDEX(N'PRC04 Sin Doc A', referencia) > 0
                         AND CHARINDEX(N'(sin documento)', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-04 a3: el historial no dice (sin documento).', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: alta con documento en blanco ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_b (id_cliente INT);
        INSERT INTO #res_b (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 Sin Doc B', @documento = N'   ', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_b);
        DROP TABLE #res_b;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND documento IS NULL)
            THROW 51000, N'FALLÓ PRC-04 b1: el documento en blanco debía quedar NULL.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: dos clientes sin documento ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_c (id_cliente INT);
        INSERT INTO #res_c (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 Sin Doc C1', @documento = NULL, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_c);
        INSERT INTO #res_c (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 Sin Doc C2', @documento = N'', @id_usuario = @admin;
        SET @cli2 = (SELECT MAX(id_cliente) FROM #res_c);
        DROP TABLE #res_c;
        IF @cli = @cli2 OR @cli IS NULL OR @cli2 IS NULL
            THROW 51000, N'FALLÓ PRC-04 c1: debían convivir dos clientes sin documento.', 1;
        IF (SELECT COUNT(*) FROM dbo.Cliente WHERE documento IS NULL
            AND nombre IN (N'PRC04 Sin Doc C1', N'PRC04 Sin Doc C2')) <> 2
            THROW 51000, N'FALLÓ PRC-04 c2: no quedaron los dos clientes sin documento.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: mismo documento, distinto complemento ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 D1', @documento = N'DOC-PRC04-D', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'1A';
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 D2', @documento = N'DOC-PRC04-D', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'1B';
        IF (SELECT COUNT(*) FROM dbo.Cliente WHERE documento = N'DOC-PRC04-D') <> 2
            THROW 51000, N'FALLÓ PRC-04 d1: mismo documento con distinto complemento debía permitirse.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: mismo documento, distinto tipo ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 E1', @documento = N'DOC-PRC04-E', @id_usuario = @admin,
             @tipo_documento = N'CI';
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 E2', @documento = N'DOC-PRC04-E', @id_usuario = @admin,
             @tipo_documento = N'NIT';
        IF (SELECT COUNT(*) FROM dbo.Cliente WHERE documento = N'DOC-PRC04-E') <> 2
            THROW 51000, N'FALLÓ PRC-04 e1: mismo documento con distinto tipo debía permitirse.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f: duplicado exacto ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 F1', @documento = N'DOC-PRC04-F', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'9Z';
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Cliente_Registrar
                 @nombre = N'PRC04 F2', @documento = N'DOC-PRC04-F', @id_usuario = @admin,
                 @tipo_documento = N'CI', @complemento = N'9Z';
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-04 f1: el duplicado exacto debía fallar con 50001.', 1;
        IF CHARINDEX(N'Ya existe un cliente con ese documento, tipo y complemento.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-04 f2: el mensaje del duplicado no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f bis: duplicado exacto con tipo NULL ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 F3', @documento = N'DOC-PRC04-FB', @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Cliente_Registrar
                 @nombre = N'PRC04 F4', @documento = N'DOC-PRC04-FB', @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-04 f3: el duplicado con tipo NULL debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g1: modificar quita y vuelve a asignar documento ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_g (id_cliente INT);
        INSERT INTO #res_g (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 G1', @documento = N'DOC-PRC04-G1', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'X';
        SET @cli = (SELECT id_cliente FROM #res_g);
        DROP TABLE #res_g;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC04 G1', @documento = N'',
             @limite_credito = 0, @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'X';
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND documento IS NULL)
            THROW 51000, N'FALLÓ PRC-04 g1: '' debía quitar el documento.', 1;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC04 G1', @documento = N'DOC-PRC04-G1',
             @limite_credito = 0, @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'X';
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND documento = N'DOC-PRC04-G1'
                         AND tipo_documento = N'CI' AND complemento = N'X')
            THROW 51000, N'FALLÓ PRC-04 g2: el documento no se volvió a asignar.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g2: modificar hacia un duplicado exacto ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_g2 (id_cliente INT);
        INSERT INTO #res_g2 (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 G3', @documento = N'DOC-PRC04-G3', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'X';
        SET @cli = (SELECT id_cliente FROM #res_g2);
        INSERT INTO #res_g2 (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 G4', @documento = N'DOC-PRC04-G4', @id_usuario = @admin,
             @tipo_documento = N'CI', @complemento = N'X';
        SET @cli2 = (SELECT MAX(id_cliente) FROM #res_g2);
        DROP TABLE #res_g2;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli2 AND documento = N'DOC-PRC04-G4')
            THROW 51000, N'FALLÓ PRC-04 g3: el segundo cliente no quedó con su documento.', 1;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Cliente_Modificar
                 @id_cliente = @cli2, @nombre = N'PRC04 G4', @documento = N'DOC-PRC04-G3',
                 @limite_credito = 0, @id_usuario = @admin,
                 @tipo_documento = N'CI', @complemento = N'X';
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-04 g4: modificar a un duplicado exacto debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso h: Listar devuelve documento NULL ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC04 Listar Sin Doc', @documento = NULL, @id_usuario = @admin;

        CREATE TABLE #tmp_h (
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
        INSERT INTO #tmp_h
        EXEC dbo.usp_Cliente_Listar
             @solo_habilitados = 0, @texto = N'PRC04 Listar Sin Doc',
             @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM #tmp_h
                       WHERE nombre = N'PRC04 Listar Sin Doc' AND documento IS NULL)
            THROW 51000, N'FALLÓ PRC-04 h1: Listar no devolvió el cliente sin documento.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_h WHERE total_filas = 1)
            THROW 51000, N'FALLÓ PRC-04 h2: total_filas debía ser 1.', 1;
        DROP TABLE #tmp_h;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso i: indices ---------- */
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.Cliente')
                     AND name = N'UX_Cliente_documento_tipo_complemento')
        THROW 51000, N'FALLÓ PRC-04 i1: falta el índice UX_Cliente_documento_tipo_complemento.', 1;

    IF (SELECT COUNT(*) FROM sys.index_columns ic
        JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
        JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
        WHERE i.object_id = OBJECT_ID(N'dbo.Cliente')
          AND i.name = N'UX_Cliente_documento_tipo_complemento'
          AND c.name IN (N'tipo_documento', N'documento', N'complemento')) <> 3
        THROW 51000, N'FALLÓ PRC-04 i2: el índice no cubre tipo, documento y complemento.', 1;

    IF EXISTS (SELECT 1 FROM sys.indexes
               WHERE object_id = OBJECT_ID(N'dbo.Cliente')
                 AND name = N'UX_Cliente_documento_activo')
        THROW 51000, N'FALLÓ PRC-04 i3: el índice anterior debía eliminarse.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.Cliente')
                     AND name = N'UX_Cliente_documento_tipo_complemento'
                     AND has_filter = 1
                     AND CHARINDEX(N'documento', filter_definition) > 0)
        THROW 51000, N'FALLÓ PRC-04 i4: el índice debe tener el filtro por documento.', 1;

    PRINT N'PRUEBAS COMPLETADAS PRC-04 (DOCUMENTO OPCIONAL)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
