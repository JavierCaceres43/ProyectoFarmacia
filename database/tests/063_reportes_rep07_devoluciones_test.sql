/* =====================================================================
   FARMACIA MAMAN - Prueba REP-07
   Devoluciones a proveedor informativas + reembolsos + total_neto.

   SQL Server no permite INSERT...EXEC capturar resultsets individuales
   cuando usp_Reporte_Compras emite dos. Se verifica la definición;
   el escenario con datos se verifica con sqlcmd + BEGIN TRAN...ROLLBACK.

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

    DECLARE @definition NVARCHAR(MAX)=(
        SELECT m.definition FROM sys.sql_modules m JOIN sys.objects o ON o.object_id=m.object_id
        WHERE o.name=N'usp_Reporte_Compras'
    );

    IF CHARINDEX(N'dbo.DevolucionProveedor',@definition)=0 OR CHARINDEX(N'dbo.DetalleDevProveedor',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1a: no lee devoluciones.', 1;
    IF CHARINDEX(N'devoluciones',@definition)=0 OR CHARINDEX(N'unidades_devueltas',@definition)=0 OR CHARINDEX(N'devueltas',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1b: faltan conteo/unidades.', 1;
    IF CHARINDEX(N'dev_reembolso',@definition)=0 OR CHARINDEX(N'dev_nota_credito',@definition)=0 OR CHARINDEX(N'dev_reposicion',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1c: faltan compensaciones.', 1;
    IF CHARINDEX(N'valor_reembolso',@definition)=0 OR CHARINDEX(N'total_neto',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1d: faltan valor_reembolso/total_neto.', 1;
    IF CHARINDEX(N'dp.compensacion = N''Reembolso''',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1e: valor_reembolso no filtra Reembolso.', 1;
    IF CHARINDEX(N'COALESCE(dc.costo_ajustado,dc.costo_unitario)',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1f: costo no usa costo_ajustado/costo_unitario.', 1;
    IF CHARINDEX(N'COUNT(DISTINCT dp.id_devolucion)',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1g: no evita contar dos veces.', 1;
    IF CHARINDEX(N'SUM(dev.valor_reembolso)',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1h: total_neto no resta valor_reembolso.', 1;
    IF CHARINDEX(N'SUM(c.total) - SUM(dev.valor_reembolso)',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1i: total_neto incorrecto.', 1;

    /* No se resta saldo ni se incluye NotaCredito/Reposicion en valor_reembolso. */
    IF CHARINDEX(N'SUM(c.total) - SUM(dev.valor_reembolso) AS saldo_por_pagar',@definition)>0
        THROW 51000, N'FALLÓ REP-07 Dev 1j: no restar saldo_por_pagar.', 1;

    /* Contrato REP-07 + REP-01 + parámetros previos */
    IF CHARINDEX(N'@fecha_base',@definition)=0 OR CHARINDEX(N'@estado',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1k: se perdió REP-07.', 1;
    IF CHARINDEX(N'p.id_producto',@definition)=0 OR CHARINDEX(N'p.marca',@definition)=0 OR CHARINDEX(N'p.presentacion',@definition)=0
        THROW 51000, N'FALLÓ REP-07 Dev 1l: se perdió REP-01.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-07 devoluciones';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
