/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Ventas por vendedor.

   A: confirmada Contado 10 + confirmada Credito 5 + confirmada sin cliente 0
      + Anulada 99. B: confirmada 7 con cliente.
   A total=15, ventas=3, contado=10, credito=5, ticket=5; B total=7.
   Rango vacío; permiso. Todo en BEGIN TRAN...ROLLBACK; no deja datos.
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
    vendedor NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    usuario_login NVARCHAR(50) COLLATE DATABASE_DEFAULT,
    ventas INT,
    clientes INT,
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

    DECLARE @rol INT=(SELECT TOP(1) id_rol FROM dbo.Rol ORDER BY id_rol);
    DECLARE @a INT, @b INT, @id_cliente INT, @id_cliente2 INT, @sesion INT, @id_venta INT;
    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @momento DATETIME2(0)=DATEADD(HOUR,12,CAST(@hoy AS DATETIME2));
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,id_rol)
    VALUES (N'REP09Vendedor A',N'REP09VendedorA',N'x',@rol);
    SET @a=SCOPE_IDENTITY();
    INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,id_rol)
    VALUES (N'REP09Vendedor B',N'REP09VendedorB',N'x',@rol);
    SET @b=SCOPE_IDENTITY();

    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente A',N'REP09-VA');
    SET @id_cliente=SCOPE_IDENTITY();
    INSERT dbo.Cliente(nombre,documento) VALUES (N'REP09 Cliente B',N'REP09-VB');
    SET @id_cliente2=SCOPE_IDENTITY();

    /* A1 contado + A1 crédito */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,10,1,N'Confirmada',N'Contado',@a,@sesion,@id_cliente);
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,5,0,N'Confirmada',N'Credito',@a,@sesion,@id_cliente);

    /* A sin cliente */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,0,0,N'Confirmada',N'Contado',@a,@sesion,NULL);

    /* A anulada */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,motivo_anulacion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,99,0,N'Anulada',N'Contado',N'Prueba REP09',@a,@sesion,@id_cliente);

    /* B */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion,id_cliente)
    VALUES (@momento,7,0,N'Confirmada',N'Contado',@b,@sesion,@id_cliente2);

    INSERT #resultados EXEC dbo.usp_Reporte_VentasVendedor
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF (SELECT COUNT(*) FROM #resultados WHERE vendedor=N'REP09Vendedor A') <> 1
        THROW 51000, N'FALLÓ REP-09 Vendedor 1a: vendedor A.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE vendedor=N'REP09Vendedor A' AND usuario_login=N'REP09VendedorA'
          AND ventas=3 AND clientes=1 AND total=15 AND descuentos=1
          AND contado=10 AND credito=5 AND ticket_promedio=5.00 AND ultima_venta IS NOT NULL
    ) THROW 51000, N'FALLÓ REP-09 Vendedor 1b: totales de A incorrectos.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE vendedor=N'REP09Vendedor B' AND ventas=1 AND clientes=1 AND total=7 AND ticket_promedio=7.00
    ) THROW 51000, N'FALLÓ REP-09 Vendedor 1c: B incorrecto.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE vendedor=N'REP09Vendedor A' AND total=114 OR vendedor=N'REP09Vendedor A' AND total=99)
        THROW 51000, N'FALLÓ REP-09 Vendedor 1d: venta Anulada.', 1;
    PRINT 'A + B + SIN CLIENTE + ANULADA OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_VentasVendedor
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 Vendedor 2a: rango vacío.', 1;
    PRINT 'RANGO VACIO OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @id_rol_permiso INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @id_rol_permiso IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@id_rol_permiso AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_VentasVendedor @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 Vendedor 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 Vendedor 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 vendedor';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
