/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Cierres de caja y diferencias por sesión.

   Cerrada hoy + abierta hoy + cerrada ayer; rango; permiso; vacío.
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
    id_sesion INT,
    caja NVARCHAR(50) COLLATE DATABASE_DEFAULT,
    usuario NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    apertura DATETIME2(0),
    cierre DATETIME2(0),
    estado NVARCHAR(10) COLLATE DATABASE_DEFAULT,
    saldo_inicial DECIMAL(14,2),
    saldo_final DECIMAL(14,2),
    diferencia DECIMAL(14,2)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @caja INT;
    DECLARE @id_cerrada INT, @id_abierta INT, @id_ayer INT;
    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @momento DATETIME2(0)=DATEADD(HOUR,12,CAST(@hoy AS DATETIME2));
    DECLARE @momento_ayer DATETIME2(0)=DATEADD(DAY,-1,@momento);
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    INSERT dbo.Caja(nombre) VALUES (N'REP09 Caja');
    SET @caja=SCOPE_IDENTITY();

    INSERT dbo.SesionCaja(id_caja,id_usuario,apertura,cierre,saldo_inicial,saldo_final,diferencia,estado)
    VALUES (@caja,@u,@momento,DATEADD(HOUR,1,@momento),100,90,-10,N'Cerrada');
    SET @id_cerrada=SCOPE_IDENTITY();

    INSERT dbo.SesionCaja(id_caja,id_usuario,apertura,saldo_inicial,estado)
    VALUES (@caja,@u,DATEADD(HOUR,2,@momento),50,N'Abierta');
    SET @id_abierta=SCOPE_IDENTITY();

    INSERT dbo.SesionCaja(id_caja,id_usuario,apertura,cierre,saldo_inicial,saldo_final,diferencia,estado)
    VALUES (@caja,@u,@momento_ayer,DATEADD(HOUR,1,@momento_ayer),200,210,10,N'Cerrada');
    SET @id_ayer=SCOPE_IDENTITY();

    INSERT #resultados EXEC dbo.usp_Reporte_CierresCaja
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF (SELECT COUNT(*) FROM #resultados WHERE id_sesion IN (@id_cerrada,@id_abierta,@id_ayer)) <> 2
        THROW 51000, N'FALLÓ REP-09 Caja 1a: cantidad de sesiones.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE id_sesion=@id_cerrada AND caja=N'REP09 Caja' AND usuario IS NOT NULL
          AND estado=N'Cerrada' AND saldo_inicial=100 AND saldo_final=90 AND diferencia=-10 AND cierre IS NOT NULL
    ) THROW 51000, N'FALLÓ REP-09 Caja 1b: sesión cerrada incorrecta.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE id_sesion=@id_abierta AND estado=N'Abierta' AND saldo_inicial=50
          AND cierre IS NULL AND saldo_final IS NULL AND diferencia IS NULL
    ) THROW 51000, N'FALLÓ REP-09 Caja 1c: sesión abierta incorrecta.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE id_sesion=@id_ayer)
        THROW 51000, N'FALLÓ REP-09 Caja 1d: sesión fuera de rango.', 1;
    PRINT 'CERRADA + ABIERTA + RANGO OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_CierresCaja
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 Caja 2a: rango vacío.', 1;
    PRINT 'RANGO VACIO OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_CierresCaja @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 Caja 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 Caja 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 caja';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
