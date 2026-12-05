/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-06 (listado de clientes)
   usp_Cliente_Listar con paginacion, total de filas, busqueda parcial
   del documento y busqueda sin acentos.

   Casos:
     a) Busqueda sin acentos: "maria jose" encuentra "María José PRC06AC".
     b) Documento parcial e insensible a mayusculas: "abc12" encuentra
        el documento "DOC-PRC06-ABC123".
     c) Paginacion: con 3 clientes propios, tamano=2 devuelve 2 filas en
        la pagina 1 y 1 en la pagina 2; total_filas es 3 en ambas.
     d) pagina=0, tamano=0 y tamano=101 dan 50001 con su mensaje.
     e) La firma antigua (sin pagina ni tamano) sigue funcionando y
        devuelve total_filas; @texto en blanco no filtra.
     f) Usuario inexistente (id -1): 50003.
     g) solo_habilitados filtra: 1 devuelve solo el habilitado,
        0 devuelve los dos; total_filas coincide en cada caso.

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
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @total INT, @filas INT;
DECLARE @cli INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-06: no existe el usuario admin.', 1;

    /* ---------- Caso a: busqueda sin acentos ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'María José PRC06AC', @documento = N'DOC-PRC06-AC',
             @id_usuario = @admin;

        CREATE TABLE #tmp_a (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            dias_credito INT, total_filas INT);
        INSERT INTO #tmp_a
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'maria jose', @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM #tmp_a WHERE nombre = N'María José PRC06AC')
            THROW 51000, N'FALLÓ PRC-06 a1: la búsqueda sin acentos no encontró "María José".', 1;
        DROP TABLE #tmp_a;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: documento parcial e insensible a mayusculas ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'Cliente Doc Parcial PRC06', @documento = N'DOC-PRC06-ABC123',
             @id_usuario = @admin;

        CREATE TABLE #tmp_b (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            dias_credito INT, total_filas INT);
        INSERT INTO #tmp_b
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'abc12', @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM #tmp_b WHERE documento = N'DOC-PRC06-ABC123')
            THROW 51000, N'FALLÓ PRC-06 b1: la búsqueda por documento parcial no encontró el cliente.', 1;
        DROP TABLE #tmp_b;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: paginacion y total_filas ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Alfa',  @documento = N'DOC-PRC06-P1', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Beta',  @documento = N'DOC-PRC06-P2', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Gamma', @documento = N'DOC-PRC06-P3', @id_usuario = @admin;

        CREATE TABLE #tmp_c (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            dias_credito INT, total_filas INT);

        INSERT INTO #tmp_c
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'PRC06PAG',
             @id_usuario_consulta = @admin, @pagina = 1, @tamano = 2;
        SET @filas = (SELECT COUNT(*) FROM #tmp_c);
        SET @total = (SELECT MAX(total_filas) FROM #tmp_c);
        IF @filas <> 2 THROW 51000, N'FALLÓ PRC-06 c1: la página 1 debía devolver 2 filas.', 1;
        IF @total <> 3 THROW 51000, N'FALLÓ PRC-06 c2: total_filas debía ser 3 en la página 1.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_c WHERE nombre = N'PRC06PAG Alfa')
           OR NOT EXISTS (SELECT 1 FROM #tmp_c WHERE nombre = N'PRC06PAG Beta')
            THROW 51000, N'FALLÓ PRC-06 c3: la página 1 no trajo Alfa y Beta.', 1;
        TRUNCATE TABLE #tmp_c;

        INSERT INTO #tmp_c
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'PRC06PAG',
             @id_usuario_consulta = @admin, @pagina = 2, @tamano = 2;
        SET @filas = (SELECT COUNT(*) FROM #tmp_c);
        SET @total = (SELECT MAX(total_filas) FROM #tmp_c);
        IF @filas <> 1 THROW 51000, N'FALLÓ PRC-06 c4: la página 2 debía devolver 1 fila.', 1;
        IF @total <> 3 THROW 51000, N'FALLÓ PRC-06 c5: total_filas debía ser 3 en la página 2.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_c WHERE nombre = N'PRC06PAG Gamma')
            THROW 51000, N'FALLÓ PRC-06 c6: la página 2 no trajo Gamma.', 1;
        DROP TABLE #tmp_c;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: validaciones de pagina y tamano ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @pagina = 0; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-06 d1: pagina 0 debía fallar con 50001.', 1;
        IF CHARINDEX(N'La página debe ser mayor o igual a 1.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-06 d2: mensaje de página inválida no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @tamano = 0; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-06 d3: tamano 0 debía fallar con 50001.', 1;
        IF CHARINDEX(N'El tamaño de página debe estar entre 1 y 100.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-06 d4: mensaje de tamaño inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @tamano = 101; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-06 d5: tamano 101 debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: firma antigua y texto en blanco ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Alfa',  @documento = N'DOC-PRC06-P1', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Beta',  @documento = N'DOC-PRC06-P2', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Gamma', @documento = N'DOC-PRC06-P3', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06PAG Delta', @documento = N'DOC-PRC06-P4', @id_usuario = @admin;

        CREATE TABLE #tmp_e (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            dias_credito INT, total_filas INT);

        -- Firma antigua: solo los tres parametros originales.
        INSERT INTO #tmp_e
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'PRC06PAG', @id_usuario_consulta = @admin;
        SET @filas = (SELECT COUNT(*) FROM #tmp_e);
        SET @total = (SELECT MAX(total_filas) FROM #tmp_e);
        IF @filas <> 4 THROW 51000, N'FALLÓ PRC-06 e1: la firma antigua debía devolver 4 filas.', 1;
        IF @total <> 4 THROW 51000, N'FALLÓ PRC-06 e2: la firma antigua debía informar total_filas 4.', 1;
        TRUNCATE TABLE #tmp_e;

        -- Texto en blanco no filtra.
        INSERT INTO #tmp_e
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'   ', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #tmp_e) = 0
            THROW 51000, N'FALLÓ PRC-06 e3: el texto en blanco no debía filtrar.', 1;
        DROP TABLE #tmp_e;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f: usuario inexistente id -1 -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-06 f1: Listar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g: solo_habilitados filtra ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06HAB Uno', @documento = N'DOC-PRC06-H1', @id_usuario = @admin;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC06HAB Dos', @documento = N'DOC-PRC06-H2', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'DOC-PRC06-H2');
        EXEC dbo.usp_Cliente_Deshabilitar @id_cliente = @cli, @id_usuario = @admin;

        CREATE TABLE #tmp_g (
            id_cliente INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            documento NVARCHAR(20) COLLATE DATABASE_DEFAULT, limite_credito DECIMAL(12,2),
            estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            tipo_documento NVARCHAR(12) COLLATE DATABASE_DEFAULT,
            complemento NVARCHAR(5) COLLATE DATABASE_DEFAULT,
            razon_social NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            dias_credito INT, total_filas INT);

        INSERT INTO #tmp_g
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 1, @texto = N'PRC06HAB', @id_usuario_consulta = @admin;
        SET @filas = (SELECT COUNT(*) FROM #tmp_g);
        SET @total = (SELECT MAX(total_filas) FROM #tmp_g);
        IF @filas <> 1 THROW 51000, N'FALLÓ PRC-06 g1: solo_habilitados=1 debía devolver 1 fila.', 1;
        IF @total <> 1 THROW 51000, N'FALLÓ PRC-06 g2: total_filas con solo_habilitados=1 debía ser 1.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_g WHERE nombre = N'PRC06HAB Uno')
            THROW 51000, N'FALLÓ PRC-06 g3: solo_habilitados=1 debía traer el cliente habilitado.', 1;
        TRUNCATE TABLE #tmp_g;

        INSERT INTO #tmp_g
        EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @texto = N'PRC06HAB', @id_usuario_consulta = @admin;
        SET @filas = (SELECT COUNT(*) FROM #tmp_g);
        SET @total = (SELECT MAX(total_filas) FROM #tmp_g);
        IF @filas <> 2 THROW 51000, N'FALLÓ PRC-06 g4: solo_habilitados=0 debía devolver 2 filas.', 1;
        IF @total <> 2 THROW 51000, N'FALLÓ PRC-06 g5: total_filas con solo_habilitados=0 debía ser 2.', 1;
        DROP TABLE #tmp_g;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-06 (LISTADO DE CLIENTES)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
