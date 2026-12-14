/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-XX
   usp_Proveedor_Listar y usp_Cliente_Listar ordenan primero las filas
   deshabilitadas cuando se piden con @solo_habilitados = 0, y las
   excluyen cuando @solo_habilitados = 1.

   Casos:
     1. Proveedor deshabilitado -> primera fila del listado completo.
     2. Proveedor deshabilitado -> no aparece con @solo_habilitados = 1.
     3. Cliente deshabilitado  -> primera fila del listado completo.
     4. Cliente deshabilitado  -> no aparece con @solo_habilitados = 1.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @prov INT, @cli INT, @primero INT, @primero_estado NVARCHAR(30);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-XX: no existe el usuario admin.', 1;

    BEGIN TRAN;

        /* ---------- Casos 1 y 2: proveedor deshabilitado ---------- */
        SET @prov = (SELECT TOP 1 id_proveedor FROM dbo.Proveedor WHERE estado = N'Habilitado' ORDER BY id_proveedor);
        IF @prov IS NULL THROW 51000, N'FALLÓ PRC-XX: no hay proveedor habilitado para la prueba.', 1;
        UPDATE dbo.Proveedor SET estado = N'Deshabilitado' WHERE id_proveedor = @prov;

        DECLARE @tp TABLE(id_proveedor INT, nombre NVARCHAR(400), nit NVARCHAR(400), estado NVARCHAR(400),
                          contacto NVARCHAR(400), telefono NVARCHAR(400), correo NVARCHAR(400), direccion NVARCHAR(400),
                          dias_credito INT, saldo_por_pagar DECIMAL(38,2), total_filas INT);
        INSERT @tp EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @tamano = 100;

        SET @primero = (SELECT TOP 1 id_proveedor FROM @tp);
        SET @primero_estado = (SELECT TOP 1 estado FROM @tp);
        IF @primero <> @prov OR @primero_estado <> N'Deshabilitado'
            THROW 51000, N'FALLÓ PRC-XX 1: el proveedor deshabilitado debía ser la primera fila.', 1;

        DELETE @tp;
        INSERT @tp EXEC dbo.usp_Proveedor_Listar @solo_habilitados = 1, @id_usuario_consulta = @admin, @tamano = 100;
        IF EXISTS (SELECT 1 FROM @tp WHERE id_proveedor = @prov)
            THROW 51000, N'FALLÓ PRC-XX 2: el proveedor deshabilitado no debía aparecer con solo habilitados.', 1;

        /* ---------- Casos 3 y 4: cliente deshabilitado ---------- */
        SET @cli = (SELECT TOP 1 id_cliente FROM dbo.Cliente WHERE estado = N'Habilitado' ORDER BY id_cliente);
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-XX: no hay cliente habilitado para la prueba.', 1;
        UPDATE dbo.Cliente SET estado = N'Deshabilitado' WHERE id_cliente = @cli;

        DECLARE @tc TABLE(id_cliente INT, nombre NVARCHAR(400), documento NVARCHAR(400), limite_credito DECIMAL(38,2),
                          estado NVARCHAR(400), tipo_documento NVARCHAR(400), complemento NVARCHAR(400),
                          razon_social NVARCHAR(400), telefono NVARCHAR(400), direccion NVARCHAR(400),
                          correo NVARCHAR(400), dias_credito INT, total_filas INT);
        INSERT @tc EXEC dbo.usp_Cliente_Listar @solo_habilitados = 0, @id_usuario_consulta = @admin, @tamano = 100;

        SET @primero = (SELECT TOP 1 id_cliente FROM @tc);
        SET @primero_estado = (SELECT TOP 1 estado FROM @tc);
        IF @primero <> @cli OR @primero_estado <> N'Deshabilitado'
            THROW 51000, N'FALLÓ PRC-XX 3: el cliente deshabilitado debía ser la primera fila.', 1;

        DELETE @tc;
        INSERT @tc EXEC dbo.usp_Cliente_Listar @solo_habilitados = 1, @id_usuario_consulta = @admin, @tamano = 100;
        IF EXISTS (SELECT 1 FROM @tc WHERE id_cliente = @cli)
            THROW 51000, N'FALLÓ PRC-XX 4: el cliente deshabilitado no debía aparecer con solo habilitados.', 1;

    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRC-XX';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
