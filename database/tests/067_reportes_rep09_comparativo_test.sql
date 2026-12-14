/* =====================================================================
   FARMACIA MAMAN - Prueba REP-09
   Comparativo de ventas por categoría entre dos períodos.

   P1 2026-01: X 30 (2u), Y 20 (1u).
   P2 2026-02: X 45 (3u), Z 10 (1u); X Anulada 99 no cuenta.
   X: 30->45, +15, 50%. Y: 20->0, -20, -100%. Z: 0->10, +10, NULL%.
   Rango vacío. Sin permiso.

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
    categoria NVARCHAR(80) COLLATE DATABASE_DEFAULT,
    importe_1 DECIMAL(14,2),
    unidades_1 INT,
    importe_2 DECIMAL(14,2),
    unidades_2 INT,
    variacion_importe DECIMAL(14,2),
    variacion_pct DECIMAL(9,2)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-09: no existe usuario.', 1;

    DECLARE @caja INT=(SELECT TOP(1) id_caja FROM dbo.Caja ORDER BY id_caja);
    DECLARE @sesion INT;
    DECLARE @x INT, @y INT, @z INT;
    DECLARE @px INT, @py INT, @pz INT;
    DECLARE @lx INT, @ly INT, @lz INT;
    DECLARE @id_venta INT;

    IF @caja IS NULL THROW 51000, N'FALLÓ REP-09: no existe caja.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@caja,@u,0);
    SET @sesion=SCOPE_IDENTITY();

    INSERT dbo.Categoria(nombre) VALUES (N'REP09Comparativo X'); SET @x=SCOPE_IDENTITY();
    INSERT dbo.Categoria(nombre) VALUES (N'REP09Comparativo Y'); SET @y=SCOPE_IDENTITY();
    INSERT dbo.Categoria(nombre) VALUES (N'REP09Comparativo Z'); SET @z=SCOPE_IDENTITY();

    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Cmp A',N'REP09',N'Caja',1,15,1,0,@x; SET @px=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Cmp B',N'REP09',N'Caja',1,20,1,0,@y; SET @py=SCOPE_IDENTITY();
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    SELECT N'REP09Cmp C',N'REP09',N'Caja',1,10,1,0,@z; SET @pz=SCOPE_IDENTITY();

    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@px,N'REP09CMP-A',DATEADD(DAY,365,CAST(SYSDATETIME() AS DATE)),100); SET @lx=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@py,N'REP09CMP-B',DATEADD(DAY,365,CAST(SYSDATETIME() AS DATE)),100); SET @ly=SCOPE_IDENTITY();
    INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad) VALUES (@pz,N'REP09CMP-C',DATEADD(DAY,365,CAST(SYSDATETIME() AS DATE)),100); SET @lz=SCOPE_IDENTITY();

    /* P1: X 2u (30) */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion)
    VALUES ('2026-01-15T10:00:00',30,N'Confirmada',N'Contado',@u,@sesion); SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original) VALUES (@id_venta,@px,@lx,2,15);

    /* P1: Y 1u (20) */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion)
    VALUES ('2026-01-16T10:00:00',20,N'Confirmada',N'Contado',@u,@sesion); SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original) VALUES (@id_venta,@py,@ly,1,20);

    /* P2: X 3u (45) */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion)
    VALUES ('2026-02-10T10:00:00',45,N'Confirmada',N'Contado',@u,@sesion); SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original) VALUES (@id_venta,@px,@lx,3,15);

    /* P2: Z 1u (10) */
    INSERT dbo.Venta(fecha,total,estado,condicion,id_usuario,id_sesion)
    VALUES ('2026-02-11T10:00:00',10,N'Confirmada',N'Contado',@u,@sesion); SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original) VALUES (@id_venta,@pz,@lz,1,10);

    /* P2: X Anulada 99 */
    INSERT dbo.Venta(fecha,total,estado,condicion,motivo_anulacion,id_usuario,id_sesion)
    VALUES ('2026-02-12T10:00:00',99,N'Anulada',N'Contado',N'Prueba REP09',@u,@sesion); SET @id_venta=SCOPE_IDENTITY();
    INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original) VALUES (@id_venta,@px,@lx,5,15);

    INSERT #resultados EXEC dbo.usp_Reporte_ComparativoVentas
        @desde1='2026-01-01',@hasta1='2026-01-31',@desde2='2026-02-01',@hasta2='2026-02-28',@id_usuario=@u;

    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE categoria=N'REP09Comparativo X' AND importe_1=30 AND unidades_1=2 AND importe_2=45 AND unidades_2=3
          AND variacion_importe=15 AND variacion_pct=50.00
    ) THROW 51000, N'FALLÓ REP-09 Cmp 1a: X incorrecta.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE categoria=N'REP09Comparativo Y' AND importe_1=20 AND importe_2=0 AND variacion_importe=-20 AND variacion_pct=-100.00
    ) THROW 51000, N'FALLÓ REP-09 Cmp 1b: Y incorrecta.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE categoria=N'REP09Comparativo Z' AND importe_1=0 AND importe_2=10 AND variacion_importe=10 AND variacion_pct IS NULL
    ) THROW 51000, N'FALLÓ REP-09 Cmp 1c: Z incorrecta o división por cero.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE categoria=N'REP09Comparativo X' AND importe_2 <> 45)
        THROW 51000, N'FALLÓ REP-09 Cmp 1d: X sumó la Anulada.', 1;
    IF (SELECT COUNT(*) FROM #resultados) <> 3
        THROW 51000, N'FALLÓ REP-09 Cmp 1e: filas de más.', 1;
    PRINT 'X + Y + Z + ANULADA + DIVISION OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_ComparativoVentas
        @desde1='2200-01-01',@hasta1='2200-01-02',@desde2='2200-02-01',@hasta2='2200-02-02',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados) THROW 51000, N'FALLÓ REP-09 Cmp 2a: rangos vacíos.', 1;
    PRINT 'RANGOS VACIOS OK';

    DECLARE @p_reportes INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'REPORTES_VER');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_reportes IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_reportes;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_ComparativoVentas
            @desde1='2026-01-01',@hasta1='2026-01-31',@desde2='2026-02-01',@hasta2='2026-02-28',@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-09 Cmp 3a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ REP-09 Cmp 3b: mensaje incorrecto.', 1;
    PRINT 'PERMISO OK';

    PRINT 'PRUEBAS COMPLETADAS REP-09 comparativo';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
