/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Utilidad y margen por producto.

   Caso A: 2 u, importe 20, costo lote 4/u -> costo 8, utilidad 12, margen 60.
   Caso B: 1 u, importe 7, costo_unitario NULL, precio_costo 7 ->
           costo 7, utilidad 0, margen 0, lineas_sin_costo=1.
   Venta Anulada de A no se incluye. Rango vacío sin filas.
   Sin REPORTES_VER -> 50003 con mensaje.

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
    producto NVARCHAR(150) COLLATE DATABASE_DEFAULT,
    marca NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    presentacion NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    unidades INT,
    importe DECIMAL(14,2),
    costo DECIMAL(38,4),
    utilidad DECIMAL(38,4),
    margen_pct DECIMAL(9,2),
    lineas_sin_costo INT
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @cat INT=(SELECT TOP(1) id_categoria FROM dbo.Categoria ORDER BY id_categoria);
    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @sesion INT;
    DECLARE @id1 INT, @id2 INT, @lote1 INT, @lote2 INT;
    DECLARE @id_venta INT, @id_detalle_anulada INT;
    DECLARE @hoy DATE=CAST(SYSDATETIME() AS DATE);
    DECLARE @momento DATETIME2=DATEADD(HOUR,12,CAST(@hoy AS DATETIME2));
    DECLARE @desde DATE=@hoy, @hasta DATE=@hoy;

    IF @cat IS NULL THROW 51000, N'FALLÓ REP-09: no existe categoría.', 1;
    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Utilidad A',N'REP09',N'Caja',9,10,1,0,@cat;
    SET @id1=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Utilidad B',N'REP09',N'Caja',7,8,1,0,@cat;
    SET @id2=SCOPE_IDENTITY();

    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad)
    VALUES (@id1,N'REP09UTIL-A',DATEADD(DAY,365,@hoy),100);
    SET @lote1=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad)
    VALUES (@id2,N'REP09UTIL-B',DATEADD(DAY,365,@hoy),100);
    SET @lote2=SCOPE_IDENTITY();

    /* A confirmada */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion)
    VALUES (@momento,20,0,N'Confirmada',N'Contado',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,costo_unitario)
    VALUES (@id_venta,@id1,@lote1,2,10,0,0,4);

    /* B confirmada, sin costo histórico en el lote/detalle */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,id_usuario,id_sesion)
    VALUES (@momento,7,0,N'Confirmada',N'Contado',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,costo_unitario)
    VALUES (@id_venta,@id2,@lote2,1,7,0,0,NULL);

    /* Anulada A, no contar */
    INSERT dbo.Venta(fecha,total,descuento_total,estado,condicion,motivo_anulacion,id_usuario,id_sesion)
    VALUES (@momento,5,0,N'Anulada',N'Contado',N'Prueba REP09',@u,@sesion);
    SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,costo_unitario)
    VALUES (@id_venta,@id1,@lote1,5,1,0,0,1);

    INSERT #resultados EXEC dbo.usp_Reporte_UtilidadProducto
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;

    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE producto=N'REP09Utilidad A'
          AND unidades=2 AND importe=20 AND costo=8 AND utilidad=12 AND margen_pct=60.00 AND lineas_sin_costo=0
    ) THROW 51000, N'FALLÓ REP-09 utilidad 1a: producto A incorrecto.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE producto=N'REP09Utilidad B'
          AND unidades=1 AND importe=7 AND costo=7 AND utilidad=0 AND margen_pct=0.00 AND lineas_sin_costo=1
    ) THROW 51000, N'FALLÓ REP-09 utilidad 1b: producto B / costo NULL incorrecto.', 1;
    IF (SELECT COUNT(*) FROM #resultados WHERE producto=N'REP09Utilidad A') <> 1
        THROW 51000, N'FALLÓ REP-09 utilidad 1c: más de una fila por producto.', 1;
    PRINT 'CASO A-B OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_UtilidadProducto
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 utilidad 2a: rango vacío.', 1;
    PRINT 'RANGO VACIO OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_UtilidadProducto @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 utilidad 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 utilidad 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 utilidad';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
