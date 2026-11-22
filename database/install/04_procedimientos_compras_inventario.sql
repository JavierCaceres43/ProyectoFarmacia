/* =====================================================================
   FARMACIA MAMAN - Script 04: Compras y gastos (CU-14..22) e Inventario (CU-23..27)
   Los detalles se reciben como JSON (OPENJSON). Ejemplo para una compra:
   N'[{"id_producto":1,"cantidad":10,"costo_unitario":5.50,"destino":"Mercaderia"}]'
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Auxiliar interno: aplica un movimiento sobre un lote (debe llamarse dentro de una transacción) ----------
   Reglas por estado del lote:
   - Disponible: admite todas las operaciones autorizadas.
   - Agotado:    no admite salidas; una entrada válida lo vuelve a dejar Disponible.
   - Bloqueado:  no se vende (salida con origen Venta). Sí admite salidas de retiro (devolución a proveedor, merma aprobada)
                 y solo recibe entradas que reviertan una venta (anulación o devolución de cliente); sigue Bloqueado.
   - Vencido:    no se vende y NUNCA vuelve a Disponible por una entrada. Admite salidas de retiro y solo recibe
                 reversiones de ventas o ajustes aprobados, y sigue Vencido. Para recuperarlo hay que corregir
                 su fecha con usp_Lote_CorregirVencimiento (acción autorizada).
   Un lote cuya fecha ya pasó se trata como Vencido aunque el proceso programado todavía no lo haya marcado.
   Reservas: las unidades reservadas por ventas pendientes (cantidad_reservada) no se pueden sacar por otra vía
   (devolución a proveedor, ajuste, otra venta). La confirmación de la propia venta las consume con @desde_reserva = 1.
   Errores: 50002 cuando el estado del lote o las reservas no permiten la operación. */
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoInventario_Registrar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200),
    @tipo_origen NVARCHAR(20) = NULL, @id_origen INT = NULL, @aprobado_por INT = NULL, @id_usuario INT, @desde_reserva BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @actual INT, @reservada INT, @estado NVARCHAR(12), @vence DATE, @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT @actual = cantidad, @reservada = cantidad_reservada, @estado = estado, @vence = fecha_vencimiento
    FROM dbo.Lote WITH (UPDLOCK, HOLDLOCK) WHERE id_lote = @id_lote;
    IF @actual IS NULL THROW 50001, N'El lote no existe.', 1;
    IF @tipo NOT IN (N'Entrada',N'Salida',N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'Tipo de movimiento inválido.', 1;
    IF @cantidad IS NULL OR @cantidad <= 0 THROW 50001, N'La cantidad debe ser mayor que cero.', 1;
    IF @tipo IN (N'AjusteEntrada',N'AjusteSalida') AND @aprobado_por IS NULL THROW 50003, N'Todo ajuste de inventario requiere aprobación.', 1;
    IF @desde_reserva = 1 AND (@tipo <> N'Salida' OR @tipo_origen IS NULL OR @tipo_origen <> N'Venta')
        THROW 50001, N'Solo la salida de una venta puede consumir una reserva.', 1;

    -- un lote con la fecha vencida es Vencido, lo haya marcado ya el proceso programado o no
    IF @vence IS NOT NULL AND @vence < @hoy AND @estado <> N'Vencido'
    BEGIN
        UPDATE dbo.Lote SET estado = N'Vencido' WHERE id_lote = @id_lote;
        SET @estado = N'Vencido';
    END
    -- entradas que solo deshacen una venta: anulación de venta o devolución de un cliente
    DECLARE @es_reversion BIT = CASE WHEN @tipo_origen IN (N'Venta',N'DevVenta') THEN 1 ELSE 0 END;

    IF @tipo IN (N'Salida',N'AjusteSalida')
    BEGIN
        IF @estado = N'Agotado' THROW 50002, N'El lote está agotado: no tiene unidades para esta salida.', 1;
        IF @tipo = N'Salida' AND @tipo_origen = N'Venta'
        BEGIN
            IF @estado = N'Bloqueado' THROW 50002, N'El lote está bloqueado y no se puede vender.', 1;
            IF @estado = N'Vencido' THROW 50002, N'El lote está vencido y no se puede vender.', 1;
        END
        IF @desde_reserva = 1
        BEGIN
            IF @cantidad > @reservada THROW 50002, N'La venta no tiene reservadas tantas unidades en este lote.', 1;
        END
        ELSE
        BEGIN
            IF @cantidad > @actual THROW 50002, N'Stock insuficiente en el lote.', 1;
            IF @cantidad > @actual - @reservada THROW 50002, N'Stock insuficiente: parte del lote está reservada por ventas pendientes.', 1;
        END
        UPDATE dbo.Lote SET cantidad = cantidad - @cantidad,
               cantidad_reservada = cantidad_reservada - CASE WHEN @desde_reserva = 1 THEN @cantidad ELSE 0 END,
               estado = CASE WHEN cantidad - @cantidad = 0 AND estado = N'Disponible' THEN N'Agotado' ELSE estado END
        WHERE id_lote = @id_lote;
    END
    ELSE
    BEGIN
        IF @tipo = N'Entrada' AND @estado = N'Bloqueado' AND @es_reversion = 0
            THROW 50002, N'El lote está bloqueado: solo admite la reversión de una venta o una devolución de cliente. Use otro número de lote o desbloquéelo.', 1;
        IF @tipo = N'Entrada' AND @estado = N'Vencido' AND @es_reversion = 0
            THROW 50002, N'El lote está vencido: una entrada ordinaria no lo puede volver a dejar disponible. Corrija su fecha con una acción autorizada o use otro lote.', 1;
        UPDATE dbo.Lote SET cantidad = cantidad + @cantidad,
               estado = CASE WHEN estado = N'Agotado' THEN N'Disponible' ELSE estado END   -- Bloqueado y Vencido conservan su estado
        WHERE id_lote = @id_lote;
    END
    INSERT dbo.MovimientoInventario(id_lote,tipo,cantidad,motivo,tipo_origen,id_origen,aprobado_por,id_usuario)
    VALUES (@id_lote,@tipo,@cantidad,@motivo,@tipo_origen,@id_origen,@aprobado_por,@id_usuario);
END;
GO

/* ================= COMPRAS ================= */
-- CU-14 (y pago inmediato si es contado y se indica el medio de pago)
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
    CREATE TABLE #det(id_producto INT, cantidad INT, costo_unitario DECIMAL(12,4), destino NVARCHAR(12));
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
-- CU-15
CREATE OR ALTER PROCEDURE dbo.usp_DetalleCompra_ClasificarDestino @id_detalle INT, @destino NVARCHAR(12), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @destino NOT IN (N'Mercaderia',N'Suministro',N'Gasto',N'BienDurable') THROW 50001, N'Destino inválido.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion r ON r.id_recepcion = dr.id_recepcion
               WHERE dr.id_detalle_compra = @id_detalle AND r.estado = N'Confirmada')
        THROW 50001, N'La línea ya fue recibida; no se puede cambiar su destino.', 1;
    UPDATE dbo.DetalleCompra SET destino = @destino WHERE id_detalle = @id_detalle;
    IF @@ROWCOUNT = 0 THROW 50001, N'La línea de compra no existe.', 1;
