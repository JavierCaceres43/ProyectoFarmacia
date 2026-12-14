/* =====================================================================
   FARMACIA MAMAN - Datos adicionales para demostraciones
   Agrega 3 compras y 6 ventas utilizando los productos, proveedores,
   clientes y usuarios que ya existen en database/demo/datos_demo.sql.

   REQUISITOS:
   - Ejecutar después de install/01 a 06, todas las migraciones y
     database/demo/datos_demo.sql.
   - Requiere que exista una sesión ABIERTA del usuario demo.cajero.
   - No crea usuarios, proveedores, clientes ni productos nuevos.
   - Utiliza procedimientos almacenados del sistema para registrar
     compras, recepciones, pagos, ventas y cobros.
   - Es idempotente: si ya existe la primera compra adicional, no repite
     la carga. La transacción revierte todo si algún paso falla.

   EJECUCIÓN (Windows, desde la raíz del repositorio):
   sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i database\demo\datos_demo_compras_ventas.sql
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

DECLARE
    @hoy DATE = CAST(SYSDATETIME() AS DATE),
    @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo'),
    @cajero INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.cajero'),
    @sesion INT,
    @efectivo INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Efectivo'),
    @transferencia INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Transferencia bancaria'),
    @qr INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'QR'),
    @tarjeta INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Tarjeta'),
    @prov1 INT = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000011'),
    @prov2 INT = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000022'),
    @prov4 INT = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000044'),
    @cli1 INT = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9000001'),
    @cli2 INT = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9000002'),
    @cli3 INT = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'2099000201'),
    @cli5 INT = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'2000000027'),
    @pPara INT = (SELECT TOP (1) id_producto FROM dbo.Producto WHERE nombre = N'Paracetamol' AND estado = N'Habilitado' ORDER BY id_producto),
    @pIbu INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Ibuprofeno'),
    @pAmox INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Amoxicilina'),
    @pVitC INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Vitamina C efervescente'),
    @pOme INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Omeprazol'),
    @pGel INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Alcohol en gel'),
    @pGasa INT = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Gasa estéril'),
    @pJer INT = (SELECT TOP (1) id_producto FROM dbo.Producto WHERE nombre = N'Jeringa descartable' AND estado = N'Habilitado' ORDER BY id_producto),
    @j NVARCHAR(MAX), @fecha DATE, @idCompra INT,
    @idRecepcion INT, @idVenta INT, @idCuenta INT,
    @total DECIMAL(14,2), @saldo DECIMAL(14,2), @montoPago DECIMAL(14,2);

IF EXISTS (SELECT 1 FROM dbo.Compra WHERE documento_ref = N'DEMO-CV-C-001')
BEGIN
    PRINT N'Los datos adicionales de compras y ventas ya están cargados. No se hizo nada.';
END
ELSE
BEGIN
    IF @admin IS NULL OR @cajero IS NULL
        THROW 51001, N'No se encontraron los usuarios demo y demo.cajero. Ejecute primero datos_demo.sql.', 1;
    IF @prov1 IS NULL OR @prov2 IS NULL OR @prov4 IS NULL
       OR @cli1 IS NULL OR @cli2 IS NULL OR @cli3 IS NULL OR @cli5 IS NULL
       OR @pPara IS NULL OR @pIbu IS NULL OR @pAmox IS NULL OR @pVitC IS NULL
       OR @pOme IS NULL OR @pGel IS NULL OR @pGasa IS NULL OR @pJer IS NULL
        THROW 51002, N'Faltan proveedores, clientes o productos de demostración. Verifique datos_demo.sql.', 1;

    SET @sesion = (SELECT TOP (1) id_sesion FROM dbo.SesionCaja WHERE id_usuario = @cajero AND estado = N'Abierta' ORDER BY id_sesion DESC);
    IF @sesion IS NULL
        THROW 51003, N'No existe una sesión de caja abierta para demo.cajero. Abra su caja antes de ejecutar este archivo.', 1;

    BEGIN TRY
    BEGIN TRANSACTION;

    /* =============================================================
       1. COMPRAS Y RECEPCIONES
       ============================================================= */
    PRINT N'1/3 - Registrando compras adicionales';

    -- Compra adicional 1: crédito, Droguería Andina. Tres medicamentos.
    SET @fecha = DATEADD(DAY, -3, @hoy);
    SET @j = CONCAT(
        N'[{"id_producto":', @pPara, N',"cantidad":120,"costo_unitario":2.40,"destino":"Mercaderia"},',
        N'{"id_producto":', @pIbu, N',"cantidad":70,"costo_unitario":2.90,"destino":"Mercaderia"},',
        N'{"id_producto":', @pOme, N',"cantidad":40,"costo_unitario":6.80,"destino":"Mercaderia"}]');
    EXEC dbo.usp_Compra_Registrar @id_proveedor=@prov1, @fecha=@fecha,
        @documento_ref=N'DEMO-CV-C-001', @condicion_pago=N'Credito',
        @detalle=@j, @id_usuario=@admin;
    SET @idCompra = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-CV-C-001');
    SET @j = CONCAT(
        N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pPara),
        N',"cant_recibida":120,"numero_lote":"PAR-CV-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,600,@hoy),23),N'"},',
        N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pIbu),
        N',"cant_recibida":70,"numero_lote":"IBU-CV-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,500,@hoy),23),N'"},',
        N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pOme),
        N',"cant_recibida":40,"numero_lote":"OME-CV-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,450,@hoy),23),N'"}]');
    EXEC dbo.usp_Recepcion_Registrar @id_compra=@idCompra, @fecha=@fecha, @detalle=@j, @id_usuario=@admin;
    SET @idRecepcion = (SELECT TOP (1) id_recepcion FROM dbo.Recepcion WHERE id_compra=@idCompra ORDER BY id_recepcion DESC);
    EXEC dbo.usp_Recepcion_Confirmar @id_recepcion=@idRecepcion, @id_usuario=@admin;

    -- Compra adicional 2: contado por transferencia, FarmaSur.
    SET @fecha = DATEADD(DAY, -2, @hoy);
    SET @j = CONCAT(
        N'[{"id_producto":', @pVitC, N',"cantidad":40,"costo_unitario":9.50,"destino":"Mercaderia"},',
        N'{"id_producto":', @pAmox, N',"cantidad":30,"costo_unitario":13.50,"destino":"Mercaderia"}]');
    EXEC dbo.usp_Compra_Registrar @id_proveedor=@prov2, @fecha=@fecha,
        @documento_ref=N'DEMO-CV-C-002', @condicion_pago=N'Contado',
        @detalle=@j, @id_usuario=@admin, @id_medio_pago=@transferencia,
        @referencia_pago=N'TRF-CV-COMPRA-002';
    SET @idCompra = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-CV-C-002');
    SET @j = CONCAT(
        N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pVitC),
        N',"cant_recibida":40,"cant_danada":2,"numero_lote":"VTC-CV-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,420,@hoy),23),N'"},',
        N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pAmox),
        N',"cant_recibida":30,"numero_lote":"AMX-CV-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,540,@hoy),23),N'"}]');
    EXEC dbo.usp_Recepcion_Registrar @id_compra=@idCompra, @fecha=@fecha, @detalle=@j, @id_usuario=@admin;
    SET @idRecepcion = (SELECT TOP (1) id_recepcion FROM dbo.Recepcion WHERE id_compra=@idCompra ORDER BY id_recepcion DESC);
    EXEC dbo.usp_Recepcion_Confirmar @id_recepcion=@idRecepcion, @id_usuario=@admin;

    -- Compra adicional 3: crédito, Insumos Médicos Oriente. Insumos sin lote.
    SET @fecha = DATEADD(DAY, -1, @hoy);
    SET @j = CONCAT(
        N'[{"id_producto":', @pGel, N',"cantidad":60,"costo_unitario":7.50,"destino":"Mercaderia"},',
        N'{"id_producto":', @pGasa, N',"cantidad":80,"costo_unitario":3.20,"destino":"Mercaderia"},',
        N'{"id_producto":', @pJer, N',"cantidad":100,"costo_unitario":0.75,"destino":"Mercaderia"}]');
    EXEC dbo.usp_Compra_Registrar @id_proveedor=@prov4, @fecha=@fecha,
        @documento_ref=N'DEMO-CV-C-003', @condicion_pago=N'Credito',
        @detalle=@j, @id_usuario=@admin;
    SET @idCompra = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-CV-C-003');
    SET @j = CONCAT(
        N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pGel),N',"cant_recibida":60},',
        N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pGasa),N',"cant_recibida":80},',
        N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@idCompra AND id_producto=@pJer),N',"cant_recibida":100}]');
    EXEC dbo.usp_Recepcion_Registrar @id_compra=@idCompra, @fecha=@fecha, @detalle=@j, @id_usuario=@admin;
    SET @idRecepcion = (SELECT TOP (1) id_recepcion FROM dbo.Recepcion WHERE id_compra=@idCompra ORDER BY id_recepcion DESC);
    EXEC dbo.usp_Recepcion_Confirmar @id_recepcion=@idRecepcion, @id_usuario=@admin;

    -- Pagos parciales a las compras a crédito (sin exceder sus saldos).
    SET @idCompra = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-CV-C-001');
    SET @saldo = (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra=@idCompra);
    SET @montoPago = CASE WHEN @saldo > 100 THEN 100 ELSE @saldo / 2 END;
    EXEC dbo.usp_PagoProveedor_Registrar @id_compra=@idCompra,
        @monto=@montoPago, @fecha=@hoy, @id_medio=@transferencia,
        @referencia=N'TRF-CV-PROV-001', @id_usuario=@admin;

    SET @idCompra = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-CV-C-003');
    SET @saldo = (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra=@idCompra);
    SET @montoPago = CASE WHEN @saldo > 50 THEN 50 ELSE @saldo / 2 END;
    EXEC dbo.usp_PagoProveedor_Registrar @id_compra=@idCompra,
        @monto=@montoPago, @fecha=@hoy, @id_medio=@transferencia,
        @referencia=N'TRF-CV-PROV-003', @id_usuario=@admin;

    /* =============================================================
       2. VENTAS Y COBROS
       ============================================================= */
    PRINT N'2/3 - Registrando seis ventas';

    -- Venta adicional 1: efectivo, cliente Juana Pérez.
    SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":3},{"id_producto":',@pIbu,N',"cantidad":2}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @id_cliente=@cli1, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@efectivo, @monto=@total, @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero;

    -- Venta adicional 2: pago completo por QR.
    SET @j = CONCAT(N'[{"id_producto":',@pVitC,N',"cantidad":2},{"id_producto":',@pOme,N',"cantidad":1}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@qr, @monto=@total,
        @referencia=N'QR-CV-VENTA-002', @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero;

    -- Venta adicional 3: pago mixto (efectivo y tarjeta).
    SET @j = CONCAT(N'[{"id_producto":',@pGel,N',"cantidad":2},{"id_producto":',@pGasa,N',"cantidad":3}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    IF @total > 20
    BEGIN
        EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@efectivo, @monto=20, @id_usuario=@cajero;
        SET @montoPago = @total - 20;
        EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@tarjeta, @monto=@montoPago,
            @referencia=N'POS-CV-VENTA-003', @id_usuario=@cajero;
    END
    ELSE
        EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@efectivo, @monto=@total, @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero;

    -- Venta adicional 4: Roberto Salvatierra, con anticipo por transferencia y saldo a crédito.
    SET @j = CONCAT(N'[{"id_producto":',@pIbu,N',"cantidad":2},{"id_producto":',@pOme,N',"cantidad":1}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @id_cliente=@cli2, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    SET @montoPago = CASE WHEN @total > 10 THEN 10 ELSE @total / 2 END;
    EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@transferencia,
        @monto=@montoPago, @referencia=N'TRF-CV-VENTA-004', @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero, @a_credito=1;

    -- Venta adicional 5: Clínica Los Álamos Demo, con anticipo QR y saldo a crédito.
    SET @j = CONCAT(N'[{"id_producto":',@pGasa,N',"cantidad":4},{"id_producto":',@pJer,N',"cantidad":10},{"id_producto":',@pAmox,N',"cantidad":1}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @id_cliente=@cli3, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    SET @montoPago = CASE WHEN @total > 25 THEN 25 ELSE @total / 2 END;
    EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@qr,
        @monto=@montoPago, @referencia=N'QR-CV-VENTA-005', @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero, @a_credito=1;

    -- Venta adicional 6: pago completo con tarjeta.
    SET @j = CONCAT(N'[{"id_producto":',@pGel,N',"cantidad":1},{"id_producto":',@pPara,N',"cantidad":2}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@sesion, @detalle=@j;
    SET @idVenta = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @total = (SELECT total FROM dbo.Venta WHERE id_venta=@idVenta);
    EXEC dbo.usp_Cobro_Registrar @id_venta=@idVenta, @id_medio=@tarjeta, @monto=@total,
        @referencia=N'POS-CV-VENTA-006', @id_usuario=@cajero;
    EXEC dbo.usp_Venta_Confirmar @id_venta=@idVenta, @id_usuario=@cajero;

    /* =============================================================
       3. COBRO PARCIAL DE CRÉDITO Y CONTABILIDAD
       ============================================================= */
    PRINT N'3/3 - Registrando cobro de crédito y asientos pendientes';
    SET @idCuenta = (
        SELECT TOP (1) cp.id_cuenta
        FROM dbo.CuentaPorCobrar cp
        JOIN dbo.Venta v ON v.id_venta=cp.id_venta
        JOIN dbo.Cliente c ON c.id_cliente=cp.id_cliente
        WHERE c.documento=N'9000002' AND cp.saldo > 0
        ORDER BY cp.id_cuenta DESC);
    IF @idCuenta IS NOT NULL
    BEGIN
        SET @saldo = (SELECT saldo FROM dbo.CuentaPorCobrar WHERE id_cuenta=@idCuenta);
        SET @montoPago = CASE WHEN @saldo > 5 THEN 5 ELSE @saldo END;
        EXEC dbo.usp_CuentaPorCobrar_RegistrarCobro @id_cuenta=@idCuenta,
            @monto=@montoPago, @id_medio=@efectivo, @id_sesion=@sesion, @id_usuario=@cajero;
    END;

    EXEC dbo.usp_Asiento_GenerarPendientes @id_usuario=@admin;

    COMMIT TRANSACTION;
    PRINT N'La carga adicional terminó correctamente: 3 compras y 6 ventas registradas.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @error NVARCHAR(2048) = ERROR_MESSAGE();
    THROW 51010, @error, 1;
END CATCH;
END;
GO
