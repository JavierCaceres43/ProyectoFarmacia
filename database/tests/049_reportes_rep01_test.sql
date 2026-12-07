/* =====================================================================
   FARMACIA MAMAN - Prueba REP-01
   Los productos se agrupan por id_producto, no por nombre.

   SQL Server no permite INSERT...EXEC capturar un resultset si el
   procedimiento emite otros. Se verifica aqui:
     - marca/presentacion/producto/unidades/valor_al_costo en resultset 1;
     - GROUP BY por id_producto, nombre, marca, presentacion.
   Los casos con datos (mismo nombre/distinta presentacion y dos lotes)
   se verifican con callProc contra el primer resultset real.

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

    DECLARE @query NVARCHAR(MAX) = N'EXEC dbo.usp_Reporte_Inventario @dias_vencimiento = 60, @id_usuario = @id_usuario';
    DECLARE @definition NVARCHAR(MAX) = (
        SELECT m.definition
        FROM sys.sql_modules m
        JOIN sys.objects o ON o.object_id = m.object_id
        WHERE o.name = N'usp_Reporte_Inventario'
    );

    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_exec_describe_first_result_set(@query, NULL, 0) WHERE name = N'producto'
    ) THROW 51000, N'FALLÓ REP-01 1a: no se devuelve producto.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_exec_describe_first_result_set(@query, NULL, 0) WHERE name = N'marca'
    ) THROW 51000, N'FALLÓ REP-01 1b: no se devuelve marca.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_exec_describe_first_result_set(@query, NULL, 0) WHERE name = N'presentacion'
    ) THROW 51000, N'FALLÓ REP-01 1c: no se devuelve presentacion.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_exec_describe_first_result_set(@query, NULL, 0) WHERE name = N'unidades'
    ) THROW 51000, N'FALLÓ REP-01 1d: no se devuelve unidades.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM sys.dm_exec_describe_first_result_set(@query, NULL, 0) WHERE name = N'valor_al_costo'
    ) THROW 51000, N'FALLÓ REP-01 1e: no se devuelve valor_al_costo.', 1;

    IF CHARINDEX(N'GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion', @definition) = 0
        THROW 51000, N'FALLÓ REP-01 1f: no agrupa por id_producto, nombre, marca y presentacion.', 1;
    IF CHARINDEX(N'GROUP BY p.nombre ORDER BY valor_al_costo', @definition) > 0
        THROW 51000, N'FALLÓ REP-01 1g: todavía agrupa por nombre.', 1;

    PRINT 'PRUEBAS COMPLETADAS REP-01';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
