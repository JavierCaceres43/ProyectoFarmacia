USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* VTA-03: contabilizar devoluciones de venta. Se amplían los CHECK,
   se siembra el modelo y se habilita DevolucionVenta en el generador. */
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Asiento_origen' AND parent_object_id = OBJECT_ID(N'dbo.Asiento'))
    ALTER TABLE dbo.Asiento DROP CONSTRAINT CK_Asiento_origen;
GO
ALTER TABLE dbo.Asiento ADD CONSTRAINT CK_Asiento_origen CHECK (tipo_origen IN
    (N'CostoPropio',N'CostoTercero',N'Ajuste',N'Reversion',N'Depreciacion',N'CobroCredito',N'Gasto',N'PagoProveedor',N'Compra',N'Venta',N'DevolucionVenta'));
GO
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Modelo_tipo' AND parent_object_id = OBJECT_ID(N'dbo.ModeloContable'))
    ALTER TABLE dbo.ModeloContable DROP CONSTRAINT CK_Modelo_tipo;
GO
ALTER TABLE dbo.ModeloContable ADD CONSTRAINT CK_Modelo_tipo CHECK (tipo_operacion IN
    (N'CostoPropio',N'CostoTercero',N'Depreciacion',N'CobroCredito',N'Gasto',N'PagoProveedor',N'Compra',N'Venta',N'DevolucionVenta'));
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_DetModelo_base' AND parent_object_id = OBJECT_ID(N'dbo.DetalleModeloContable'))
    ALTER TABLE dbo.DetalleModeloContable DROP CONSTRAINT CK_DetModelo_base;
GO
ALTER TABLE dbo.DetalleModeloContable ADD CONSTRAINT CK_DetModelo_base CHECK ([base] IN
    (N'DEPRECIACION',N'IMPORTE',N'MONTO',N'OTROS',N'DURABLE',N'MERCADERIA',N'COBRADO',N'CREDITO',N'COSTO',N'TOTAL',N'EFECTO'));
GO
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_DetModelo_cuenta' AND parent_object_id = OBJECT_ID(N'dbo.DetalleModeloContable'))
    ALTER TABLE dbo.DetalleModeloContable DROP CONSTRAINT CK_DetModelo_cuenta;
GO
ALTER TABLE dbo.DetalleModeloContable ADD CONSTRAINT CK_DetModelo_cuenta CHECK ([id_cuenta] IS NOT NULL OR ([base] IN (N'IMPORTE',N'MONTO',N'COBRADO',N'EFECTO')));
GO

IF NOT EXISTS (SELECT 1 FROM dbo.ModeloContable WHERE tipo_operacion = N'DevolucionVenta')
BEGIN
    INSERT dbo.ModeloContable(tipo_operacion, version, estado) VALUES (N'DevolucionVenta', 1, N'Activo');
    DECLARE @modelo INT = SCOPE_IDENTITY();
    INSERT dbo.DetalleModeloContable(id_modelo, id_cuenta, lado, base) VALUES
        (@modelo, 9, N'D', N'TOTAL'),     -- Ventas (ingreso) se reversa
        (@modelo, NULL, N'H', N'EFECTO'), -- Caja o CxC según condición
        (@modelo, 4, N'D', N'COSTO'),     -- Inventario
        (@modelo, 10, N'H', N'COSTO');    -- Costo de ventas
END;
GO