END;
GO
-- CU-16: costo extra de la compra (flete, encomienda, viaje, aduana). Todo lo que cuesta traer la mercadería se suma al costo del producto.
-- @cobrado_por: Proveedor (lo cobra el mismo proveedor: se suma a lo que se le debe),
--               Tercero   (lo cobra otra empresa, por ejemplo un transportista: queda como deuda con ella; @id_proveedor),
--               Propio    (lo paga la propia farmacia, por ejemplo un viaje con su movilidad: se paga ahora; @id_medio y @id_sesion si es efectivo).
-- Debe registrarse antes de recibir la mercadería y repartirse con usp_DistribucionCosto_Calcular.
CREATE OR ALTER PROCEDURE dbo.usp_CostoAdicional_Registrar
    @id_compra INT, @tipo NVARCHAR(50), @importe DECIMAL(14,2), @fecha DATE, @id_usuario INT,
    @cobrado_por NVARCHAR(10) = N'Proveedor', @id_proveedor INT = NULL, @id_medio INT = NULL, @id_sesion INT = NULL, @respaldo NVARCHAR(100) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Recepcion WHERE id_compra = @id_compra AND estado = N'Confirmada')
        THROW 50001, N'La compra ya tiene recepciones confirmadas: los costos adicionales se registran antes de recibir la mercadería.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.DetalleCompra WHERE id_compra = @id_compra AND destino = N'Mercaderia')
        THROW 50001, N'La compra no tiene líneas de mercadería a las que sumar el costo.', 1;
    IF NULLIF(LTRIM(RTRIM(@tipo)),N'') IS NULL THROW 50001, N'El tipo de costo es obligatorio.', 1;
    IF @importe IS NULL OR @importe <= 0 THROW 50001, N'El importe debe ser mayor que cero.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional WHERE id_compra = @id_compra AND tipo = @tipo AND importe = @importe AND fecha = @fecha)
        THROW 50001, N'Ese costo ya fue registrado para la compra.', 1;
    IF @cobrado_por NOT IN (N'Proveedor',N'Tercero',N'Propio') THROW 50001, N'Indique quién cobra el costo: Proveedor, Tercero o Propio.', 1;
    IF @cobrado_por = N'Proveedor' AND (@id_proveedor IS NOT NULL OR @id_medio IS NOT NULL)
        THROW 50001, N'Si lo cobra el mismo proveedor no se indican empresa ni medio de pago.', 1;
    IF @cobrado_por = N'Tercero'
    BEGIN
        IF @id_proveedor IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor AND estado = N'Habilitado')
            THROW 50001, N'Indique la empresa que cobra el costo (un proveedor existente y habilitado).', 1;
        IF @id_medio IS NOT NULL THROW 50001, N'Si lo cobra un tercero queda como deuda y se paga después con usp_PagoCostoAdicional_Registrar: no indique medio de pago.', 1;
    END
    DECLARE @tipo_medio NVARCHAR(12), @exige BIT;
    IF @cobrado_por = N'Propio'
    BEGIN
        IF @id_proveedor IS NOT NULL THROW 50001, N'Si lo paga la propia farmacia no se indica una empresa.', 1;
        IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'COMPRAS_PAGAR', N'GASTOS_REGISTRAR') = 0 THROW 50003, N'Registrar un costo pagado por la farmacia requiere permiso para pagar.', 1;
        SELECT @tipo_medio = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
        IF @tipo_medio IS NULL THROW 50001, N'Indique el medio con el que se pagó (existente y habilitado).', 1;
        IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@respaldo)),N'') IS NULL THROW 50001, N'Este medio de pago exige un comprobante o referencia en el respaldo.', 1;
        IF @tipo_medio = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta')
            THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
    END
    DECLARE @id INT, @mov INT = NULL;
    BEGIN TRAN;
        IF @cobrado_por = N'Propio' AND @tipo_medio = N'Efectivo'
        BEGIN
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@importe,LEFT(N'Costo de compra ' + CAST(@id_compra AS NVARCHAR(10)) + N': ' + @tipo,200));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.CostoAdicional(id_compra,tipo,importe,fecha,cobrado_por,id_proveedor,saldo_por_pagar,id_medio,id_movimiento_caja,respaldo)
        VALUES (@id_compra,@tipo,@importe,@fecha,@cobrado_por,@id_proveedor,CASE WHEN @cobrado_por = N'Tercero' THEN @importe ELSE 0 END,@id_medio,@mov,@respaldo);
        SET @id = SCOPE_IDENTITY();
        -- lo que cobra el mismo proveedor forma parte de la factura: sube el total y la deuda con él
        IF @cobrado_por = N'Proveedor'
            UPDATE dbo.Compra SET total = total + @importe, saldo_por_pagar = saldo_por_pagar + @importe WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Costo adicional registrado', @id;
    COMMIT;
    IF @cobrado_por = N'Tercero' EXEC dbo.usp_Asiento_ContabilizarAuto N'CostoTercero', @id, @id_usuario;
    IF @cobrado_por = N'Propio'  EXEC dbo.usp_Asiento_ContabilizarAuto N'CostoPropio', @id, @id_usuario;
    SELECT @id AS id_costo;
END;
GO
-- Paga lo que se le debe a la empresa que cobró un costo adicional (por ejemplo, el transportista)
CREATE OR ALTER PROCEDURE dbo.usp_PagoCostoAdicional_Registrar
    @id_costo INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'No tiene permiso para registrar pagos a proveedores.', 1;
    DECLARE @saldo DECIMAL(14,2) = (SELECT saldo_por_pagar FROM dbo.CostoAdicional WITH (UPDLOCK) WHERE id_costo = @id_costo AND cobrado_por = N'Tercero');
    IF @saldo IS NULL THROW 50001, N'El costo no existe o no lo cobra una empresa externa.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El pago supera el saldo pendiente del costo.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    DECLARE @mov INT = NULL, @id INT;
    BEGIN TRAN;
        IF @tipo = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@monto,N'Pago de costo adicional ' + CAST(@id_costo AS NVARCHAR(10)));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.PagoProveedor(id_costo,monto,fecha,referencia,id_medio,id_movimiento_caja) VALUES (@id_costo,@monto,@fecha,@referencia,@id_medio,@mov);
        SET @id = SCOPE_IDENTITY();
        UPDATE dbo.CostoAdicional SET saldo_por_pagar = saldo_por_pagar - @monto WHERE id_costo = @id_costo;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Pago de costo adicional registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @id, @id_usuario;
    SELECT @id AS id_pago, @saldo - @monto AS saldo_restante;
END;
GO
-- CU-17: reparte el costo entre las líneas de mercadería; recalcula costo_ajustado de toda la compra
CREATE OR ALTER PROCEDURE dbo.usp_DistribucionCosto_Calcular @id_costo INT, @criterio NVARCHAR(10), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @criterio NOT IN (N'Valor',N'Cantidad') THROW 50001, N'El criterio debe ser Valor o Cantidad.', 1;
    DECLARE @id_compra INT, @importe DECIMAL(14,2);
    SELECT @id_compra = id_compra, @importe = importe FROM dbo.CostoAdicional WHERE id_costo = @id_costo;
    IF @id_compra IS NULL THROW 50001, N'El costo adicional no existe.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Recepcion WHERE id_compra = @id_compra AND estado = N'Confirmada')
        THROW 50001, N'La compra ya fue recibida; el costo no se puede redistribuir.', 1;
    CREATE TABLE #base(id_detalle INT PRIMARY KEY, peso DECIMAL(18,4));
    INSERT #base SELECT id_detalle, CASE WHEN @criterio = N'Valor' THEN cantidad * costo_unitario ELSE cantidad END
                 FROM dbo.DetalleCompra WHERE id_compra = @id_compra AND destino = N'Mercaderia';
    DECLARE @suma DECIMAL(18,4) = (SELECT SUM(peso) FROM #base);
    IF COALESCE(@suma,0) <= 0 THROW 50001, N'La compra no tiene líneas de mercadería sobre las cuales distribuir.', 1;
    BEGIN TRAN;
        DELETE dbo.DistribucionCosto WHERE id_costo = @id_costo;
        INSERT dbo.DistribucionCosto(id_costo,id_detalle_compra,criterio,monto_asignado)
        SELECT @id_costo, id_detalle, @criterio, ROUND(@importe * peso / @suma, 4) FROM #base;
        DECLARE @dif DECIMAL(14,4) = @importe - (SELECT SUM(monto_asignado) FROM dbo.DistribucionCosto WHERE id_costo = @id_costo);
        IF @dif <> 0
            UPDATE dbo.DistribucionCosto SET monto_asignado = monto_asignado + @dif
            WHERE id_distribucion = (SELECT TOP 1 id_distribucion FROM dbo.DistribucionCosto WHERE id_costo = @id_costo ORDER BY monto_asignado DESC, id_distribucion);
        UPDATE d SET costo_ajustado = d.costo_unitario + COALESCE(x.total,0) / d.cantidad
        FROM dbo.DetalleCompra d
        LEFT JOIN (SELECT id_detalle_compra, SUM(monto_asignado) AS total FROM dbo.DistribucionCosto GROUP BY id_detalle_compra) x ON x.id_detalle_compra = d.id_detalle
        WHERE d.id_compra = @id_compra;
    COMMIT;
    SELECT d.id_detalle_compra, d.monto_asignado, dc.costo_unitario, dc.costo_ajustado
    FROM dbo.DistribucionCosto d JOIN dbo.DetalleCompra dc ON dc.id_detalle = d.id_detalle_compra WHERE d.id_costo = @id_costo;
END;
GO
-- CU-18 (paso 1): registra la recepción en estado Pendiente
CREATE OR ALTER PROCEDURE dbo.usp_Recepcion_Registrar @id_compra INT, @fecha DATE, @detalle NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RECEPCION_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar recepciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional c WHERE c.id_compra = @id_compra AND NOT EXISTS (SELECT 1 FROM dbo.DistribucionCosto d WHERE d.id_costo = c.id_costo))
        THROW 50001, N'Hay costos adicionales sin repartir: calcule su distribución (usp_DistribucionCosto_Calcular) antes de recibir la mercadería.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #rec(id_detalle_compra INT, cant_recibida INT, cant_danada INT, numero_lote NVARCHAR(50), fecha_vencimiento DATE);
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
-- CU-18 (paso 2): confirma, crea lotes, suma stock y actualiza el costo del producto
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
    CREATE TABLE #r(id_detalle INT, id_producto INT, buenas INT, numero_lote NVARCHAR(50), fecha_vencimiento DATE, costo DECIMAL(12,4), id_lote INT NULL);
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
-- CU-19
CREATE OR ALTER PROCEDURE dbo.usp_PagoProveedor_Registrar
    @id_compra INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'No tiene permiso para registrar pagos a proveedores.', 1;
    DECLARE @saldo DECIMAL(14,2) = (SELECT saldo_por_pagar FROM dbo.Compra WITH (UPDLOCK) WHERE id_compra = @id_compra AND estado <> N'Anulada');
    IF @saldo IS NULL THROW 50001, N'La compra no existe o está anulada.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El pago supera el saldo pendiente de la compra.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    DECLARE @mov INT = NULL;
    BEGIN TRAN;
        IF @tipo = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@monto,N'Pago a proveedor - compra ' + CAST(@id_compra AS NVARCHAR(10)));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.PagoProveedor(id_compra,monto,fecha,referencia,id_medio,id_movimiento_caja) VALUES (@id_compra,@monto,@fecha,@referencia,@id_medio,@mov);
        DECLARE @id INT = SCOPE_IDENTITY();
        UPDATE dbo.Compra SET saldo_por_pagar = saldo_por_pagar - @monto WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Pago a proveedor registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @id, @id_usuario;
    SELECT @id AS id_pago;
