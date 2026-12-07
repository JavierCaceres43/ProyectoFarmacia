/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-01
   Separar "fijar limite de credito" de "vender a credito":
   usp_Cliente_Registrar/Modificar solo cambian limite_credito si el
   actor tiene CLIENTES_LIMITE_CREDITO (Administradora).

   Casos:
     a) Administradora registra con limite 500: se guarda y el historial
        dice "limite 500.00".
     b) Personal de atencion registra con limite 500: se guarda 0 y el
        historial dice "limite 0.00".
     c) Personal de atencion modifica el limite 500 -> 900: el limite
        sigue en 500 (puede cambiar el nombre) y el historial no habla
        del limite.
     d) Administradora modifica 500 -> 800: se guarda 800 y el historial
        dice "limite 500.00 -> 800.00".
     e) Administradora modifica sin tocar el limite: el historial no
        habla del limite.
     f) Administradora con limite -1 en Registrar y Modificar: 50001.
     g) Personal de atencion con limite -1: no falla y conserva el
        limite anterior.
     h) Matriz: Administradora tiene CLIENTES_LIMITE_CREDITO y Personal
        de atencion no.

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
DECLARE @vende INT;
DECLARE @cli INT;
DECLARE @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-01: no existe el usuario admin.', 1;
    SET @vende = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'vendedora');
    IF @vende IS NULL THROW 51000, N'FALLÓ PRC-01: no existe el usuario vendedora.', 1;

    /* ---------- Caso a: Administradora registra con limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_a (id_cliente INT);
        INSERT INTO #res_a (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Admin', @documento = N'DOC-PRC01-A',
             @limite_credito = 500, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_a);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-01 a1: no se obtuvo id_cliente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND limite_credito = 500)
            THROW 51000, N'FALLÓ PRC-01 a2: Administradora debía guardar límite 500.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente registrado'
                         AND CHARINDEX(N'DOC-PRC01-A', referencia) > 0
                         AND CHARINDEX(N'límite 500.00', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 a3: el historial no registra el límite 500.00.', 1;
        DROP TABLE #res_a;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b: Personal de atencion registra con limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_b (id_cliente INT);
        INSERT INTO #res_b (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Vende', @documento = N'DOC-PRC01-B',
             @limite_credito = 500, @id_usuario = @vende;
        SET @cli = (SELECT id_cliente FROM #res_b);
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND limite_credito = 0)
            THROW 51000, N'FALLÓ PRC-01 b1: sin permiso el alta debía quedar con límite 0.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente registrado'
                         AND CHARINDEX(N'DOC-PRC01-B', referencia) > 0
                         AND CHARINDEX(N'límite 0.00', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 b2: el historial no registra el límite 0.00.', 1;
        DROP TABLE #res_b;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: Personal de atencion no cambia el limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_c (id_cliente INT);
        INSERT INTO #res_c (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Cliente C', @documento = N'DOC-PRC01-C',
             @limite_credito = 500, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_c);
        DROP TABLE #res_c;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC01 Cliente C bis', @documento = N'DOC-PRC01-C',
             @limite_credito = 900, @id_usuario = @vende;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente
                       WHERE id_cliente = @cli AND nombre = N'PRC01 Cliente C bis'
                         AND limite_credito = 500)
            THROW 51000, N'FALLÓ PRC-01 c1: sin permiso el límite debía seguir en 500.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente modificado'
                         AND CHARINDEX(N'DOC-PRC01-C', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 c2: falta el historial de la modificación.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad
                   WHERE modulo = N'Clientes' AND accion = N'Cliente modificado'
                     AND CHARINDEX(N'DOC-PRC01-C', referencia) > 0
                     AND CHARINDEX(N'límite', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 c3: el historial no debía hablar del límite.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso d: Administradora cambia el limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_d (id_cliente INT);
        INSERT INTO #res_d (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Cliente D', @documento = N'DOC-PRC01-D',
             @limite_credito = 500, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_d);
        DROP TABLE #res_d;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC01 Cliente D', @documento = N'DOC-PRC01-D',
             @limite_credito = 800, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND limite_credito = 800)
            THROW 51000, N'FALLÓ PRC-01 d1: Administradora debía dejar el límite en 800.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente modificado'
                         AND CHARINDEX(N'DOC-PRC01-D', referencia) > 0
                         AND CHARINDEX(N'límite 500.00 -> 800.00', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 d2: el historial no registra 500.00 -> 800.00.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e: Administradora sin cambiar el limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_e (id_cliente INT);
        INSERT INTO #res_e (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Cliente E', @documento = N'DOC-PRC01-E',
             @limite_credito = 500, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_e);
        DROP TABLE #res_e;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC01 Cliente E bis', @documento = N'DOC-PRC01-E',
             @limite_credito = 500, @id_usuario = @admin;

        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad
                   WHERE modulo = N'Clientes' AND accion = N'Cliente modificado'
                     AND CHARINDEX(N'DOC-PRC01-E', referencia) > 0
                     AND CHARINDEX(N'límite', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-01 e1: sin cambio de límite no debía aparecer en el historial.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso f: Administradora con limite negativo -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC01 F', @documento = N'DOC-PRC01-F', @limite_credito = -1, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-01 f1: límite -1 en alta debía fallar con 50001.', 1;
        IF CHARINDEX(N'El límite de crédito no puede ser negativo.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-01 f2: mensaje de límite negativo no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        CREATE TABLE #res_f (id_cliente INT);
        INSERT INTO #res_f (id_cliente)
        EXEC dbo.usp_Cliente_Registrar @nombre = N'PRC01 F2', @documento = N'DOC-PRC01-F2', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_f);
        DROP TABLE #res_f;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Modificar @id_cliente = @cli, @nombre = N'PRC01 F2', @documento = N'DOC-PRC01-F2', @limite_credito = -1, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-01 f3: límite -1 al modificar debía fallar con 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso g: Personal de atencion con -1 conserva el limite ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_g (id_cliente INT);
        INSERT INTO #res_g (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC01 Cliente G', @documento = N'DOC-PRC01-G',
             @limite_credito = 500, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_g);
        DROP TABLE #res_g;

        EXEC dbo.usp_Cliente_Modificar
             @id_cliente = @cli, @nombre = N'PRC01 Cliente G bis', @documento = N'DOC-PRC01-G',
             @limite_credito = -1, @id_usuario = @vende;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND limite_credito = 500)
            THROW 51000, N'FALLÓ PRC-01 g1: sin permiso el límite debía conservarse en 500.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso h: matriz de permisos ---------- */
    IF NOT EXISTS (SELECT 1 FROM dbo.RolPermiso rp
                   JOIN dbo.Rol r ON r.id_rol = rp.id_rol
                   JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
                   WHERE r.nombre = N'Administradora' AND p.nombre = N'CLIENTES_LIMITE_CREDITO')
        THROW 51000, N'FALLÓ PRC-01 h1: Administradora debe tener CLIENTES_LIMITE_CREDITO.', 1;
    IF EXISTS (SELECT 1 FROM dbo.RolPermiso rp
               JOIN dbo.Rol r ON r.id_rol = rp.id_rol
               JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
               WHERE r.nombre = N'Personal de atención' AND p.nombre = N'CLIENTES_LIMITE_CREDITO')
        THROW 51000, N'FALLÓ PRC-01 h2: Personal de atención no debe tener CLIENTES_LIMITE_CREDITO.', 1;

    PRINT N'PRUEBAS COMPLETADAS PRC-01 (LIMITE DE CREDITO)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
