/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Ventas por categoría.

   X: A 2u/subtotal 20 + B 1u/subtotal 10; Y: C 1u/subtotal 20.
   Venta Anulada no cuenta. Categoría sin ventas ausente. Rango vacío.
   Sin permiso. Todo en BEGIN TRAN ... ROLLBACK; no deja datos.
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
    categoria NVARCHAR(80) COLLATE DATABASE_DEFAULT,
    productos INT,
    unidades INT,
    importe DECIMAL(14,2),
    participacion_pct DECIMAL(9,2)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @sesion INT;
    DECLARE @x INT, @y INT, @z INT;
    DECLARE @id1 INT, @id2 INT, @id3 INT, @id4 INT;
    DECLARE @lote1 INT, @lote2 INT, @lote3 INT, @lote4 INT;
    DECLARE @id_venta INT;
    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @momento DATETIME2=DATEADD(HOUR,12,CAST(@hoy AS DATETIME2));
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Categoria(nombre) VALUES (N'REP09Categoria X');
    SET @x=SCOPE_IDENTITY();
    INSERT dbo.Categoria(nombre) VALUES (N'REP09Categoria Y');
    SET @y=SCOPE_IDENTITY();
    INSERT dbo.Categoria(nombre) VALUES (N'REP09Categoria Z');
    SET @z=SCOPE_IDENTITY();

    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Categoria A',N'REP09',N'Caja',1,10,1,0,@x;
    SET @id1=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Categoria B',N'REP09',N'Caja',1,10,1,0,@x;
    SET @id2=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Categoria C',N'REP09',N'Caja',1,20,1,0,@y;
    SET @id3=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Categoria D',N'REP09',N'Caja',1,1,1,0,@z;
    SET @id4=SCOPE_IDENTITY();

    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@id1,N'REP09CAT-A',DATEADD(DAY,365,@hoy),100);
    SET @lote1=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@id2,N'REP09CAT-B',DATEADD(DAY,365,@hoy),100);
    SET @lote2=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@id3,N'REP09CAT-C',DATEADD(DAY,365,@hoy),100);
    SET @lote3=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@id4,N'REP09CAT-D',DATEADD(DAY,365,@hoy),100);
    SET @lote4=SCOPE_IDENTITY();

    /* A + B confirmadas en X */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion)
    VALUES (@momento,30,0,N'Confirmada',N'Contado',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
    VALUES (@id_venta,@id1,@lote1,2,10,0,0);
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
    VALUES (@id_venta,@id2,@lote2,1,10,0,0);

    /* C confirmada en Y */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion)
    VALUES (@momento,20,0,N'Confirmada',N'Contado',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
    VALUES (@id_venta,@id3,@lote3,1,20,0,0);

    /* Anulada A */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,motivo_anulacion,id_usuario,id_sesion)
    VALUES (@momento,50,0,N'Anulada',N'Contado',N'Prueba REP09',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual)
    VALUES (@id_venta,@id1,@lote1,5,10,0,0);

    INSERT #resultados EXEC dbo.usp_Reporte_VentasCategoria
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE categoria=N'REP09Categoria X' AND productos=2 AND unidades=3 AND importe=30 AND participacion_pct=60.00
    ) THROW 51000, N'FALLÓ REP-09 Categoria 1a: X incorrecta.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE categoria=N'REP09Categoria Y' AND productos=1 AND unidades=1 AND importe=20 AND participacion_pct=40.00
    ) THROW 51000, N'FALLÓ REP-09 Categoria 1b: Y incorrecta.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE categoria=N'REP09Categoria Z')
        THROW 51000, N'FALLÓ REP-09 Categoria 1c: categoría sin ventas.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE importe=80 OR unidades=6 OR unidades=8)
        THROW 51000, N'FALLÓ REP-09 Categoria 1d: venta Anulada contada.', 1;
    PRINT 'X + Y + ANULADA + SIN MOVIMIENTO OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_VentasCategoria
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 Categoria 2a: rango vacío.', 1;
    PRINT 'RANGO VACIO OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_VentasCategoria @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 Categoria 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 Categoria 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 categoría';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
