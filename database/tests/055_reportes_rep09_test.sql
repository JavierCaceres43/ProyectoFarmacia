/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Antigüedad de saldos por cobrar.

   Caso 1: cliente A con 100 corriente + 50 d1_30 + 25 d31_60 + 10 d91_mas.
   Caso 2: cliente B con 30 d1_30.
   Caso 3: cliente C con cuenta pagada/saldo 0 no aparece.
   Caso 4: fecha de corte nula = hoy.
   Caso 5: usuario sin REPORTES_VER -> 50003 con mensaje exacto.

   Un solo resultset permite INSERT...EXEC.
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
    id_cliente INT,
    cliente NVARCHAR(120) COLLATE DATABASE_DEFAULT,
    documentos INT,
    corriente DECIMAL(14,2),
    d1_30 DECIMAL(14,2),
    d31_60 DECIMAL(14,2),
    d61_90 DECIMAL(14,2),
    d91_mas DECIMAL(14,2),
    vencido DECIMAL(14,2),
    total DECIMAL(14,2),
    vencimiento_mas_antiguo DATE
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @corte DATE=@hoy;
    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @sesion INT;
    DECLARE @id1 INT;
    DECLARE @id2 INT;
    DECLARE @id3 INT;
    DECLARE @id_venta INT;

    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente A',N'REP09-A');
    SET @id1=SCOPE_IDENTITY();
    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente B',N'REP09-B');
    SET @id2=SCOPE_IDENTITY();
    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente C',N'REP09-C');
    SET @id3=SCOPE_IDENTITY();

    /* Cliente A */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),100,N'Confirmada',N'Credito',@u,@sesion,@id1);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id1,@id_venta,100,100,DATEADD(DAY,5,@corte),N'Pendiente');

    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),50,N'Confirmada',N'Credito',@u,@sesion,@id1);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id1,@id_venta,50,50,DATEADD(DAY,-10,@corte),N'Vencida');

    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),25,N'Confirmada',N'Credito',@u,@sesion,@id1);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id1,@id_venta,25,25,DATEADD(DAY,-45,@corte),N'Vencida');

    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),10,N'Confirmada',N'Credito',@u,@sesion,@id1);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id1,@id_venta,10,10,DATEADD(DAY,-100,@corte),N'Vencida');

    /* Cliente B */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),30,N'Confirmada',N'Credito',@u,@sesion,@id2);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id2,@id_venta,30,30,DATEADD(DAY,-1,@corte),N'Vencida');

    /* Cliente C: pagada, saldo 0 */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (SYSDATETIME(),1,N'Confirmada',N'Credito',@u,@sesion,@id3);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento,estado)
    VALUES (@id3,@id_venta,1,0,DATEADD(DAY,-5,@corte),N'Pagada');

    INSERT #resultados EXEC dbo.usp_Reporte_AntiguedadCobrar @id_usuario=@u,@fecha_corte=@corte;

    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE id_cliente=@id1 AND documentos=4
          AND corriente=100 AND d1_30=50 AND d31_60=25 AND d61_90=0 AND d91_mas=10
          AND vencido=85 AND total=185
    ) THROW 51000, N'FALLÓ REP-09 1a: tramos o totales del cliente A incorrectos.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE id_cliente=@id1 AND vencimiento_mas_antiguo=DATEADD(DAY,-100,@corte))
        THROW 51000, N'FALLÓ REP-09 1b: vencimiento más antiguo incorrecto.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE id_cliente=@id2 AND documentos=1 AND d1_30=30 AND total=30 AND vencido=30)
        THROW 51000, N'FALLÓ REP-09 2a: cliente B incorrecto.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE id_cliente=@id3)
        THROW 51000, N'FALLÓ REP-09 3a: aparece cliente pagado/saldo cero.', 1;
    PRINT 'CASO 1-3 OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_AntiguedadCobrar @id_usuario=@u,@fecha_corte=NULL;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE id_cliente=@id1 AND corriente=100 AND d1_30=50 AND d31_60=25 AND d91_mas=10)
        THROW 51000, N'FALLÓ REP-09 4a: fecha de corte nula no usa hoy.', 1;
    PRINT 'CASO 4 OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_AntiguedadCobrar @id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 5a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 5b: mensaje incorrecto.', 1;
    PRINT 'CASO 5 OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