END;
GO
-- CU-20: descuenta stock de los lotes; con NotaCredito reduce el saldo por pagar
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionProveedor_Registrar
    @id_compra INT, @fecha DATE, @motivo NVARCHAR(200), @compensacion NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @compensacion NOT IN (N'Reembolso',N'NotaCredito',N'Reposicion') THROW 50001, N'Compensación inválida.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #dev(n INT IDENTITY(1,1), id_lote INT, cantidad INT, costo DECIMAL(12,4));
    INSERT #dev(id_lote,cantidad,costo)
    SELECT j.id_lote, j.cantidad, COALESCE(dc.costo_ajustado, dc.costo_unitario)
    FROM OPENJSON(@detalle) WITH (id_lote INT '$.id_lote', cantidad INT '$.cantidad') j
    LEFT JOIN dbo.Lote l ON l.id_lote = j.id_lote
    LEFT JOIN dbo.DetalleCompra dc ON dc.id_compra = @id_compra AND dc.id_producto = l.id_producto;
    IF NOT EXISTS (SELECT 1 FROM #dev) THROW 50001, N'La devolución debe tener al menos un lote.', 1;
    IF EXISTS (SELECT 1 FROM #dev WHERE id_lote IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo IS NULL)
        THROW 50001, N'Hay líneas inválidas o lotes que no corresponden a productos de esta compra.', 1;
    BEGIN TRAN;
        INSERT dbo.DevolucionProveedor(id_compra,fecha,motivo,compensacion) VALUES (@id_compra,@fecha,@motivo,@compensacion);
        DECLARE @id INT = SCOPE_IDENTITY(), @i INT = 1, @max INT = (SELECT MAX(n) FROM #dev), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #dev WHERE n = @i;
            INSERT dbo.DetalleDevProveedor(id_devolucion,id_lote,cantidad) VALUES (@id,@lote,@cant);
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Salida', @cant, N'Devolución a proveedor', N'DevProveedor', @id, NULL, @id_usuario;
            SET @i += 1;
        END
        IF @compensacion = N'NotaCredito'
        BEGIN
            DECLARE @valor DECIMAL(14,2) = (SELECT SUM(cantidad * costo) FROM #dev);
            UPDATE dbo.Compra SET saldo_por_pagar = CASE WHEN saldo_por_pagar > @valor THEN saldo_por_pagar - @valor ELSE 0 END WHERE id_compra = @id_compra;
        END
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Devolución a proveedor registrada', @id;
    COMMIT;
    SELECT @id AS id_devolucion;
END;
GO
-- CU-21
CREATE OR ALTER PROCEDURE dbo.usp_Compra_Consultar @id_proveedor INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @estado NVARCHAR(20) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar compras.', 1;
    SELECT c.id_compra, c.fecha, p.nombre AS proveedor, c.documento_ref, c.condicion_pago, c.total, c.saldo_por_pagar, c.estado
    FROM dbo.Compra c JOIN dbo.Proveedor p ON p.id_proveedor = c.id_proveedor
    WHERE (@id_proveedor IS NULL OR c.id_proveedor = @id_proveedor) AND (@desde IS NULL OR c.fecha >= @desde)
      AND (@hasta IS NULL OR c.fecha <= @hasta) AND (@estado IS NULL OR c.estado = @estado)
    ORDER BY c.fecha DESC, c.id_compra DESC;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Compra_ObtenerDetalle @id_compra INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar compras.', 1;
    SELECT c.*, p.nombre AS proveedor FROM dbo.Compra c JOIN dbo.Proveedor p ON p.id_proveedor = c.id_proveedor WHERE c.id_compra = @id_compra;
    SELECT d.id_detalle, pr.nombre AS producto, d.cantidad, d.costo_unitario, d.costo_ajustado, d.destino FROM dbo.DetalleCompra d JOIN dbo.Producto pr ON pr.id_producto = d.id_producto WHERE d.id_compra = @id_compra;
    SELECT c.id_costo, c.tipo, c.importe, c.fecha, c.cobrado_por, pv.nombre AS empresa, c.saldo_por_pagar
    FROM dbo.CostoAdicional c LEFT JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor WHERE c.id_compra = @id_compra;
    SELECT pg.id_pago, pg.fecha, pg.monto, m.nombre AS medio, pg.referencia FROM dbo.PagoProveedor pg JOIN dbo.MedioPago m ON m.id_medio = pg.id_medio WHERE pg.id_compra = @id_compra;
END;
GO
-- CU-22
CREATE OR ALTER PROCEDURE dbo.usp_Gasto_Registrar
    @tipo NVARCHAR(15), @clasificacion NVARCHAR(80), @importe DECIMAL(14,2), @fecha DATE, @respaldo NVARCHAR(100),
    @id_proveedor INT = NULL, @id_medio INT, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'GASTOS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar gastos.', 1;
    IF @tipo NOT IN (N'Operativo',N'CompraInterna') THROW 50001, N'Tipo de gasto inválido.', 1;
    IF @importe IS NULL OR @importe <= 0 THROW 50001, N'El importe debe ser mayor que cero.', 1;
    IF NULLIF(LTRIM(RTRIM(@respaldo)),N'') IS NULL THROW 50001, N'Todo gasto debe tener respaldo.', 1;
    IF @id_proveedor IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor) THROW 50001, N'El proveedor no existe.', 1;
    DECLARE @tipo_medio NVARCHAR(12) = (SELECT tipo FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado');
    IF @tipo_medio IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    DECLARE @mov INT = NULL;
    BEGIN TRAN;
        IF @tipo_medio = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El gasto en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@importe,LEFT(N'Gasto: ' + @clasificacion,200));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_proveedor,id_medio,id_usuario,id_movimiento_caja)
        VALUES (@tipo,@clasificacion,@importe,@fecha,@respaldo,@id_proveedor,@id_medio,@id_usuario,@mov);
        DECLARE @id INT = SCOPE_IDENTITY();
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Gasto registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'Gasto', @id, @id_usuario;
    SELECT @id AS id_gasto;
END;
GO

/* ================= INVENTARIO ================= */
-- CU-23
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_ConsultarExistencias @id_producto INT = NULL, @id_categoria INT = NULL, @solo_bajo_stock BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT * FROM (
        SELECT p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre AS categoria, p.stock_minimo,
               COALESCE(SUM(CASE WHEN l.estado = N'Disponible' AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) THEN l.cantidad - l.cantidad_reservada END),0) AS stock_disponible,
               COALESCE(SUM(l.cantidad_reservada),0) AS stock_reservado,
               COALESCE(SUM(CASE WHEN l.estado IN (N'Bloqueado',N'Vencido') OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE) THEN l.cantidad END),0) AS stock_no_vendible
        FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria LEFT JOIN dbo.Lote l ON l.id_producto = p.id_producto
        WHERE p.estado = N'Habilitado' AND (@id_producto IS NULL OR p.id_producto = @id_producto) AND (@id_categoria IS NULL OR p.id_categoria = @id_categoria)
        GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre, p.stock_minimo) t
    WHERE @solo_bajo_stock = 0 OR t.stock_disponible <= t.stock_minimo ORDER BY t.nombre;
