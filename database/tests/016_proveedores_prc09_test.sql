/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-09 (recortado: solo Proveedor)
   usp_Proveedor_Registrar/Modificar/Listar/Habilitar con datos de
   contacto, plazo, busqueda, paginacion y reactivacion.

   Casos:
     a) Registrar con todos los campos: se guardan recortados.
     b) Registrar con la firma antigua (solo nombre, nit, id_usuario) funciona.
     c) nombre vacio, nit vacio, dias_credito -1, correo invalido: 50001.
     d) NIT repetido: 50001.
     e) Modificar con NULL conserva contacto y plazo; con '' borra el
        contacto; con dias_credito 0 lo asigna.
     f) Listar: columnas nuevas al final; busqueda "pena" encuentra
        "Pena SRL" y busqueda por NIT; con 3 proveedores propios,
        tamano=2 devuelve 2 filas en pagina 1 y total_filas coincide;
        tamano=0 y pagina=0 dan 50001.
     g) saldo_por_pagar de Listar coincide con usp_Proveedor_ConsultarSaldo
        para un proveedor con una compra insertada directamente.
     h) Deshabilitar y Habilitar: el estado cambia y quedan filas en
        HistorialActividad; Habilitar de un id inexistente da 50001.
     i) Usuario inexistente (id -1): 50003 en Registrar, Modificar,
        Habilitar y Listar.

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
DECLARE @prov INT, @prov2 INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hist_before INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-09: no existe el usuario admin.', 1;

    /* ---------- Caso a: registrar con todos los campos, recortados ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_a (id_proveedor INT);
        INSERT INTO #res_a (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'  Proveedor PRC09 A  ', @nit = N'  NIT-A  ',
             @id_usuario = @admin,
             @contacto = N'  Juan Perez  ', @telefono = N'  70000000  ',
             @correo = N'  a@b.com  ', @direccion = N'  Calle 1  ',
             @dias_credito = 15;
        SET @prov = (SELECT id_proveedor FROM #res_a);
        IF @prov IS NULL THROW 51000, N'FALLÓ PRC-09 a1: no se conservó id_proveedor.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor
                       WHERE id_proveedor = @prov AND nombre = N'Proveedor PRC09 A'
                         AND nit = N'NIT-A' AND contacto = N'Juan Perez'
                         AND telefono = N'70000000' AND correo = N'a@b.com'
                         AND direccion = N'Calle 1' AND dias_credito = 15)
            THROW 51000, N'FALLÓ PRC-09 a2: los campos no se guardaron recortados.', 1;
        DROP TABLE #res_a;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: firma antigua sigue funcionando ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_b (id_proveedor INT);
        INSERT INTO #res_b (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Firma Antigua', @nit = N'NIT-FA', @id_usuario = @admin;
        SET @prov2 = (SELECT id_proveedor FROM #res_b);
        IF @prov2 IS NULL THROW 51000, N'FALLÓ PRC-09 b1: la firma antigua no funcionó.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @prov2 AND nombre = N'Prov Firma Antigua' AND nit = N'NIT-FA')
            THROW 51000, N'FALLÓ PRC-09 b2: los datos no se guardaron.', 1;
        DROP TABLE #res_b;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: validaciones 50001 ---------- */
    /* nombre vacio */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'   ', @nit = N'NIT-C1', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c1: nombre vacío debía fallar con 50001.', 1;
        IF CHARINDEX(N'El nombre del proveedor no puede estar vacío.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c2: mensaje de nombre vacío no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* nit vacio */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov C2', @nit = N'   ', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c3: NIT vacío debía fallar con 50001.', 1;
        IF CHARINDEX(N'El NIT del proveedor no puede estar vacío.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c4: mensaje de NIT vacío no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* dias_credito -1 */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov C3', @nit = N'NIT-C3', @id_usuario = @admin, @dias_credito = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c5: días de crédito -1 debía fallar con 50001.', 1;
        IF CHARINDEX(N'Los días de crédito no pueden ser negativos.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c6: mensaje de días negativos no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* correo invalido */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov C4', @nit = N'NIT-C4', @id_usuario = @admin, @correo = N'sin-arroba'; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 c7: correo inválido debía fallar con 50001.', 1;
        IF CHARINDEX(N'El correo electrónico no tiene un formato válido.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 c8: mensaje de correo inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: NIT repetido ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Dup 1', @nit = N'NIT-DUP', @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Dup 2', @nit = N'NIT-DUP', @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 d1: NIT repetido debía fallar con 50001.', 1;
        IF CHARINDEX(N'Ya existe un proveedor con ese NIT.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 d2: mensaje de NIT duplicado no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: Modificar NULL conserva, '' borra, 0 asigna ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_e (id_proveedor INT);
        INSERT INTO #res_e (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'Prov Mod', @nit = N'NIT-MOD', @id_usuario = @admin,
             @contacto = N'Contacto X', @telefono = N'123', @correo = N'x@y.com',
             @direccion = N'Dir X', @dias_credito = 7;
        SET @prov = (SELECT id_proveedor FROM #res_e);
        DROP TABLE #res_e;

        -- NULL conserva todo
        EXEC dbo.usp_Proveedor_Modificar
             @id_proveedor = @prov, @nombre = N'Prov Mod 2', @nit = N'NIT-MOD',
             @id_usuario = @admin,
             @contacto = NULL, @telefono = NULL, @correo = NULL,
             @direccion = NULL, @dias_credito = NULL;
        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor
                       WHERE id_proveedor = @prov AND contacto = N'Contacto X'
                         AND telefono = N'123' AND correo = N'x@y.com'
                         AND direccion = N'Dir X' AND dias_credito = 7)
            THROW 51000, N'FALLÓ PRC-09 e1: NULL no conservó los valores.', 1;

        -- '' borra contacto; dias_credito 0 lo asigna
        EXEC dbo.usp_Proveedor_Modificar
             @id_proveedor = @prov, @nombre = N'Prov Mod 2', @nit = N'NIT-MOD',
             @id_usuario = @admin,
             @contacto = N'', @dias_credito = 0;
        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor
                       WHERE id_proveedor = @prov AND contacto IS NULL AND dias_credito = 0)
            THROW 51000, N'FALLÓ PRC-09 e2: '' no borró o 0 no se asignó.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f: Listar, busqueda, paginacion ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Pena SRL', @nit = N'NIT-PENA', @id_usuario = @admin;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Alpha Uno', @nit = N'NIT-A1', @id_usuario = @admin;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Alpha Dos', @nit = N'NIT-A2', @id_usuario = @admin;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Alpha Tres', @nit = N'NIT-A3', @id_usuario = @admin;

        -- busqueda "pena" (sin tilde) encuentra "Pena SRL"
        CREATE TABLE #tmp_f1 (
            id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            nit NVARCHAR(20) COLLATE DATABASE_DEFAULT, estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            contacto NVARCHAR(100) COLLATE DATABASE_DEFAULT, telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT, direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            dias_credito INT, saldo_por_pagar DECIMAL(14,2), total_filas INT);
        INSERT INTO #tmp_f1
        EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin,
             @texto = N'pena', @pagina = 1, @tamano = 20;
        IF NOT EXISTS (SELECT 1 FROM #tmp_f1 WHERE nombre = N'Pena SRL')
            THROW 51000, N'FALLÓ PRC-09 f1: la búsqueda "pena" no encontró "Pena SRL".', 1;
        DROP TABLE #tmp_f1;

        -- busqueda por NIT
        CREATE TABLE #tmp_f2 (
            id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            nit NVARCHAR(20) COLLATE DATABASE_DEFAULT, estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            contacto NVARCHAR(100) COLLATE DATABASE_DEFAULT, telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT, direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            dias_credito INT, saldo_por_pagar DECIMAL(14,2), total_filas INT);
        INSERT INTO #tmp_f2
        EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin,
             @texto = N'NIT-A2', @pagina = 1, @tamano = 20;
        IF NOT EXISTS (SELECT 1 FROM #tmp_f2 WHERE nit = N'NIT-A2')
            THROW 51000, N'FALLÓ PRC-09 f2: la búsqueda por NIT no funcionó.', 1;
        DROP TABLE #tmp_f2;

        -- paginacion: 3 proveedores con prefijo Alpha, tamano 2 -> 2 filas, total_filas 3
        CREATE TABLE #tmp_f3 (
            id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            nit NVARCHAR(20) COLLATE DATABASE_DEFAULT, estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            contacto NVARCHAR(100) COLLATE DATABASE_DEFAULT, telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT, direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            dias_credito INT, saldo_por_pagar DECIMAL(14,2), total_filas INT);
        INSERT INTO #tmp_f3
        EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin,
             @texto = N'Alpha', @pagina = 1, @tamano = 2;
        IF (SELECT COUNT(*) FROM #tmp_f3) <> 2
            THROW 51000, N'FALLÓ PRC-09 f3: la página 1 con tamano 2 debía devolver 2 filas.', 1;
        IF (SELECT DISTINCT total_filas FROM #tmp_f3) <> 3
            THROW 51000, N'FALLÓ PRC-09 f4: total_filas debía ser 3.', 1;
        DROP TABLE #tmp_f3;

    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    -- tamano=0 -> 50001 (transaccion propia)
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @tamano = 0; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 f5: tamano=0 debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    -- pagina=0 -> 50001 (transaccion propia)
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @pagina = 0; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 f6: pagina=0 debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g: saldo_por_pagar coincide con ConsultarSaldo ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_g2 (id_proveedor INT);
        INSERT INTO #res_g2 (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Saldo', @nit = N'NIT-SALDO', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM #res_g2);

        INSERT INTO dbo.Compra (fecha, documento_ref, condicion_pago, total, saldo_por_pagar, estado, id_proveedor, id_usuario)
        VALUES (CAST(SYSDATETIME() AS DATE), N'DOC-SALDO', N'Contado', 100.00, 40.00, N'Registrada', @prov, @admin);

        CREATE TABLE #tmp_g (
            id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            nit NVARCHAR(20) COLLATE DATABASE_DEFAULT, estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            contacto NVARCHAR(100) COLLATE DATABASE_DEFAULT, telefono NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            correo NVARCHAR(100) COLLATE DATABASE_DEFAULT, direccion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
            dias_credito INT, saldo_por_pagar DECIMAL(14,2), total_filas INT);
        INSERT INTO #tmp_g
        EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin,
             @texto = N'Prov Saldo', @pagina = 1, @tamano = 20;

        DECLARE @saldo_listar DECIMAL(14,2);
        SET @saldo_listar = (SELECT saldo_por_pagar FROM #tmp_g WHERE id_proveedor = @prov);

        CREATE TABLE #tmp_cs (id_proveedor INT, nombre NVARCHAR(120) COLLATE DATABASE_DEFAULT, saldo_por_pagar DECIMAL(14,2), compras INT);
        INSERT INTO #tmp_cs
        EXEC dbo.usp_Proveedor_ConsultarSaldo @id_proveedor = @prov, @id_usuario_consulta = @admin;
        DECLARE @saldo_consulta DECIMAL(14,2);
        SET @saldo_consulta = (SELECT saldo_por_pagar FROM #tmp_cs WHERE id_proveedor = @prov);

        IF @saldo_listar <> @saldo_consulta
            THROW 51000, N'FALLÓ PRC-09 g1: saldo_por_pagar de Listar no coincide con ConsultarSaldo.', 1;
        DROP TABLE #tmp_g; DROP TABLE #tmp_cs; DROP TABLE #res_g2;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso h: Deshabilitar y Habilitar ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_h (id_proveedor INT);
        INSERT INTO #res_h (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Hab', @nit = N'NIT-HAB', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM #res_h);
        DROP TABLE #res_h;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Proveedores' AND accion = N'Proveedor deshabilitado');

        EXEC dbo.usp_Proveedor_Deshabilitar @id_proveedor = @prov, @id_usuario = @admin;
        IF (SELECT estado FROM dbo.Proveedor WHERE id_proveedor = @prov) <> N'Deshabilitado'
            THROW 51000, N'FALLÓ PRC-09 h1: el proveedor debía quedar Deshabilitado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Proveedores' AND accion = N'Proveedor deshabilitado') <= @hist_before
            THROW 51000, N'FALLÓ PRC-09 h2: debía registrarse historial de deshabilitado.', 1;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Proveedores' AND accion = N'Proveedor habilitado');
        EXEC dbo.usp_Proveedor_Habilitar @id_proveedor = @prov, @id_usuario = @admin;
        IF (SELECT estado FROM dbo.Proveedor WHERE id_proveedor = @prov) <> N'Habilitado'
            THROW 51000, N'FALLÓ PRC-09 h3: el proveedor debía quedar Habilitado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Proveedores' AND accion = N'Proveedor habilitado') <= @hist_before
            THROW 51000, N'FALLÓ PRC-09 h4: debía registrarse historial de habilitado.', 1;

        -- Habilitar id inexistente -> 50001
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Habilitar @id_proveedor = -999, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-09 h5: Habilitar id inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El proveedor no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-09 h6: mensaje de no existe no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso i: usuario inexistente id -1 -> 50003 ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_i (id_proveedor INT);
        INSERT INTO #res_i (id_proveedor) VALUES (1);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Registrar @nombre = N'X', @nit = N'NIT-X', @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 i1: Registrar con usuario inexistente debía fallar con 50003.', 1;
        IF OBJECT_ID('tempdb..#res_i') IS NOT NULL DROP TABLE #res_i;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Modificar @id_proveedor = 1, @nombre = N'X', @nit = N'NIT-X', @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 i2: Modificar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Habilitar @id_proveedor = 1, @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 i3: Habilitar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-09 i4: Listar con usuario inexistente debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-09';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
GO
