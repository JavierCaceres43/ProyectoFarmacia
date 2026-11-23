/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-02
   Historial en proveedores y clientes.

   Casos:
     1. Proveedor_Registrar deja historial y conserva id_proveedor.
     2. Proveedor_Modificar deja historial con anterior y nuevo.
     3. Proveedor_Deshabilitar deja historial.
     4. Cliente_Registrar deja historial y conserva id_cliente.
     5. Cliente_Modificar con cambio de limite deja historial con
        "limite <anterior> -> <nuevo>".
     6. Cliente_Modificar sin cambio de limite: la referencia no contiene
        "limite" ni "->" del limite.
     7. Cliente_Registrar con limite omitido o NULL: referencia contiene
        "limite 0".
     8. Cliente_Deshabilitar deja historial.
     9. Fallo de permiso (50003), duplicado (50001) y no existe (50001):
        sin fila nueva de historial y sin cambios de datos.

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

DECLARE @admin INT, @actor INT, @rol_personal INT;
DECLARE @prov INT, @cli INT;
DECLARE @hist_before INT, @hist_after INT, @hist_id INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hoy DATE;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-02: no existe el usuario admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLÓ PRC-02: falta el rol Personal de atención.', 1;

    /* ---------- Caso 1: Proveedor_Registrar ---------- */
    BEGIN TRAN;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        CREATE TABLE #prov_res (id_proveedor INT);
        INSERT INTO #prov_res (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov HIST 1', @nit = N'NIT-HIST-1', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM #prov_res);
        IF @prov IS NULL THROW 51000, N'FALLÓ PRC-02 1a: no se conservó id_proveedor.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 1b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Proveedores' AND accion = N'Proveedor registrado'
                       AND CHARINDEX(CONCAT(N'Proveedor ', @prov), referencia) > 0
                       AND CHARINDEX(N'Prov HIST 1', referencia) > 0
                       AND CHARINDEX(N'NIT NIT-HIST-1', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 1c: la referencia no contiene el id ni los datos esperados.', 1;
    ROLLBACK;

    /* ---------- Caso 2: Proveedor_Modificar ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov HIST 2', @nit = N'NIT-HIST-2', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'NIT-HIST-2');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Proveedor_Modificar @id_proveedor = @prov, @nombre = N'Prov HIST 2 mod', @nit = N'NIT-HIST-2B', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @prov AND nombre = N'Prov HIST 2 mod' AND nit = N'NIT-HIST-2B')
            THROW 51000, N'FALLÓ PRC-02 2a: la modificación debía funcionar.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 2b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Proveedores' AND accion = N'Proveedor modificado'
                       AND CHARINDEX(CONCAT(N'Proveedor ', @prov), referencia) > 0
                       AND CHARINDEX(N'Prov HIST 2', referencia) > 0
                       AND CHARINDEX(N'Prov HIST 2 mod', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 2c: la referencia no contiene anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 3: Proveedor_Deshabilitar ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov HIST 3', @nit = N'NIT-HIST-3', @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'NIT-HIST-3');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Proveedor_Deshabilitar @id_proveedor = @prov, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @prov AND estado = N'Deshabilitado')
            THROW 51000, N'FALLÓ PRC-02 3a: el proveedor debía quedar deshabilitado.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 3b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Proveedores' AND accion = N'Proveedor deshabilitado'
                       AND CHARINDEX(CONCAT(N'Proveedor ', @prov, N': deshabilitado'), referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 3c: la referencia no es la esperada.', 1;
    ROLLBACK;

    /* ---------- Caso 4: Cliente_Registrar ---------- */
    BEGIN TRAN;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        CREATE TABLE #cli_res (id_cliente INT);
        INSERT INTO #cli_res (id_cliente)
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cli HIST 4', @documento = N'DOC-HIST-4', @limite_credito = 50, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #cli_res);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-02 4a: no se conservó id_cliente.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 4b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Clientes' AND accion = N'Cliente registrado'
                       AND CHARINDEX(CONCAT(N'Cliente ', @cli), referencia) > 0
                       AND CHARINDEX(N'Cli HIST 4', referencia) > 0
                       AND CHARINDEX(N'DOC-HIST-4', referencia) > 0
                       AND CHARINDEX(N'límite 50', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 4c: la referencia no contiene el id ni los datos esperados.', 1;
    ROLLBACK;

    /* ---------- Caso 5: Cliente_Modificar con cambio de limite ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cli HIST 5', @documento = N'DOC-HIST-5', @limite_credito = 10, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'DOC-HIST-5');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Cliente_Modificar @id_cliente = @cli, @nombre = N'Cli HIST 5 mod', @documento = N'DOC-HIST-5B', @limite_credito = 20, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND nombre = N'Cli HIST 5 mod' AND documento = N'DOC-HIST-5B' AND limite_credito = 20)
            THROW 51000, N'FALLÓ PRC-02 5a: la modificación debía funcionar.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 5b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Clientes' AND accion = N'Cliente modificado'
                       AND CHARINDEX(N'límite 10.00 -> 20.00', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 5c: la referencia debe incluir "limite <anterior> -> <nuevo>".', 1;
    ROLLBACK;

    /* ---------- Caso 6: Cliente_Modificar sin cambio de limite ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cli HIST 6', @documento = N'DOC-HIST-6', @limite_credito = 10, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'DOC-HIST-6');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Cliente_Modificar @id_cliente = @cli, @nombre = N'Cli HIST 6 mod', @documento = N'DOC-HIST-6B', @limite_credito = 10, @id_usuario = @admin;

        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 6a: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND CHARINDEX(N'límite', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 6b: la referencia no debe contener "limite" si no cambió.', 1;
    ROLLBACK;

    /* ---------- Caso 7: Cliente_Registrar con limite omitido o NULL ---------- */
    BEGIN TRAN;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        CREATE TABLE #cli_res2 (id_cliente INT);
        INSERT INTO #cli_res2 (id_cliente)
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cli HIST 7', @documento = N'DOC-HIST-7', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #cli_res2);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-02 7a: no se conservó id_cliente.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 7b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Clientes' AND accion = N'Cliente registrado'
                       AND CHARINDEX(N'límite 0', referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 7c: la referencia debe contener "limite 0".', 1;
    ROLLBACK;

    /* ---------- Caso 8: Cliente_Deshabilitar ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Cliente_Registrar @nombre = N'Cli HIST 8', @documento = N'DOC-HIST-8', @limite_credito = 0, @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'DOC-HIST-8');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Cliente_Deshabilitar @id_cliente = @cli, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND estado = N'Deshabilitado')
            THROW 51000, N'FALLÓ PRC-02 8a: el cliente debía quedar deshabilitado.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRC-02 8b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Clientes' AND accion = N'Cliente deshabilitado'
                       AND CHARINDEX(CONCAT(N'Cliente ', @cli, N': deshabilitado'), referencia) > 0)
            THROW 51000, N'FALLÓ PRC-02 8c: la referencia no es la esperada.', 1;
    ROLLBACK;

    /* ---------- Caso 9: fallo de permiso ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'Actor PRC02', @usuario = N'actor_prc02', @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'actor_prc02');

        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Proveedor_Registrar @nombre = N'X', @nit = N'NIT-X', @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-02 9a: usuario sin permiso debía fallar con 50003.', 1;
        IF CHARINDEX(N'No tiene permiso para gestionar proveedores.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRC-02 9b: el mensaje de permiso no es el esperado.', 1;
        IF ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0) <> @hist_before THROW 51000, N'FALLÓ PRC-02 9c: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 10: duplicado ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Dup', @nit = N'NIT-DUP', @id_usuario = @admin;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Proveedor_Registrar @nombre = N'Prov Dup 2', @nit = N'NIT-DUP', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-02 10a: NIT duplicado debía fallar con 50001.', 1;
        IF CHARINDEX(N'Ya existe un proveedor con ese NIT.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRC-02 10b: el mensaje de duplicado no es el esperado.', 1;
        IF ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0) <> @hist_before THROW 51000, N'FALLÓ PRC-02 10c: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 11: no existe ---------- */
    BEGIN TRAN;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Proveedor_Modificar @id_proveedor = -999, @nombre = N'x', @nit = N'NIT-X', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-02 11a: proveedor inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El proveedor no existe.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRC-02 11b: el mensaje de no existe no es el esperado.', 1;
        IF ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0) <> @hist_before THROW 51000, N'FALLÓ PRC-02 11c: no debía registrarse historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRC-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO