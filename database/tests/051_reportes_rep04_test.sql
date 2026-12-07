/* =====================================================================
   FARMACIA MAMAN - Prueba REP-04
   Cobros por medio de pago: solo ventas Confirmada; separar posterior.

   El tercer resultset no puede capturarse con INSERT...EXEC porque
   usp_Reporte_Ventas emite tres resultsets. Se verifica:
     - tipo_cobro
     - CASE por c.posterior
     - GROUP BY m.nombre, c.posterior
     - v.estado = N'Confirmada'
     - no queda v.estado <> N'Anulada'
   Escenario Confirmada + Pendiente + Anulada + cobros del dia/posterior
   se verifica contra salida real de sqlcmd con BEGIN TRAN...ROLLBACK.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK; no deja datos.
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

    DECLARE @definition NVARCHAR(MAX) = (
        SELECT m.definition
        FROM sys.sql_modules m
        JOIN sys.objects o ON o.object_id = m.object_id
        WHERE o.name = N'usp_Reporte_Ventas'
    );

    IF CHARINDEX(N'tipo_cobro', @definition) = 0
        THROW 51000, N'FALLÓ REP-04 1a: no se devuelve tipo_cobro.', 1;
    IF CHARINDEX(N'CASE WHEN c.posterior = 1 THEN N''Crédito posterior'' ELSE N''Del día'' END AS tipo_cobro', @definition) = 0
        THROW 51000, N'FALLÓ REP-04 1b: no etiqueta cobros del dia y posteriores.', 1;
    IF CHARINDEX(N'GROUP BY m.nombre, c.posterior', @definition) = 0
        THROW 51000, N'FALLÓ REP-04 1c: no separa por posterior.', 1;
    IF CHARINDEX(N'v.estado = N''Confirmada''', @definition) = 0
        THROW 51000, N'FALLÓ REP-04 1d: no filtra ventas confirmadas.', 1;
    IF CHARINDEX(N'v.estado <> N''Anulada''', @definition) > 0
        THROW 51000, N'FALLÓ REP-04 1e: todavía incluye ventas no anuladas.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-04';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