DECLARE @modelo_dev INT = (SELECT TOP 1 id_modelo FROM dbo.ModeloContable WHERE tipo_operacion = N'DevolucionVenta');
IF @modelo_dev IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.DetalleModeloContable WHERE id_modelo = @modelo_dev)
BEGIN
    INSERT dbo.DetalleModeloContable(id_modelo, id_cuenta, lado, base) VALUES
        (@modelo_dev, 9, N'D', N'TOTAL'),
        (@modelo_dev, NULL, N'H', N'EFECTO'),
        (@modelo_dev, 4, N'D', N'COSTO'),
        (@modelo_dev, 10, N'H', N'COSTO');
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarInterno @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @tipo_origen NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio',N'DevolucionVenta')
        THROW 50001, N'Tipo de operación no contabilizable con este procedimiento.', 1;
    CREATE TABLE #base(base NVARCHAR(12), id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @fecha DATE, @glosa NVARCHAR(200), @total DECIMAL(14,2), @estado NVARCHAR(20), @fdt DATETIME2(0), @medio INT, @cuenta_medio INT;
    IF @tipo_origen = N'Venta'
    BEGIN
        SELECT @total = total, @estado = estado, @fdt = fecha FROM dbo.Venta WHERE id_venta = @id_origen;
        IF @estado IS NULL OR @estado <> N'Confirmada' THROW 50001, N'Solo se contabilizan ventas confirmadas.', 1;
        SET @fecha = CAST(@fdt AS DATE); SET @glosa = N'Venta ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        INSERT #base SELECT N'COSTO', NULL, SUM(d.cantidad * p.precio_costo) FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_origen;
        INSERT #base SELECT N'CREDITO', NULL, monto_original FROM dbo.CuentaPorCobrar WHERE id_venta = @id_origen;
        INSERT #base SELECT N'COBRADO', m.id_cuenta_contable, SUM(c.monto) FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
                     WHERE c.id_venta = @id_origen AND c.posterior = 0 GROUP BY m.id_cuenta_contable;
    END
    ELSE IF @tipo_origen = N'Compra'
    BEGIN
        SELECT @total = total, @estado = estado, @fecha = fecha FROM dbo.Compra WHERE id_compra = @id_origen;
        IF @estado IS NULL OR @estado = N'Anulada' THROW 50001, N'La compra no existe o está anulada.', 1;
        SET @glosa = N'Compra ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        INSERT #base SELECT N'MERCADERIA', NULL, COALESCE(SUM(cantidad * costo_unitario),0) + COALESCE((SELECT SUM(importe) FROM dbo.CostoAdicional WHERE id_compra = @id_origen AND cobrado_por = N'Proveedor'),0)
                     FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'Mercaderia';
        INSERT #base SELECT N'DURABLE', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'BienDurable';
        INSERT #base SELECT N'OTROS', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino IN (N'Suministro',N'Gasto');
    END
    ELSE IF @tipo_origen = N'PagoProveedor'
    BEGIN
        SELECT @total = monto, @fecha = fecha, @medio = id_medio FROM dbo.PagoProveedor WHERE id_pago = @id_origen;
        IF @total IS NULL THROW 50001, N'El pago no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Pago a proveedor ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'Gasto'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.Gasto WHERE id_gasto = @id_origen;
        IF @total IS NULL THROW 50001, N'El gasto no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Gasto ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'CostoTercero'
    BEGIN
        SELECT @total = importe, @fecha = fecha FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Tercero';
        IF @total IS NULL THROW 50001, N'El costo adicional de un tercero no existe.', 1;
        SET @glosa = N'Costo adicional (tercero) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total);
    END
    ELSE IF @tipo_origen = N'CostoPropio'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Propio';
        IF @total IS NULL THROW 50001, N'El costo adicional pagado por la farmacia no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Costo adicional (propio) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'DevolucionVenta'
    BEGIN
        SELECT @fecha = d.fecha, @glosa = N'Devolución de venta ' + CAST(@id_origen AS NVARCHAR(10)),
               @total = SUM(ROUND(dv.subtotal * dd.cantidad / dv.cantidad, 2))
        FROM dbo.DevolucionVenta d
        JOIN dbo.DetalleDevVenta dd ON dd.id_devolucion = d.id_devolucion
        JOIN dbo.DetalleVenta dv ON dv.id_detalle = dd.id_detalle_venta
        WHERE d.id_devolucion = @id_origen
        GROUP BY d.fecha;
        IF @total IS NULL THROW 50001, N'La devolución no existe.', 1;
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        INSERT #base VALUES (N'EFECTO',
            (SELECT CASE WHEN v.condicion = N'Contado' THEN 1 ELSE 3 END
             FROM dbo.Venta v WHERE v.id_venta = (SELECT id_venta FROM dbo.DevolucionVenta WHERE id_devolucion = @id_origen)), @total);
        INSERT #base SELECT N'COSTO', NULL, COALESCE(SUM(dd.cantidad * p.precio_costo),0)
        FROM dbo.DetalleDevVenta dd
        JOIN dbo.DetalleVenta dv ON dv.id_detalle = dd.id_detalle_venta
        JOIN dbo.Producto p ON p.id_producto = dv.id_producto
        WHERE dd.id_devolucion = @id_origen AND dd.estado_producto = N'Reutilizable';
    END
    ELSE
    BEGIN
        SELECT @total = monto, @fdt = fecha, @medio = id_medio FROM dbo.Cobro WHERE id_cobro = @id_origen AND posterior = 1;
        IF @total IS NULL THROW 50001, N'El cobro de crédito no existe.', 1;
        SET @fecha = CAST(@fdt AS DATE);
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Cobro de crédito ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    EXEC dbo.usp_Asiento_Construir @tipo_origen, @id_origen, @fecha, @glosa, @id_usuario, @devolver;
END;
GO

