/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Ventas por cliente.

   Caso A: ventas confirmada Contado 10 + Credito 5 + Anulada 99.
   Caso A2: homonimo con documento distinto + venta 2.
   Sin cliente: venta 3. Rango vacío. Sin permiso.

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
    cliente NVARCHAR(120) COLLATE DATABASE_DEFAULT,
    documento NVARCHAR(20) COLLATE DATABASE_DEFAULT,
    ventas INT,
    total DECIMAL(14,2),
    descuentos DECIMAL(14,2),
    contado DECIMAL(14,2),
    credito DECIMAL(14,2),
    ticket_promedio DECIMAL(14,2),
    ultima_venta DATETIME2(0)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @sesion INT;
    DECLARE @a INT, @a2 INT;
    DECLARE @id_venta INT;
    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @momento DATETIME2(0)=DATEADD(HOUR,12,CAST(@hoy AS DATETIME2));
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente',N'REP09-A-1');
    SET @a=SCOPE_IDENTITY();
    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente',N'REP09-A-2');
    SET @a2=SCOPE_IDENTITY();

    /* A1 contado + A1 crédito */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,10,1,N'Confirmada',N'Contado',@u,@sesion,@a);
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,5,0,N'Confirmada',N'Credito',@u,@sesion,@a);

    /* A1 anulada */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,motivo_anulacion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,99,0,N'Anulada',N'Contado',N'Prueba REP09',@u,@sesion,@a);

    /* A2 homónimo */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,2,0,N'Confirmada',N'Contado',@u,@sesion,@a2);

    /* sin cliente */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,3,0,N'Confirmada',N'Contado',@u,@sesion,NULL);

    INSERT #resultados EXEC dbo.usp_Reporte_VentasCliente
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF (SELECT COUNT(*) FROM #resultados WHERE documento=N'REP09-A-1') <> 1
        THROW 51000, N'FALLÓ REP-09 VC 1a: cliente A no aparece exactamente una vez.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE documento=N'REP09-A-1' AND ventas=2 AND total=15 AND descuentos=1
          AND contado=10 AND credito=5 AND ticket_promedio=7.50
    ) THROW 51000, N'FALLÓ REP-09 VC 1b: totales del cliente A incorrectos.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE documento=N'REP09-A-2' AND ventas=1 AND total=2)
        THROW 51000, N'FALLÓ REP-09 VC 1c: homónimo no separado.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE cliente=N'(sin cliente)' AND documento IS NULL AND ventas=1 AND total=3 AND ticket_promedio=3
    ) THROW 51000, N'FALLÓ REP-09 VC 1d: venta sin cliente incorrecta.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE total=114 OR total=99 OR total=109 OR total=14 OR total=17)
        THROW 51000, N'FALLÓ REP-09 VC 1e: aparece venta Anulada.', 1;
    PRINT 'CASO A + HOMONIMOS + SIN CLIENTE + ANULADA OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_VentasCliente
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 VC 2a: rango vacío.', 1;
    PRINT 'RANGO VACIO OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_VentasCliente @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 VC 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 VC 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 ventas-cliente';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
