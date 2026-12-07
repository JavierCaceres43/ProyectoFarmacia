/* =====================================================================
   FARMACIA MAMAN - Prueba REP-07
   usp_Reporte_Compras: @fecha_base Factura/Recepcion + @estado.

   Casos:
     1. @fecha_base=Otra -> 50001 con mensaje.
     2. @estado=Inexistente -> 50001 con mensaje.
     3. Caso valido sin error.
     4. Usuario sin REPORTES_VER -> 50003 con mensaje.
     5. Contrato conserva columnas y condiciones REP-01.

   Escenario con datos verificado por separado con sqlcmd + ROLLBACK.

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

    DECLARE @u INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @u IS NULL SET @u = (SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-07: no existe usuario.', 1;

    DECLARE @desde DATE = '2026-01-01';
    DECLARE @hasta DATE = '2026-12-31';
    DECLARE @numero INT = 0;
    DECLARE @mensaje NVARCHAR(4000) = N'';

    /* Caso 1: fecha base invalida */
    BEGIN TRY
        EXEC dbo.usp_Reporte_Compras @desde=@desde,@hasta=@hasta,@id_usuario=@u,@fecha_base=N'Otra';
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50001 THROW 51000, N'FALLÓ REP-07 1a: número incorrecto.', 1;
    IF @mensaje <> N'El parámetro @fecha_base debe ser Factura o Recepcion.'
        THROW 51000, N'FALLÓ REP-07 1b: mensaje incorrecto.', 1;
    PRINT 'CASO 1 OK';

    /* Caso 2: estado invalido */
    SET @numero=0; SET @mensaje=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_Compras @desde=@desde,@hasta=@hasta,@id_usuario=@u,@estado=N'Inexistente';
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50001 THROW 51000, N'FALLÓ REP-07 2a: número incorrecto.', 1;
    IF @mensaje <> N'El parámetro @estado no es válido.'
        THROW 51000, N'FALLÓ REP-07 2b: mensaje incorrecto.', 1;
    PRINT 'CASO 2 OK';

    /* Caso 3: combinacion valida */
    EXEC dbo.usp_Reporte_Compras
        @desde=@desde,@hasta=@hasta,@id_usuario=@u,
        @fecha_base=N'Recepcion',@estado=N'Recibida parcial';
    PRINT 'CASO 3 OK';

    /* Caso 4: sin permiso */
    DECLARE @p_reportes INT = (SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    SET @numero=0; SET @mensaje=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_Compras @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-07 4a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-07 4b: mensaje incorrecto.', 1;
    PRINT 'CASO 4 OK';

    /* Caso 5: contrato REP-01 + firma REP-07 */
    DECLARE @definition NVARCHAR(MAX) = (
        SELECT m.definition FROM sys.sql_modules m JOIN sys.objects o ON o.object_id=m.object_id
        WHERE o.name=N'usp_Reporte_Compras'
    );
    IF CHARINDEX(N'p.id_producto',@definition)=0 OR CHARINDEX(N'p.marca',@definition)=0 OR CHARINDEX(N'p.presentacion',@definition)=0
        THROW 51000, N'FALLÓ REP-07 5a: se perdió REP-01.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.parameters WHERE object_id=OBJECT_ID(N'dbo.usp_Reporte_Compras') AND name=N'@fecha_base')
        THROW 51000, N'FALLÓ REP-07 5b: falta @fecha_base.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.parameters WHERE object_id=OBJECT_ID(N'dbo.usp_Reporte_Compras') AND name=N'@estado')
        THROW 51000, N'FALLÓ REP-07 5c: falta @estado.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-07';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