END;
GO
-- CU-24
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Listar @id_producto INT, @incluir_agotados BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT id_lote, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada, cantidad - cantidad_reservada AS disponible, estado,
           CASE WHEN fecha_vencimiento IS NULL THEN NULL ELSE DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), fecha_vencimiento) END AS dias_para_vencer
    FROM dbo.Lote WHERE id_producto = @id_producto AND (@incluir_agotados = 1 OR cantidad > 0) ORDER BY fecha_vencimiento, id_lote;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Bloquear @id_lote INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTAR') = 0 THROW 50003, N'No tiene permiso para modificar el inventario.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.Lote SET estado = N'Bloqueado' WHERE id_lote = @id_lote;
    IF @@ROWCOUNT = 0 THROW 50001, N'El lote no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Lote bloqueado', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Desbloquear @id_lote INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'Solo quien aprueba ajustes puede desbloquear lotes.', 1;
    UPDATE dbo.Lote SET estado = CASE WHEN cantidad = 0 THEN N'Agotado' ELSE N'Disponible' END
    WHERE id_lote = @id_lote AND estado = N'Bloqueado' AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE));
    IF @@ROWCOUNT = 0 THROW 50001, N'El lote no está bloqueado o ya venció (si la fecha estaba mal digitada, corríjala con usp_Lote_CorregirVencimiento).', 1;