CREATE OR ALTER VIEW dbo.vw_OperacionesSinAsiento AS
    SELECT N'Venta' AS tipo_origen, v.id_venta AS id_origen, CAST(v.fecha AS DATE) AS fecha FROM dbo.Venta v
        WHERE v.estado = N'Confirmada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Venta' AND a.id_origen = v.id_venta)
    UNION ALL SELECT N'DevolucionVenta', d.id_devolucion, d.fecha FROM dbo.DevolucionVenta d
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'DevolucionVenta' AND a.id_origen = d.id_devolucion)
    UNION ALL SELECT N'Compra', c.id_compra, c.fecha FROM dbo.Compra c
        WHERE c.estado <> N'Anulada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Compra' AND a.id_origen = c.id_compra)
    UNION ALL SELECT N'PagoProveedor', p.id_pago, p.fecha FROM dbo.PagoProveedor p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'PagoProveedor' AND a.id_origen = p.id_pago)
    UNION ALL SELECT N'Gasto', g.id_gasto, g.fecha FROM dbo.Gasto g
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Gasto' AND a.id_origen = g.id_gasto)
    UNION ALL SELECT N'CobroCredito', c.id_cobro, CAST(c.fecha AS DATE) FROM dbo.Cobro c
        WHERE c.posterior = 1 AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CobroCredito' AND a.id_origen = c.id_cobro)
    UNION ALL SELECT N'CostoTercero', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Tercero' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoTercero' AND a.id_origen = x.id_costo)
    UNION ALL SELECT N'CostoPropio', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Propio' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoPropio' AND a.id_origen = x.id_costo);
