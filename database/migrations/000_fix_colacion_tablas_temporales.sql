USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 000: TRV-11 - COLLATE DATABASE_DEFAULT en tablas temporales
-- tempdb y la base pueden tener collations distintas; sin esto las comparaciones
-- entre #tabla.columna y tabla.columna fallan (Cannot resolve the collation conflict).
-- Solo cambian las lineas CREATE TABLE # de estos procedimientos (generado por script).
-- ============================================================

-- usp_Compra_Registrar
CREATE OR ALTER PROCEDURE dbo.usp_Compra_Registrar
    @id_proveedor INT, @fecha DATE, @documento_ref NVARCHAR(50), @condicion_pago NVARCHAR(10), @detalle NVARCHAR(MAX),
    @id_usuario INT, @id_medio_pago INT = NULL, @referencia_pago NVARCHAR(60) = NULL, @id_sesion INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @condicion_pago NOT IN (N'Contado',N'Credito') THROW 50001, N'La condición de pago debe ser Contado o Credito.', 1;
    IF @condicion_pago = N'Contado'
    BEGIN
        IF @id_medio_pago IS NULL THROW 50001, N'Una compra al contado requiere el medio de pago con el que se paga.', 1;
        IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'Una compra al contado incluye el pago: requiere permiso para pagar a proveedores.', 1;
    END
    ELSE IF @id_medio_pago IS NOT NULL THROW 50001, N'Una compra a crédito no lleva pago inmediato: regístrela sin medio de pago y pague después.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor AND estado = N'Habilitado') THROW 50001, N'El proveedor no existe o está deshabilitado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Compra WHERE id_proveedor = @id_proveedor AND documento_ref = @documento_ref) THROW 50001, N'Ya existe una compra de ese proveedor con ese documento.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #det(id_producto INT, cantidad INT, costo_unitario DECIMAL(12,4), destino NVARCHAR(12) COLLATE DATABASE_DEFAULT);
    INSERT #det SELECT id_producto, cantidad, costo_unitario, COALESCE(destino,N'Mercaderia')
    FROM OPENJSON(@detalle) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad', costo_unitario DECIMAL(12,4) '$.costo_unitario', destino NVARCHAR(12) '$.destino');
    IF NOT EXISTS (SELECT 1 FROM #det) THROW 50001, N'La compra debe tener al menos un producto.', 1;
    IF EXISTS (SELECT 1 FROM #det WHERE id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo_unitario IS NULL OR costo_unitario < 0)
        THROW 50001, N'Hay líneas con producto, cantidad o costo inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #det WHERE destino NOT IN (N'Mercaderia',N'Suministro',N'Gasto',N'BienDurable')) THROW 50001, N'Hay líneas con un destino inválido.', 1;
    IF EXISTS (SELECT id_producto FROM #det GROUP BY id_producto HAVING COUNT(*) > 1) THROW 50001, N'Un producto no puede repetirse en la misma compra.', 1;
    IF EXISTS (SELECT 1 FROM #det d LEFT JOIN dbo.Producto p ON p.id_producto = d.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    DECLARE @id INT, @total DECIMAL(14,2) = (SELECT SUM(cantidad * costo_unitario) FROM #det);
    BEGIN TRAN;
        INSERT dbo.Compra(fecha,documento_ref,condicion_pago,total,saldo_por_pagar,id_proveedor,id_usuario)
        VALUES (@fecha,@documento_ref,@condicion_pago,@total,@total,@id_proveedor,@id_usuario);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra,id_producto,cantidad,costo_unitario,destino,costo_ajustado)
        SELECT @id,id_producto,cantidad,costo_unitario,destino,costo_unitario FROM #det;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Compra registrada', @id;
        IF @condicion_pago = N'Contado'
        BEGIN
            EXEC dbo.usp_PagoProveedor_Registrar @id, @total, @fecha, @id_medio_pago, @referencia_pago, @id_sesion, @id_usuario;
            -- el saldo final debe corresponder a la operación: una compra al contado no puede quedar con deuda
            IF (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @id) <> 0
                THROW 50001, N'La compra al contado debe quedar sin saldo por pagar.', 1;
        END
    COMMIT;
    IF @condicion_pago = N'Contado'
    BEGIN
        DECLARE @pago INT = (SELECT TOP 1 id_pago FROM dbo.PagoProveedor WHERE id_compra = @id ORDER BY id_pago);
        EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @pago, @id_usuario;
    END
    SELECT @id AS id_compra, @total AS total;
END;
GO

-- usp_Recepcion_Registrar
CREATE OR ALTER PROCEDURE dbo.usp_Recepcion_Registrar @id_compra INT, @fecha DATE, @detalle NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RECEPCION_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar recepciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional c WHERE c.id_compra = @id_compra AND NOT EXISTS (SELECT 1 FROM dbo.DistribucionCosto d WHERE d.id_costo = c.id_costo))
        THROW 50001, N'Hay costos adicionales sin repartir: calcule su distribución (usp_DistribucionCosto_Calcular) antes de recibir la mercadería.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #rec(id_detalle_compra INT, cant_recibida INT, cant_danada INT, numero_lote NVARCHAR(50) COLLATE DATABASE_DEFAULT, fecha_vencimiento DATE);
    INSERT #rec SELECT id_detalle_compra, cant_recibida, COALESCE(cant_danada,0), NULLIF(LTRIM(RTRIM(numero_lote)),N''), fecha_vencimiento
    FROM OPENJSON(@detalle) WITH (id_detalle_compra INT '$.id_detalle_compra', cant_recibida INT '$.cant_recibida', cant_danada INT '$.cant_danada',
                                  numero_lote NVARCHAR(50) '$.numero_lote', fecha_vencimiento DATE '$.fecha_vencimiento');
    IF NOT EXISTS (SELECT 1 FROM #rec) THROW 50001, N'La recepción debe tener al menos una línea.', 1;
    IF EXISTS (SELECT 1 FROM #rec r LEFT JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra AND d.id_compra = @id_compra WHERE d.id_detalle IS NULL)
        THROW 50001, N'Hay líneas que no pertenecen a la compra.', 1;
    IF EXISTS (SELECT 1 FROM #rec WHERE cant_recibida < 0 OR cant_danada < 0 OR cant_danada > cant_recibida) THROW 50001, N'Cantidades recibidas o dañadas inválidas.', 1;
    -- no se puede recibir más de lo comprado (contando lo ya confirmado)
    IF EXISTS (SELECT 1 FROM #rec r JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra
               WHERE r.cant_recibida + COALESCE((SELECT SUM(dr.cant_recibida) FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion rc ON rc.id_recepcion = dr.id_recepcion
                                                  WHERE dr.id_detalle_compra = d.id_detalle AND rc.estado = N'Confirmada'),0) > d.cantidad)
        THROW 50001, N'Se está recibiendo más de lo comprado.', 1;
    -- productos que controlan lote exigen número de lote y vencimiento futuro
    IF EXISTS (SELECT 1 FROM #rec r JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra JOIN dbo.Producto p ON p.id_producto = d.id_producto
               WHERE d.destino = N'Mercaderia' AND p.controla_lote = 1 AND r.cant_recibida - r.cant_danada > 0
                 AND (r.numero_lote IS NULL OR r.fecha_vencimiento IS NULL))
        THROW 50001, N'Los productos con control de lote exigen número de lote y fecha de vencimiento.', 1;
    IF EXISTS (SELECT 1 FROM #rec WHERE fecha_vencimiento IS NOT NULL AND fecha_vencimiento <= CAST(SYSDATETIME() AS DATE) AND cant_recibida - cant_danada > 0)
        THROW 50001, N'No se puede recibir mercadería ya vencida; regístrela como dañada.', 1;
    BEGIN TRAN;
        INSERT dbo.Recepcion(id_compra,fecha,id_usuario) VALUES (@id_compra,@fecha,@id_usuario);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion,id_detalle_compra,cant_recibida,cant_danada,numero_lote,fecha_vencimiento)
        SELECT @id,id_detalle_compra,cant_recibida,cant_danada,numero_lote,fecha_vencimiento FROM #rec;
    COMMIT;
    SELECT @id AS id_recepcion;
END;
GO

-- usp_Recepcion_Confirmar
CREATE OR ALTER PROCEDURE dbo.usp_Recepcion_Confirmar @id_recepcion INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RECEPCION_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar recepciones.', 1;
    DECLARE @id_compra INT, @estado NVARCHAR(10);
    SELECT @id_compra = id_compra, @estado = estado FROM dbo.Recepcion WHERE id_recepcion = @id_recepcion;
    IF @id_compra IS NULL THROW 50001, N'La recepción no existe.', 1;
    IF @estado = N'Confirmada' THROW 50001, N'La recepción ya fue confirmada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional c WHERE c.id_compra = @id_compra AND NOT EXISTS (SELECT 1 FROM dbo.DistribucionCosto d WHERE d.id_costo = c.id_costo))
        THROW 50001, N'Hay costos adicionales sin repartir: calcule su distribución (usp_DistribucionCosto_Calcular) antes de recibir la mercadería.', 1;
    CREATE TABLE #r(id_detalle INT, id_producto INT, buenas INT, numero_lote NVARCHAR(50) COLLATE DATABASE_DEFAULT, fecha_vencimiento DATE, costo DECIMAL(12,4), id_lote INT NULL);
    INSERT #r(id_detalle,id_producto,buenas,numero_lote,fecha_vencimiento,costo)
    SELECT dr.id_detalle, d.id_producto, dr.cant_recibida - dr.cant_danada,
           CASE WHEN p.controla_lote = 1 THEN dr.numero_lote ELSE N'SIN-LOTE' END,
           CASE WHEN p.controla_lote = 1 THEN dr.fecha_vencimiento ELSE NULL END, COALESCE(d.costo_ajustado,d.costo_unitario)
    FROM dbo.DetalleRecepcion dr JOIN dbo.DetalleCompra d ON d.id_detalle = dr.id_detalle_compra JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE dr.id_recepcion = @id_recepcion AND d.destino = N'Mercaderia' AND dr.cant_recibida - dr.cant_danada > 0;
    -- no se recibe mercadería sobre un lote existente que está bloqueado o vencido
    IF EXISTS (SELECT 1 FROM #r r JOIN dbo.Lote l ON l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote
               WHERE l.estado IN (N'Bloqueado',N'Vencido') OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE))
        THROW 50002, N'La recepción incluye un lote que ya existe como bloqueado o vencido. Use otro número de lote o desbloquéelo antes de recibir.', 1;
    BEGIN TRAN;
        INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad,id_detalle_recepcion)
        SELECT r.id_producto, r.numero_lote, r.fecha_vencimiento, 0, r.id_detalle FROM #r r
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Lote l WHERE l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote);
        UPDATE r SET id_lote = l.id_lote FROM #r r JOIN dbo.Lote l ON l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote;
        UPDATE l SET cantidad = l.cantidad + r.buenas, estado = CASE WHEN l.estado = N'Agotado' THEN N'Disponible' ELSE l.estado END
        FROM dbo.Lote l JOIN #r r ON r.id_lote = l.id_lote;
        INSERT dbo.MovimientoInventario(id_lote,tipo,cantidad,motivo,tipo_origen,id_origen,id_usuario)
        SELECT id_lote, N'Entrada', buenas, N'Recepción de compra', N'Recepcion', @id_recepcion, @id_usuario FROM #r;
        UPDATE p SET precio_costo = r.costo FROM dbo.Producto p JOIN #r r ON r.id_producto = p.id_producto;
        UPDATE dbo.Recepcion SET estado = N'Confirmada' WHERE id_recepcion = @id_recepcion;
        -- estado de la compra: completa si todas las líneas de mercadería ya se recibieron
        UPDATE dbo.Compra SET estado = CASE WHEN NOT EXISTS (
              SELECT 1 FROM dbo.DetalleCompra d WHERE d.id_compra = @id_compra AND d.destino = N'Mercaderia'
                AND d.cantidad > COALESCE((SELECT SUM(dr.cant_recibida) FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion rc ON rc.id_recepcion = dr.id_recepcion
                                           WHERE dr.id_detalle_compra = d.id_detalle AND rc.estado = N'Confirmada'),0))
            THEN N'Recibida' ELSE N'Recibida parcial' END
        WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Recepción confirmada', @id_recepcion;
    COMMIT;
    -- la compra se contabiliza al quedar completamente recibida, porque desde ese momento ya no se puede reclasificar el destino de sus líneas
    IF (SELECT estado FROM dbo.Compra WHERE id_compra = @id_compra) = N'Recibida'
        EXEC dbo.usp_Asiento_ContabilizarAuto N'Compra', @id_compra, @id_usuario;
    -- aviso: productos cuyo precio de venta ya no cubre el nuevo costo (con el margen mínimo configurado)
    DECLARE @margen INT = dbo.fn_ParametroInt(N'MARGEN_MINIMO_PORC',10);
    SELECT p.id_producto, p.nombre, p.precio_costo AS nuevo_costo, p.precio_venta,
           CAST(ROUND(p.precio_costo * (1 + @margen / 100.0), 2) AS DECIMAL(12,2)) AS precio_sugerido
    FROM #r r JOIN dbo.Producto p ON p.id_producto = r.id_producto
    WHERE p.precio_venta < p.precio_costo * (1 + @margen / 100.0);
END;
GO

-- usp_DevolucionVenta_Registrar
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionVenta_Registrar
    @id_venta INT, @motivo NVARCHAR(200), @tipo_efecto NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT, @id_sesion INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_DEVOLVER') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Venta WHERE id_venta = @id_venta AND estado = N'Confirmada') THROW 50001, N'Solo se pueden devolver productos de ventas confirmadas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @tipo_efecto NOT IN (N'Reembolso',N'Cambio',N'NotaCredito') THROW 50001, N'Efecto de devolución inválido.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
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
        -- si la venta tiene deuda, primero se descuenta de la deuda; lo demás se reembolsa en efectivo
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
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Devolución de venta registrada', @id;
    COMMIT;
    SELECT @id AS id_devolucion, @valor AS valor_devuelto;
END;
GO

-- usp_ModeloContable_Configurar
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Configurar @tipo_operacion NVARCHAR(20), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo_operacion NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación inválido.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT NULL, lado CHAR(1) COLLATE DATABASE_DEFAULT, base NVARCHAR(12) COLLATE DATABASE_DEFAULT);
    INSERT #l SELECT id_cuenta, lado, base FROM OPENJSON(@lineas) WITH (id_cuenta INT '$.id_cuenta', lado CHAR(1) '$.lado', base NVARCHAR(12) '$.base');
    IF NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'D') OR NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'H') THROW 50001, N'El modelo debe tener al menos una línea al debe y una al haber.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE lado NOT IN ('D','H') OR base IS NULL) THROW 50001, N'Hay líneas con lado o base inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE NOT (
          (@tipo_operacion = N'Venta' AND base IN (N'COBRADO',N'CREDITO',N'TOTAL',N'COSTO'))
       OR (@tipo_operacion = N'Compra' AND base IN (N'MERCADERIA',N'DURABLE',N'OTROS',N'TOTAL'))
       OR (@tipo_operacion = N'PagoProveedor' AND base = N'MONTO') OR (@tipo_operacion = N'CobroCredito' AND base = N'MONTO')
       OR (@tipo_operacion = N'Gasto' AND base = N'IMPORTE') OR (@tipo_operacion = N'Depreciacion' AND base = N'DEPRECIACION')
       OR (@tipo_operacion IN (N'CostoTercero',N'CostoPropio') AND base = N'IMPORTE')))
        THROW 50001, N'Hay bases que no corresponden a este tipo de operación.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE id_cuenta IS NULL AND base NOT IN (N'COBRADO',N'MONTO',N'IMPORTE')) THROW 50001, N'Solo COBRADO, MONTO e IMPORTE pueden usar la cuenta del medio de pago.', 1;
    IF EXISTS (SELECT 1 FROM #l l LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta AND c.estado = N'Activa' WHERE l.id_cuenta IS NOT NULL AND c.id_cuenta IS NULL)
        THROW 50001, N'Hay cuentas inexistentes o bloqueadas en el modelo.', 1;
    DECLARE @v INT = COALESCE((SELECT MAX(version) FROM dbo.ModeloContable WHERE tipo_operacion = @tipo_operacion),0) + 1, @id INT;
    BEGIN TRAN;
        INSERT dbo.ModeloContable(tipo_operacion,version,estado) VALUES (@tipo_operacion,@v,N'Inactivo');
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base) SELECT @id,id_cuenta,lado,base FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable configurado', @id;
    COMMIT;
    SELECT @id AS id_modelo, @v AS version;
