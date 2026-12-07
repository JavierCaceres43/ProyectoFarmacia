USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* VTA-06: presentación y cantidad_base en el detalle de venta. */
IF NOT EXISTS (SELECT 1 FROM dbo.PresentacionProducto pp WHERE pp.factor = 1 AND pp.estado = N'Habilitada')
BEGIN
    INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta, estado)
    SELECT p.id_producto, N'Unidad base', 1, p.precio_venta, N'Habilitada'
    FROM dbo.Producto p
    WHERE NOT EXISTS (SELECT 1 FROM dbo.PresentacionProducto pp2 WHERE pp2.id_producto = p.id_producto AND pp2.factor = 1);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_Listar @id_producto INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar presentaciones.', 1;
    SELECT pp.id_presentacion, pp.id_producto, pp.nombre, pp.factor, pp.precio_venta
    FROM dbo.PresentacionProducto pp
    WHERE pp.id_producto = @id_producto AND pp.estado = N'Habilitada'
    ORDER BY pp.factor, pp.id_presentacion;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Registrar
    @id_usuario INT, @id_sesion INT, @id_cliente INT = NULL, @detalle NVARCHAR(MAX), @id_autoriza_descuento INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar ventas.', 1;
    EXEC dbo.usp_Venta_LiberarReservasVencidas @devolver = 0;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta')
        THROW 50001, N'Debe tener una caja abierta para registrar ventas.', 1;
    IF @id_cliente IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente AND estado = N'Habilitado') THROW 50001, N'El cliente no existe o está deshabilitado.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #raw(id_producto INT, cantidad INT, desc_manual DECIMAL(12,2), id_presentacion INT NULL);
    INSERT #raw SELECT id_producto, cantidad, COALESCE(descuento_manual,0), id_presentacion
    FROM OPENJSON(@detalle) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad', descuento_manual DECIMAL(12,2) '$.descuento_manual', id_presentacion INT '$.id_presentacion');
    IF NOT EXISTS (SELECT 1 FROM #raw) THROW 50001, N'La venta debe tener al menos un producto.', 1;
    IF EXISTS (SELECT 1 FROM #raw WHERE id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR desc_manual < 0) THROW 50001, N'Hay líneas con producto, cantidad o descuento inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #raw r WHERE r.id_presentacion IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM dbo.PresentacionProducto pp
                               WHERE pp.id_presentacion = r.id_presentacion AND pp.id_producto = r.id_producto AND pp.estado = N'Habilitada'))
        THROW 50001, N'La presentación no existe o no pertenece al producto.', 1;
    CREATE TABLE #req(id_producto INT PRIMARY KEY, cantidad INT, desc_manual DECIMAL(12,2), id_presentacion INT NULL);
    INSERT #req SELECT id_producto, SUM(cantidad), SUM(desc_manual), MIN(id_presentacion) FROM #raw GROUP BY id_producto;
    IF EXISTS (SELECT 1 FROM #req r LEFT JOIN dbo.Producto p ON p.id_producto = r.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;

    BEGIN TRAN;
    CREATE TABLE #pz(n INT IDENTITY(1,1), id_producto INT, id_lote INT, cantidad INT, id_presentacion INT NULL, cantidad_base INT NULL,
                     precio DECIMAL(12,2) NULL, costo DECIMAL(12,4) NULL, id_promocion INT NULL,
                     desc_promo DECIMAL(12,2) NOT NULL DEFAULT 0, desc_manual DECIMAL(12,2) NOT NULL DEFAULT 0);
    ;WITH lotes AS (
        SELECT l.id_lote, l.id_producto, l.cantidad - l.cantidad_reservada AS cantidad, r.cantidad AS req, r.id_presentacion,
               SUM(l.cantidad - l.cantidad_reservada) OVER (PARTITION BY l.id_producto
                    ORDER BY CASE WHEN l.fecha_vencimiento IS NULL THEN 1 ELSE 0 END, l.fecha_vencimiento, l.id_lote ROWS UNBOUNDED PRECEDING) AS acum
        FROM dbo.Lote l WITH (UPDLOCK, HOLDLOCK) JOIN #req r ON r.id_producto = l.id_producto
        WHERE l.estado = N'Disponible' AND l.cantidad - l.cantidad_reservada > 0 AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)))
    INSERT #pz(id_producto,id_lote,cantidad,id_presentacion)
    SELECT id_producto, id_lote, CASE WHEN acum >= req THEN req - (acum - cantidad) ELSE cantidad END, id_presentacion
    FROM lotes WHERE acum - cantidad < req ORDER BY id_producto, acum;

    IF EXISTS (SELECT 1 FROM #req r WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0))
    BEGIN
        DECLARE @pf INT = (SELECT TOP 1 r.id_producto FROM #req r
                           WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0) ORDER BY r.id_producto);
        DECLARE @faltante NVARCHAR(200) = (SELECT nombre FROM dbo.Producto WHERE id_producto = @pf);
        DECLARE @fisico INT = COALESCE((SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @pf AND estado = N'Disponible'
                                        AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0);
        DECLARE @msg NVARCHAR(300) = N'Stock insuficiente para: ' + @faltante + CASE WHEN @fisico >= (SELECT cantidad FROM #req WHERE id_producto = @pf)
                 THEN N'. Hay unidades reservadas por otras ventas pendientes.' ELSE N'.' END;
        THROW 50002, @msg, 1;
    END

    UPDATE z SET precio = p.precio_venta, id_promocion = pv.id_promocion, desc_promo = COALESCE(pv.descuento_unitario,0) * z.cantidad
    FROM #pz z JOIN dbo.Producto p ON p.id_producto = z.id_producto
    OUTER APPLY dbo.fn_PromocionVigente(p.id_producto, p.precio_venta) pv;
    UPDATE z SET id_presentacion = COALESCE(z.id_presentacion, (SELECT TOP 1 pp.id_presentacion FROM dbo.PresentacionProducto pp WHERE pp.id_producto = z.id_producto AND pp.factor = 1 AND pp.estado = N'Habilitada')) FROM #pz z;
    UPDATE z SET cantidad_base = z.cantidad * COALESCE(pp.factor, 1) FROM #pz z LEFT JOIN dbo.PresentacionProducto pp ON pp.id_presentacion = z.id_presentacion;
    UPDATE z SET costo = COALESCE(l.costo_unitario, p.precio_costo) FROM #pz z JOIN dbo.Lote l ON l.id_lote = z.id_lote JOIN dbo.Producto p ON p.id_producto = z.id_producto;
    UPDATE z SET desc_manual = ROUND(r.desc_manual * z.cantidad / r.cantidad, 2) FROM #pz z JOIN #req r ON r.id_producto = z.id_producto;
    UPDATE z SET desc_manual = z.desc_manual + (r.desc_manual - s.tot)
    FROM #pz z JOIN #req r ON r.id_producto = z.id_producto
    JOIN (SELECT id_producto, SUM(desc_manual) AS tot, MIN(n) AS nmin FROM #pz GROUP BY id_producto) s ON s.id_producto = z.id_producto AND s.nmin = z.n;

    IF EXISTS (SELECT 1 FROM #pz WHERE desc_promo + desc_manual > cantidad * precio) THROW 50001, N'El descuento de una línea supera su importe.', 1;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_MANUAL_MAX_PORC',10);
    IF EXISTS (SELECT 1 FROM (SELECT id_producto, SUM(desc_manual) AS dm, SUM(desc_promo) AS dp, SUM(cantidad * precio) AS bruto FROM #pz GROUP BY id_producto) x
               WHERE x.dm > 0 AND (x.dm > x.bruto * @maxpct / 100.0 OR x.dp > 0))
       AND dbo.fn_TienePermiso(COALESCE(@id_autoriza_descuento, @id_usuario), N'DESCUENTO_MANUAL') = 0
        THROW 50003, N'El descuento manual excede el límite o se combina con una promoción: requiere autorización.', 1;

    DECLARE @id INT;
        INSERT dbo.Venta(id_usuario,id_sesion,id_cliente) VALUES (@id_usuario,@id_sesion,@id_cliente);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,id_promocion,costo_unitario,id_presentacion,cantidad_base)
        SELECT @id, id_producto, id_lote, cantidad, precio, desc_promo, desc_manual, id_promocion, costo, id_presentacion, cantidad_base FROM #pz ORDER BY n;
        UPDATE l SET cantidad_reservada = l.cantidad_reservada + x.q
        FROM dbo.Lote l JOIN (SELECT id_lote, SUM(cantidad) AS q FROM #pz GROUP BY id_lote) x ON x.id_lote = l.id_lote;
        UPDATE dbo.Venta SET total = (SELECT SUM(subtotal) FROM dbo.DetalleVenta WHERE id_venta = @id),
                             descuento_total = (SELECT SUM(descuento_promo + descuento_manual) FROM dbo.DetalleVenta WHERE id_venta = @id)
        WHERE id_venta = @id;
    COMMIT;
    SELECT v.id_venta, v.total, v.descuento_total, v.estado FROM dbo.Venta v WHERE v.id_venta = @id;
    SELECT d.id_detalle, p.nombre AS producto, l.numero_lote, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal, d.costo_unitario
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto JOIN dbo.Lote l ON l.id_lote = d.id_lote WHERE d.id_venta = @id;
END;
GO