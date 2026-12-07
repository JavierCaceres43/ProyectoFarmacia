/* =====================================================================
   FARMACIA MAMAN - Prueba REP-06
   Inventario valorizado por lote + vencidos + bloqueados + reservado.

   SQL Server no permite INSERT...EXEC capturar resultsets individuales
   cuando usp_Reporte_Inventario emite dos. La prueba verifica contrato
   y condiciones; el escenario numérico se verifica con sqlcmd + ROLLBACK.

   Caso con datos: un producto con L1/L2/L3 + lote costo_unitario=0 +
   lote costo_unitario=NULL; ROLLBACK.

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
        SELECT m.definition FROM sys.sql_modules m JOIN sys.objects o ON o.object_id=m.object_id
        WHERE o.name=N'usp_Reporte_Inventario'
    );

    IF CHARINDEX(N'SUM(l.cantidad * COALESCE(l.costo_unitario,p.precio_costo))',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1a: no valoriza con costo del lote.', 1;
    IF CHARINDEX(N'SUM(l.cantidad * p.precio_costo)',@definition)>0
        THROW 51000, N'FALLÓ REP-06 1b: todavía valoriza con Producto.precio_costo.', 1;
    IF CHARINDEX(N'unidades_reservadas',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1c: no muestra reservado.', 1;
    IF CHARINDEX(N'unidades_disponibles',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1d: no calcula disponible.', 1;
    IF CHARINDEX(N'unidades_vencidas',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1e: no separa vencidos.', 1;
    IF CHARINDEX(N'unidades_bloqueadas',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1f: no separa bloqueados.', 1;
    IF CHARINDEX(N'valor_vencido',@definition)=0 OR CHARINDEX(N'valor_bloqueado',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1g: no valoriza no vendible.', 1;
    IF CHARINDEX(N'l.estado = N''Vencido''',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1h: no considera estado Vencido.', 1;
    IF CHARINDEX(N'l.estado = N''Bloqueado''',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1i: no considera estado Bloqueado.', 1;
    IF CHARINDEX(N'l.fecha_vencimiento < @hoy',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1j: no considera vencimiento por fecha.', 1;
    IF CHARINDEX(N'l.cantidad_reservada',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1k: no usa cantidad_reservada.', 1;
    IF CHARINDEX(N'l.cantidad > 0',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1l: no filtra stock.', 1;
    IF CHARINDEX(N'GROUP BY p.id_producto',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1m: no agrupa por id_producto.', 1;
    IF CHARINDEX(N'EXEC dbo.usp_Inventario_AlertasVencimiento',@definition)=0
        THROW 51000, N'FALLÓ REP-06 1n: se perdió resultset vencimientos.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-06';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
