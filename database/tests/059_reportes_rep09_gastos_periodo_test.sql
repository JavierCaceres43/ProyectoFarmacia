/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Gastos por periodo.

   Total por clasificacion + tipo; rango; sin permiso; sin datos.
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

CREATE TABLE #resultados (
    clasificacion NVARCHAR(80) COLLATE DATABASE_DEFAULT,
    tipo NVARCHAR(15) COLLATE DATABASE_DEFAULT,
    gastos INT,
    total DECIMAL(14,2)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @medio INT=(SELECT TOP(1) id_medio FROM dbo.MedioPago ORDER BY id_medio);
    IF @medio IS NULL THROW 51000, N'FALLÓ REP-09: no existe medio de pago.', 1;

    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_usuario,id_medio)
    VALUES (N'Operativo',N'REP09Gastos Alquiler',100,@hoy,N'REP09 respaldo',@u,@medio);
    INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_usuario,id_medio)
    VALUES (N'Operativo',N'REP09Gastos Material',50,@hoy,N'REP09 respaldo',@u,@medio);
    INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_usuario,id_medio)
    VALUES (N'CompraInterna',N'REP09Gastos Material',50,@hoy,N'REP09 respaldo',@u,@medio);
    INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_usuario,id_medio)
    VALUES (N'Operativo',N'REP09Gastos Fuera',25,DATEADD(DAY,-1,@hoy),N'REP09 respaldo',@u,@medio);
    INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_usuario,id_medio)
    VALUES (N'Operativo',N'REP09Gastos Fuera',30,DATEADD(DAY,1,@hoy),N'REP09 respaldo',@u,@medio);

    INSERT #resultados EXEC dbo.usp_Reporte_GastosPeriodo
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE clasificacion=N'REP09Gastos Alquiler' AND tipo=N'Operativo' AND gastos=1 AND total=100)
        THROW 51000, N'FALLÓ REP-09 Gastos 1a: Alquiler incorrecto.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE clasificacion=N'REP09Gastos Material' AND tipo=N'Operativo' AND gastos=1 AND total=50)
        THROW 51000, N'FALLÓ REP-09 Gastos 1b: Material operativo incorrecto.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE clasificacion=N'REP09Gastos Material' AND tipo=N'CompraInterna' AND gastos=1 AND total=50)
        THROW 51000, N'FALLÓ REP-09 Gastos 1c: Material compra interna no separado.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE clasificacion=N'REP09Gastos Fuera')
        THROW 51000, N'FALLÓ REP-09 Gastos 1d: gasto fuera de rango.', 1;
    IF (SELECT SUM(total) FROM #resultados WHERE CHARINDEX(N'REP09Gastos',clasificacion) > 0) <> 200
        THROW 51000, N'FALLÓ REP-09 Gastos 1d2: total incorrecto.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE clasificacion=N'TOTAL')
        THROW 51000, N'FALLÓ REP-09 Gastos 1e: fila total inesperada.', 1;
    PRINT 'CASOS CLASIFICACION + TIPO + RANGO OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_GastosPeriodo
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 Gastos 2a: sin datos.', 1;
    PRINT 'SIN DATOS OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_GastosPeriodo @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 Gastos 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 Gastos 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 gastos';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