GO
/* La devolución genera su asiento automáticamente, igual que la venta. */
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionVenta_Registrar
    @id_venta INT, @motivo NVARCHAR(200), @tipo_efecto NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT, @id_sesion INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_DEVOLVER') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Venta WHERE id_venta = @id_venta AND estado = N'Confirmada') THROW 50001, N'Solo se pueden devolver productos de ventas confirmadas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @tipo_efecto NOT IN (N'Reembolso',N'Cambio',N'NotaCredito') THROW 50001, N'Efecto de devolución inválido.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    DECLARE @id_cliente INT = (SELECT id_cliente FROM dbo.Venta WHERE id_venta = @id_venta);
    CREATE TABLE #dev(n INT IDENTITY(1,1), id_detalle_venta INT, cantidad INT, estado_producto NVARCHAR(12) COLLATE DATABASE_DEFAULT, id_lote INT, valor DECIMAL(14,2));
    INSERT #dev(id_detalle_venta,cantidad,estado_producto,id_lote,valor)
    SELECT j.id_detalle_venta, j.cantidad, j.estado_producto, d.id_lote, ROUND(d.subtotal * j.cantidad / d.cantidad, 2)
    FROM OPENJSON(@detalle) WITH (id_detalle_venta INT '$.id_detalle_venta', cantidad INT '$.cantidad', estado_producto NVARCHAR(12) '$.estado_producto') j
    LEFT JOIN dbo.DetalleVenta d ON d.id_detalle = j.id_detalle_venta AND d.id_venta = @id_venta;
    IF NOT EXISTS (SELECT 1 FROM #dev) THROW 50001, N'La devolución debe tener al menos una línea.', 1;
    IF EXISTS (SELECT 1 FROM #dev WHERE id_lote IS NULL OR cantidad IS NULL OR cantidad <= 0 OR estado_producto NOT IN (N'Reutilizable',N'Danado'))
        THROW 50001, N'Hay líneas inválidas o que no pertenecen a la venta.', 1;
    IF EXISTS (SELECT 1 FROM #dev x JOIN dbo.DetalleVenta d ON d.id_detalle = x.id_detalle_venta
               WHERE x.cantidad + COALESCE((SELECT SUM(dd.cantidad) FROM dbo.DetalleDevVenta dd WHERE dd.id_detalle_venta = d.id_detalle),0) > d.cantidad)
        THROW 50001, N'Se está devolviendo más de lo vendido.', 1;
    DECLARE @valor DECIMAL(14,2) = (SELECT SUM(valor) FROM #dev);
    BEGIN TRAN;
        INSERT dbo.DevolucionVenta(id_venta,fecha,motivo,tipo_efecto,id_usuario) VALUES (@id_venta,CAST(SYSDATETIME() AS DATE),@motivo,@tipo_efecto,@id_usuario);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleDevVenta(id_devolucion,id_detalle_venta,cantidad,estado_producto) SELECT @id,id_detalle_venta,cantidad,estado_producto FROM #dev;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #dev), @lote INT, @cant INT, @est NVARCHAR(12);
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad, @est = estado_producto FROM #dev WHERE n = @i;
            IF @est = N'Reutilizable'
                EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Entrada', @cant, N'Devolución de venta', N'DevVenta', @id, NULL, @id_usuario;
            SET @i += 1;
        END
        DECLARE @resto DECIMAL(14,2) = @valor, @reduccion DECIMAL(14,2) = 0;
        SELECT @reduccion = CASE WHEN saldo < @valor THEN saldo ELSE @valor END FROM dbo.CuentaPorCobrar WHERE id_venta = @id_venta AND estado <> N'Pagada';
        IF @reduccion > 0
        BEGIN
            UPDATE dbo.CuentaPorCobrar SET saldo = saldo - @reduccion, monto_original = CASE WHEN monto_original - @reduccion > 0 THEN monto_original - @reduccion ELSE monto_original END,
                   estado = CASE WHEN saldo - @reduccion = 0 THEN N'Pagada' ELSE estado END WHERE id_venta = @id_venta;
            SET @resto = @valor - @reduccion;
        END
        IF @tipo_efecto = N'Reembolso' AND @resto > 0
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El reembolso en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@resto,N'Reembolso por devolución de venta ' + CAST(@id_venta AS NVARCHAR(10)));
        END
        IF @tipo_efecto = N'NotaCredito' AND @resto > 0
        BEGIN
            IF @id_cliente IS NULL THROW 50001, N'La nota de crédito requiere un cliente identificado.', 1;
            INSERT dbo.SaldoFavorCliente(id_cliente, id_devolucion, monto, saldo, estado)
            VALUES (@id_cliente, @id, @resto, @resto, N'Vigente');
        END
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Devolución de venta registrada', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_GenerarInterno N'DevolucionVenta', @id, @id_usuario, 0;
    SELECT @id AS id_devolucion, @valor AS valor_devuelto;
END;
GO