END;
GO

-- usp_Asiento_GenerarInterno
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarInterno @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @tipo_origen NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación no contabilizable con este procedimiento.', 1;
    CREATE TABLE #base(base NVARCHAR(12) COLLATE DATABASE_DEFAULT, id_cuenta INT NULL, valor DECIMAL(14,2));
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
        -- la mercadería entra al inventario por su factura más lo que cobra el mismo proveedor (flete incluido en su factura); los costos de terceros y propios tienen su propio asiento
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

-- usp_Asiento_GenerarPendientes
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarPendientes @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    CREATE TABLE #pend(n INT IDENTITY(1,1), tipo_origen NVARCHAR(20) COLLATE DATABASE_DEFAULT, id_origen INT);
    CREATE TABLE #err(tipo_origen NVARCHAR(20) COLLATE DATABASE_DEFAULT, id_origen INT, mensaje NVARCHAR(400) COLLATE DATABASE_DEFAULT);
    INSERT #pend(tipo_origen,id_origen) SELECT tipo_origen, id_origen FROM dbo.vw_OperacionesSinAsiento ORDER BY fecha, tipo_origen, id_origen;
    DECLARE @i INT = 1, @max INT = (SELECT COALESCE(MAX(n),0) FROM #pend), @t NVARCHAR(20), @id INT, @ok INT = 0;
    WHILE @i <= @max
    BEGIN
        SELECT @t = tipo_origen, @id = id_origen FROM #pend WHERE n = @i;
        BEGIN TRY
            EXEC dbo.usp_Asiento_GenerarInterno @t, @id, @id_usuario, 0;
            SET @ok += 1;
        END TRY
        BEGIN CATCH
            IF XACT_STATE() <> 0 ROLLBACK TRAN;
            INSERT #err VALUES (@t, @id, LEFT(ERROR_MESSAGE(),400));
        END CATCH
        SET @i += 1;
    END
    SELECT @ok AS asientos_generados, (SELECT COUNT(*) FROM #err) AS con_error;
    SELECT tipo_origen, id_origen, mensaje FROM #err;
END;
GO

-- usp_ActivoFijo_CalcularDepreciacion
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_CalcularDepreciacion @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF @mes NOT BETWEEN 1 AND 12 THROW 50001, N'Mes inválido.', 1;
    DECLARE @origen INT = @anio * 100 + @mes, @fin DATE = EOMONTH(DATEFROMPARTS(@anio,@mes,1));
    IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Depreciacion' AND id_origen = @origen) THROW 50001, N'La depreciación de ese mes ya fue calculada.', 1;
    CREATE TABLE #base(base NVARCHAR(12) COLLATE DATABASE_DEFAULT, id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @total DECIMAL(14,2), @cant INT;
    BEGIN TRAN;
        SELECT id_activo, CASE WHEN ROUND(costo / vida_util, 2) > costo - depreciacion_acumulada THEN costo - depreciacion_acumulada ELSE ROUND(costo / vida_util, 2) END AS cuota
        INTO #cuotas FROM dbo.ActivoFijo WHERE estado = N'EnUso' AND fecha_adquisicion <= @fin AND depreciacion_acumulada < costo;
        SELECT @total = COALESCE(SUM(cuota),0), @cant = COUNT(*) FROM #cuotas;
        IF @total <= 0 THROW 50001, N'No hay activos con depreciación pendiente en ese mes.', 1;
        UPDATE a SET depreciacion_acumulada = a.depreciacion_acumulada + c.cuota FROM dbo.ActivoFijo a JOIN #cuotas c ON c.id_activo = a.id_activo;
        INSERT #base VALUES (N'DEPRECIACION', NULL, @total);
        EXEC dbo.usp_Asiento_Construir N'Depreciacion', @origen, @fin, N'Depreciación de activos fijos', @id_usuario;
    COMMIT;
END;
GO