END;
GO
-- Corrige la fecha de vencimiento de un lote (por ejemplo, un error de digitación). Es la única vía para que un lote Vencido vuelva a estar disponible.
CREATE OR ALTER PROCEDURE dbo.usp_Lote_CorregirVencimiento @id_lote INT, @nueva_fecha DATE, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'Solo quien aprueba ajustes puede corregir un vencimiento.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @nueva_fecha IS NULL THROW 50001, N'Debe indicar la nueva fecha de vencimiento.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Lote WHERE id_lote = @id_lote) THROW 50001, N'El lote no existe.', 1;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE);
    BEGIN TRAN;
        UPDATE dbo.Lote SET fecha_vencimiento = @nueva_fecha,
               estado = CASE WHEN @nueva_fecha < @hoy THEN N'Vencido'
                             WHEN estado = N'Vencido' THEN CASE WHEN cantidad = 0 THEN N'Agotado' ELSE N'Disponible' END
                             ELSE estado END
        WHERE id_lote = @id_lote;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Vencimiento de lote corregido', @motivo;
    COMMIT;
    SELECT id_lote, fecha_vencimiento, estado, cantidad FROM dbo.Lote WHERE id_lote = @id_lote;
END;
GO
-- Proceso programado (por ejemplo, un trabajo diario del Agente SQL): marca lotes vencidos
CREATE OR ALTER PROCEDURE dbo.usp_Lote_MarcarVencidos
AS BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Lote SET estado = N'Vencido' WHERE fecha_vencimiento < CAST(SYSDATETIME() AS DATE) AND estado IN (N'Disponible',N'Bloqueado') AND cantidad > 0;
    SELECT @@ROWCOUNT AS lotes_marcados;
