/* =====================================================================
   FARMACIA MAMAN - Prueba REP-10
   usp_Inventario_AlertasVencimiento acepta INVENTARIO_CONSULTAR o REPORTES_VER.

   Caso 1: solo REPORTES_VER -> funciona (antes 50003).
   Caso 2: solo INVENTARIO_CONSULTAR -> funciona.
   Caso 3: ambos permisos -> funciona.
   Caso 4: ninguno -> 50003 con mensaje exacto.
   Caso 5: usp_Reporte_Inventario con solo REPORTES_VER -> funciona
           y emite los resultsets `valorizado` y `vencimientos`.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK; no deja datos.
   CATCH interno solo captura ERROR_NUMBER/ERROR_MESSAGE sin ROLLBACK.
   CATCH externo hace ROLLBACK y THROW. XACT_ABORT OFF.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'vendedora');
    IF @u IS NULL SET @u = (SELECT TOP(1) id_usuario FROM dbo.Usuario WHERE usuario <> N'admin' ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-10: no existe usuario de prueba.', 1;

    DECLARE @rol INT = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario = @u);
    DECLARE @p_inventario INT = (SELECT id_permiso FROM dbo.Permiso WHERE nombre = N'INVENTARIO_CONSULTAR');
    DECLARE @p_reportes INT = (SELECT id_permiso FROM dbo.Permiso WHERE nombre = N'REPORTES_VER');
    IF @rol IS NULL OR @p_inventario IS NULL OR @p_reportes IS NULL
        THROW 51000, N'FALLÓ REP-10: faltan rol o permisos sembrados.', 1;

    /* ---------- Caso 1: solo REPORTES_VER ---------- */
    DELETE FROM dbo.RolPermiso WHERE id_rol = @rol AND id_permiso IN (@p_inventario,@p_reportes);
    INSERT dbo.RolPermiso(id_rol,id_permiso) VALUES (@rol,@p_reportes);
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias = 60, @id_usuario_consulta = @u;
    PRINT 'CASO 1 OK';

    /* ---------- Caso 2: solo INVENTARIO_CONSULTAR ---------- */
    DELETE FROM dbo.RolPermiso WHERE id_rol = @rol AND id_permiso IN (@p_inventario,@p_reportes);
    INSERT dbo.RolPermiso(id_rol,id_permiso) VALUES (@rol,@p_inventario);
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias = 60, @id_usuario_consulta = @u;
    PRINT 'CASO 2 OK';

    /* ---------- Caso 3: ambos ---------- */
    INSERT dbo.RolPermiso(id_rol,id_permiso) VALUES (@rol,@p_reportes);
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias = 60, @id_usuario_consulta = @u;
    PRINT 'CASO 3 OK';

    /* ---------- Caso 4: ninguno ---------- */
    DELETE FROM dbo.RolPermiso WHERE id_rol = @rol AND id_permiso IN (@p_inventario,@p_reportes);
    DECLARE @numero INT = 0;
    DECLARE @mensaje NVARCHAR(4000) = N'';
    BEGIN TRY
        EXEC dbo.usp_Inventario_AlertasVencimiento @dias = 60, @id_usuario_consulta = @u;
    END TRY
    BEGIN CATCH
        SET @numero = ERROR_NUMBER();
        SET @mensaje = ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-10 4a: número de error incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para consultar el inventario.'
        THROW 51000, N'FALLÓ REP-10 4b: mensaje de error incorrecto.', 1;
    PRINT 'CASO 4 OK';

    /* ---------- Caso 5: reporte completo con solo REPORTES_VER ---------- */
    INSERT dbo.RolPermiso(id_rol,id_permiso) VALUES (@rol,@p_reportes);
    PRINT 'CASO 5 - resultset valorizado + vencimientos:';
    EXEC dbo.usp_Reporte_Inventario @dias_vencimiento = 60, @id_usuario = @u;
    PRINT 'CASO 5 OK';

    PRINT 'PRUEBAS COMPLETADAS REP-10';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
