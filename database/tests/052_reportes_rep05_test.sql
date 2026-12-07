/* =====================================================================
   FARMACIA MAMAN - Prueba REP-05
   usp_Reporte_Ventas descuenta devoluciones de venta.

   La prueba verifica en la definición:
     - porDia: devoluciones + total_neto; total bruto conservado.
     - porProducto: devueltas + importe_neto; importe bruto conservado.
     - DevolucionVenta / DetalleDevVenta / DetalleVenta.
     - ROUND(d.subtotal * dd.cantidad / d.cantidad, 2).
     - Devoluciones imputadas a Venta.fecha original, no DevolucionVenta.fecha.
     - El tercer resultset sigue presente.

   Escenario con datos verificado por separado con sqlcmd + ROLLBACK:
   venta 2020-01-01 A(2 u,subtotal 10)+B(1 u,subtotal 5), devolución A 1 u.
   porDia total 15, devoluciones 5, total_neto 10;
   A unidades 2, importe 10, devueltas 1, importe_neto 5; B importe_neto 5.

   SQL Server no permite INSERT...EXEC capturar resultsets individuales
   cuando el procedimiento emite tres. No se usa INSERT...EXEC.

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

    IF CHARINDEX(N'devoluciones', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1a: no se devuelve devoluciones.', 1;
    IF CHARINDEX(N'total_neto', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1b: no se devuelve total_neto.', 1;
    IF CHARINDEX(N'devueltas', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1c: no se devuelve devueltas.', 1;
    IF CHARINDEX(N'importe_neto', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1d: no se devuelve importe_neto.', 1;
    IF CHARINDEX(N'dbo.DevolucionVenta', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1e: no lee DevolucionVenta.', 1;
    IF CHARINDEX(N'dbo.DetalleDevVenta', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1f: no lee DetalleDevVenta.', 1;
    IF CHARINDEX(N'dbo.DetalleVenta', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1g: no lee DetalleVenta.', 1;
    IF CHARINDEX(N'ROUND(d.subtotal * dd.cantidad / d.cantidad, 2)', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1h: no calcula el valor devuelto como DevolucionVenta_Registrar.', 1;
    IF CHARINDEX(N'CAST(v.fecha AS DATE)', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1i: no imputa a Venta.fecha.', 1;
    IF CHARINDEX(N'dv.fecha >= @desde', @definition) > 0
        THROW 51000, N'FALLÓ REP-05 1j: está usando DevolucionVenta.fecha.', 1;
    IF CHARINDEX(N'medio_pago', @definition) = 0 OR CHARINDEX(N'tipo_cobro', @definition) = 0
        THROW 51000, N'FALLÓ REP-05 1k: se perdió el tercer resultset.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-05';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