END;
GO
-- CU-25
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoInventario_Consultar @id_producto INT = NULL, @id_lote INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT m.id_movimiento, m.fecha, p.nombre AS producto, l.numero_lote, m.tipo, m.cantidad, m.motivo, m.tipo_origen, m.id_origen, u.usuario
    FROM dbo.MovimientoInventario m JOIN dbo.Lote l ON l.id_lote = m.id_lote JOIN dbo.Producto p ON p.id_producto = l.id_producto JOIN dbo.Usuario u ON u.id_usuario = m.id_usuario
    WHERE (@id_producto IS NULL OR p.id_producto = @id_producto) AND (@id_lote IS NULL OR m.id_lote = @id_lote)
      AND (@desde IS NULL OR m.fecha >= @desde) AND (@hasta IS NULL OR m.fecha < DATEADD(DAY,1,@hasta))
    ORDER BY m.fecha DESC, m.id_movimiento DESC;
END;
GO
-- CU-26: todo ajuste exige motivo y la aprobación de quien tenga INVENTARIO_AJUSTE_APROBAR
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_Ajustar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200), @id_usuario INT, @id_aprobador INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTAR') = 0 THROW 50003, N'No tiene permiso para ajustar el inventario.', 1;
    IF @tipo NOT IN (N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'El tipo debe ser AjusteEntrada o AjusteSalida.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Todo ajuste exige un motivo.', 1;
    IF @id_aprobador IS NULL OR dbo.fn_TienePermiso(@id_aprobador, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'El ajuste requiere la aprobación de la Administradora.', 1;
    BEGIN TRAN;
        EXEC dbo.usp_MovimientoInventario_Registrar @id_lote, @tipo, @cantidad, @motivo, N'Ajuste', NULL, @id_aprobador, @id_usuario;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Ajuste de inventario', @motivo;
    COMMIT;
END;
GO
-- CU-27
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_AlertasVencimiento @dias INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    DECLARE @d INT = COALESCE(@dias, dbo.fn_ParametroInt(N'DIAS_ALERTA_VENCIMIENTO',60)), @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT p.id_producto, p.nombre, p.presentacion, l.id_lote, l.numero_lote, l.fecha_vencimiento, l.cantidad,
           DATEDIFF(DAY,@hoy,l.fecha_vencimiento) AS dias_restantes,
           CASE WHEN l.fecha_vencimiento < @hoy THEN N'Vencido' ELSE N'Por vencer' END AS situacion
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto
    WHERE l.cantidad > 0 AND l.fecha_vencimiento IS NOT NULL AND l.fecha_vencimiento <= DATEADD(DAY,@d,@hoy)
    ORDER BY l.fecha_vencimiento, p.nombre;
END;
GO
