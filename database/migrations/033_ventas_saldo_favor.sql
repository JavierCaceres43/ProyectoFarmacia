USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* VTA-02: nota de crédito genera saldo a favor y ese saldo se puede usar
   como medio de pago en usp_Cobro_Registrar (parámetro opcional al final). */
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Medio_tipo' AND parent_object_id = OBJECT_ID(N'dbo.MedioPago'))
    ALTER TABLE dbo.MedioPago DROP CONSTRAINT CK_Medio_tipo;
GO
ALTER TABLE dbo.MedioPago ADD CONSTRAINT CK_Medio_tipo CHECK (tipo IN (N'NoEfectivo', N'Efectivo', N'SaldoFavor'));
GO
IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE tipo = N'SaldoFavor')
    INSERT dbo.MedioPago(nombre, tipo, exige_referencia, estado, id_cuenta_contable)
    VALUES (N'Saldo a favor', N'SaldoFavor', 0, N'Habilitado', 3);
GO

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
    SELECT @id AS id_devolucion, @valor AS valor_devuelto;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SaldoFavor_Listar @id_cliente INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'VENTAS_REGISTRAR', N'CREDITO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar saldos a favor.', 1;
    SELECT s.id_saldo, s.id_cliente, c.nombre AS cliente, s.monto, s.saldo, s.estado, s.fecha
    FROM dbo.SaldoFavorCliente s JOIN dbo.Cliente c ON c.id_cliente = s.id_cliente
    WHERE (@id_cliente IS NULL OR s.id_cliente = @id_cliente) AND s.estado = N'Vigente' AND s.saldo > 0
    ORDER BY s.fecha;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Registrar
    @id_venta INT, @id_medio INT, @monto DECIMAL(14,2), @referencia NVARCHAR(60) = NULL, @id_usuario INT, @id_saldo INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar cobros.', 1;
    DECLARE @total DECIMAL(14,2), @estado NVARCHAR(12), @id_sesion INT, @cobrado DECIMAL(14,2), @id_cliente_venta INT;
    BEGIN TRAN;
    SELECT @total = total, @estado = estado, @id_sesion = id_sesion, @id_cliente_venta = id_cliente
    FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden registrar cobros en ventas pendientes.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    SET @cobrado = COALESCE((SELECT SUM(monto) FROM dbo.Cobro WHERE id_venta = @id_venta),0);
    IF @cobrado + @monto > @total THROW 50001, N'El cobro supera el total de la venta.', 1;

    IF @id_saldo IS NOT NULL
    BEGIN
        DECLARE @saldo DECIMAL(14,2), @id_cliente_saldo INT;
        IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio = @id_medio AND tipo = N'SaldoFavor' AND estado = N'Habilitado')
            THROW 50001, N'El medio de pago debe ser Saldo a favor.', 1;
        SELECT @saldo = saldo, @id_cliente_saldo = id_cliente FROM dbo.SaldoFavorCliente
        WHERE id_saldo = @id_saldo AND estado = N'Vigente';
        IF @saldo IS NULL THROW 50001, N'El saldo a favor no existe o está agotado.', 1;
        IF @id_cliente_venta IS NULL OR @id_cliente_venta <> @id_cliente_saldo
            THROW 50001, N'El saldo a favor no pertenece al cliente de la venta.', 1;
        IF @monto > @saldo THROW 50001, N'El cobro supera el saldo a favor.', 1;
        UPDATE dbo.SaldoFavorCliente SET saldo = saldo - @monto,
               estado = CASE WHEN saldo - @monto = 0 THEN N'Agotado' ELSE estado END
        WHERE id_saldo = @id_saldo;
        INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia,posterior)
        VALUES (@id_venta,@id_medio,NULL,@monto,@referencia,0);
        COMMIT;
        SELECT SCOPE_IDENTITY() AS id_cobro, @cobrado + @monto AS cobrado, @total - @cobrado - @monto AS pendiente;
        RETURN;
    END

    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    IF @tipo = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta')
        THROW 50001, N'El cobro en efectivo requiere una caja abierta.', 1;
    INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia) VALUES (@id_venta,@id_medio,CASE WHEN @tipo = N'Efectivo' THEN @id_sesion END,@monto,@referencia);
    COMMIT;
    SELECT SCOPE_IDENTITY() AS id_cobro, @cobrado + @monto AS cobrado, @total - @cobrado - @monto AS pendiente;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Venta_ObtenerComprobante @id_venta INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para ver comprobantes.', 1;
    SELECT v.id_venta, v.id_cliente, v.fecha, v.estado, v.condicion, v.total, v.descuento_total, u.nombre AS atendido_por, c.nombre AS cliente, c.documento
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente WHERE v.id_venta = @id_venta;
    SELECT p.nombre, p.presentacion, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_venta ORDER BY d.id_detalle;
    SELECT c.id_cobro, m.nombre AS medio, c.monto, c.referencia
    FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_venta = @id_venta ORDER BY c.id_cobro;
END;
GO