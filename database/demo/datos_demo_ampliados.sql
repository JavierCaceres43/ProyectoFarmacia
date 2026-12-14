/*
===============================================================================
FARMACIA MAMAN - DATOS DE DEMOSTRACIÓN AMPLIADOS
Archivo: database/demo/datos_demo_ampliados.sql

ORDEN DE EJECUCIÓN:
  1. Instalar tablas, datos iniciales, procedimientos y migraciones.
  2. Ejecutar database/demo/datos_demo.sql.
  3. Ejecutar este archivo.

OBJETIVO:
  Agregar datos relacionados para ampliar las pruebas de catálogo,
  proveedores/clientes, compras, recepciones, inventario, ventas, crédito,
  caja, tesorería, gastos y contabilidad.

REGLAS:
  - NO crea usuarios ni roles. Usa los usuarios que ya creó datos_demo.sql.
  - No inserta directamente movimientos en tablas transaccionales.
    Utiliza los procedimientos almacenados del proyecto.
  - Las existencias nuevas se generan mediante compras y recepciones.
  - Las ventas descuentan inventario por el flujo normal del sistema.
  - Usa referencias DEMO-AMP-... como marca de idempotencia.
  - Si ya encuentra la marca de carga, no vuelve a ejecutar.
  - Todo se ejecuta en una transacción; ante error, se revierte.

EJECUTAR SOLO EN BASE DE DATOS DE PRUEBA.
===============================================================================
*/
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

/* Debe existir la carga base y sus usuarios de demostración. */
IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE usuario = N'demo')
BEGIN
    THROW 51100, 'Primero ejecute database/demo/datos_demo.sql. No existe el usuario demo.', 1;
END;
GO

/* Marca de idempotencia: la primera compra ampliada. */
IF EXISTS (SELECT 1 FROM dbo.Compra WHERE documento_ref = N'DEMO-AMP-C-001')
BEGIN
    PRINT N'Los datos ampliados ya fueron cargados. No se realizaron cambios.';
END
ELSE
BEGIN
    DECLARE
        @hoy DATE = CONVERT(DATE, SYSDATETIME()),
        @demo INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo'),
        @cajera INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.cajera'),
        @cajero INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.cajero'),
        @farmaceutico INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.farmaceutico'),
        @efectivo INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Efectivo'),
        @transf INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Transferencia bancaria'),
        @qr INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'QR'),
        @catAnalg INT, @catVit INT, @catGastro INT, @catCuid INT, @catCur INT,
        @provA INT, @provB INT, @cliA INT, @cliB INT,
        @pLora INT, @pSales INT, @pComplejo INT, @pGel INT, @pVenda INT,
        @pGuantes INT, @pProtector INT, @pTermo INT,
        @compra1 INT, @compra2 INT, @recep INT, @costo INT,
        @ses INT, @venta INT, @cxc INT, @monto DECIMAL(12,2),
        @json NVARCHAR(MAX), @fecha DATE;

    /* Validaciones previas: no comenzar si falta una dependencia. */
    SET @catAnalg = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Analgésicos y antiinflamatorios');
    SET @catVit = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Vitaminas y suplementos');
    SET @catGastro = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Gastrointestinales');
    SET @catCuid = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cuidado personal');
    SET @catCur = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Material de curación y equipos');

    IF @demo IS NULL OR @cajera IS NULL OR @cajero IS NULL OR @farmaceutico IS NULL
       OR @efectivo IS NULL OR @transf IS NULL OR @qr IS NULL
       OR @catAnalg IS NULL OR @catVit IS NULL OR @catGastro IS NULL OR @catCuid IS NULL OR @catCur IS NULL
    BEGIN
        THROW 51101, 'Faltan usuarios demo, medios de pago o categorías de datos_demo.sql. No se cargó nada.', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        PRINT N'1. Catálogo ampliado';

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Loratadina', @marca=N'Genérico ampliado', @presentacion=N'10 mg x 10 comprimidos',
            @precio_costo=0, @precio_venta=13.50, @controla_lote=1, @stock_minimo=12,
            @id_categoria=@catGastro, @id_usuario=@demo,
            @tipo_dispensacion=N'OTC', @principio_activo=N'Loratadina',
            @concentracion=N'10 mg', @forma_farmaceutica=N'Comprimido',
            @laboratorio=N'Laboratorio Demo Ampliado', @es_medicamento=1;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Sales de rehidratación oral', @marca=N'RehidraDemo', @presentacion=N'Sobre x 1',
            @precio_costo=0, @precio_venta=5.00, @controla_lote=1, @stock_minimo=20,
            @id_categoria=@catGastro, @id_usuario=@demo,
            @tipo_dispensacion=N'OTC', @principio_activo=N'Sales de rehidratación oral',
            @concentracion=N'Sobre', @forma_farmaceutica=N'Polvo oral',
            @laboratorio=N'Laboratorio Demo Ampliado', @es_medicamento=1;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Complejo B', @marca=N'VitaDemo Ampliado', @presentacion=N'30 comprimidos',
            @precio_costo=0, @precio_venta=28.00, @controla_lote=1, @stock_minimo=10,
            @id_categoria=@catVit, @id_usuario=@demo,
            @tipo_dispensacion=N'OTC', @principio_activo=N'Vitaminas del complejo B',
            @concentracion=N'Varios', @forma_farmaceutica=N'Comprimido',
            @laboratorio=N'Vita Demo', @es_medicamento=1;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Protector solar', @marca=N'SolDemo', @presentacion=N'FPS 50 tubo 90 g',
            @precio_costo=0, @precio_venta=65.00, @controla_lote=0, @stock_minimo=6,
            @id_categoria=@catCuid, @id_usuario=@demo;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Venda elástica', @marca=N'CuraDemo Ampliado', @presentacion=N'10 cm x 5 m',
            @precio_costo=0, @precio_venta=18.00, @controla_lote=0, @stock_minimo=10,
            @id_categoria=@catCur, @id_usuario=@demo;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Guantes de nitrilo', @marca=N'CuraDemo Ampliado', @presentacion=N'Caja x 100 unidades',
            @precio_costo=0, @precio_venta=75.00, @controla_lote=0, @stock_minimo=8,
            @id_categoria=@catCur, @id_usuario=@demo;

        EXEC dbo.usp_Producto_Registrar
            @nombre=N'Gel antibacterial', @marca=N'HigieneDemo Ampliado', @presentacion=N'500 ml',
            @precio_costo=0, @precio_venta=22.00, @controla_lote=0, @stock_minimo=10,
            @id_categoria=@catCuid, @id_usuario=@demo;

        SET @pLora = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Loratadina' AND marca=N'Genérico ampliado');
        SET @pSales = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Sales de rehidratación oral' AND marca=N'RehidraDemo');
        SET @pComplejo = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Complejo B' AND marca=N'VitaDemo Ampliado');
        SET @pProtector = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Protector solar' AND marca=N'SolDemo');
        SET @pVenda = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Venda elástica' AND marca=N'CuraDemo Ampliado');
        SET @pGuantes = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Guantes de nitrilo' AND marca=N'CuraDemo Ampliado');
        SET @pGel = (SELECT id_producto FROM dbo.Producto WHERE nombre=N'Gel antibacterial' AND marca=N'HigieneDemo Ampliado');

        IF @pLora IS NULL OR @pSales IS NULL OR @pComplejo IS NULL OR @pProtector IS NULL
           OR @pVenda IS NULL OR @pGuantes IS NULL OR @pGel IS NULL
            THROW 51102, 'No se pudieron recuperar todos los productos ampliados.', 1;

        PRINT N'2. Proveedores y clientes ampliados';

        EXEC dbo.usp_Proveedor_Registrar
            @nombre=N'Distribuidora Bienestar Demo', @nit=N'1099000101', @id_usuario=@demo,
            @contacto=N'Elena Mercado', @telefono=N'70001001',
            @correo=N'bienestar@example.test', @direccion=N'Av. Demostración 101', @dias_credito=30;

        EXEC dbo.usp_Proveedor_Registrar
            @nombre=N'Insumos y Cuidado Demo', @nit=N'1099000102', @id_usuario=@demo,
            @contacto=N'Pablo Ríos', @telefono=N'70001002',
            @correo=N'insumos@example.test', @direccion=N'Calle Ejemplo 202', @dias_credito=15;

        SET @provA = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit=N'1099000101');
        SET @provB = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit=N'1099000102');

        EXEC dbo.usp_Cliente_Registrar
            @nombre=N'Claudia Fernández', @documento=N'9900201', @limite_credito=250,
            @id_usuario=@demo, @tipo_documento=N'CI', @telefono=N'71002001',
            @correo=N'claudia@example.test', @direccion=N'Barrio Los Pinos', @dias_credito=15;

        EXEC dbo.usp_Cliente_Registrar
            @nombre=N'Centro Médico Demo Norte', @documento=N'2099000301', @limite_credito=1800,
            @id_usuario=@demo, @tipo_documento=N'NIT', @razon_social=N'Centro Médico Demo Norte',
            @telefono=N'33003001', @correo=N'compras.norte@example.test',
            @direccion=N'Av. Salud 303', @dias_credito=30;

        SET @cliA = (SELECT id_cliente FROM dbo.Cliente WHERE documento=N'9900201');
        SET @cliB = (SELECT id_cliente FROM dbo.Cliente WHERE documento=N'2099000301');

        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pLora, @id_proveedor=@provA, @ultimo_costo=6.50, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pSales, @id_proveedor=@provA, @ultimo_costo=2.00, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pComplejo, @id_proveedor=@provA, @ultimo_costo=12.00, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pProtector, @id_proveedor=@provB, @ultimo_costo=42.00, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pVenda, @id_proveedor=@provB, @ultimo_costo=8.00, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pGuantes, @id_proveedor=@provB, @ultimo_costo=48.00, @id_usuario=@demo;
        EXEC dbo.usp_ProductoProveedor_Registrar @id_producto=@pGel, @id_proveedor=@provB, @ultimo_costo=11.00, @id_usuario=@demo;

        PRINT N'3. Compras, recepciones y lotes';

        SET @fecha = DATEADD(DAY,-4,@hoy);
        SET @json = CONCAT(
            N'[{"id_producto":',@pLora,N',"cantidad":80,"costo_unitario":6.50,"destino":"Mercaderia"},',
            N'{"id_producto":',@pSales,N',"cantidad":100,"costo_unitario":2.00,"destino":"Mercaderia"},',
            N'{"id_producto":',@pComplejo,N',"cantidad":40,"costo_unitario":12.00,"destino":"Mercaderia"}]'
        );
        EXEC dbo.usp_Compra_Registrar
            @id_proveedor=@provA, @fecha=@fecha, @documento_ref=N'DEMO-AMP-C-001',
            @condicion_pago=N'Credito', @detalle=@json, @id_usuario=@demo;
        SET @compra1 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-AMP-C-001');

        EXEC dbo.usp_CostoAdicional_Registrar
            @id_compra=@compra1, @tipo=N'Flete', @importe=30, @fecha=@fecha, @id_usuario=@demo;
        SET @costo = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra=@compra1);
        EXEC dbo.usp_DistribucionCosto_Calcular @id_costo=@costo, @criterio=N'Valor', @id_usuario=@demo;

        SET @json = CONCAT(
            N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra1 AND id_producto=@pLora),
            N',"cant_recibida":80,"numero_lote":"LOR-AMP-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,480,@hoy),23),N'"},',
            N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra1 AND id_producto=@pSales),
            N',"cant_recibida":100,"numero_lote":"SAL-AMP-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,300,@hoy),23),N'"},',
            N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra1 AND id_producto=@pComplejo),
            N',"cant_recibida":40,"numero_lote":"CB-AMP-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,600,@hoy),23),N'"}]'
        );
        EXEC dbo.usp_Recepcion_Registrar @id_compra=@compra1, @fecha=@fecha, @detalle=@json, @id_usuario=@demo;
        SET @recep = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra=@compra1);
        EXEC dbo.usp_Recepcion_Confirmar @id_recepcion=@recep, @id_usuario=@demo;

        SET @fecha = DATEADD(DAY,-2,@hoy);
        SET @json = CONCAT(
            N'[{"id_producto":',@pProtector,N',"cantidad":30,"costo_unitario":42.00,"destino":"Mercaderia"},',
            N'{"id_producto":',@pVenda,N',"cantidad":50,"costo_unitario":8.00,"destino":"Mercaderia"},',
            N'{"id_producto":',@pGuantes,N',"cantidad":20,"costo_unitario":48.00,"destino":"Mercaderia"},',
            N'{"id_producto":',@pGel,N',"cantidad":40,"costo_unitario":11.00,"destino":"Mercaderia"}]'
        );
        EXEC dbo.usp_Compra_Registrar
            @id_proveedor=@provB, @fecha=@fecha, @documento_ref=N'DEMO-AMP-C-002',
            @condicion_pago=N'Contado', @detalle=@json, @id_usuario=@demo,
            @id_medio_pago=@transf, @referencia_pago=N'DEMO-AMP-TRF-001';
        SET @compra2 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref=N'DEMO-AMP-C-002');

        SET @json = CONCAT(
            N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra2 AND id_producto=@pProtector),N',"cant_recibida":30},',
            N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra2 AND id_producto=@pVenda),N',"cant_recibida":50},',
            N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra2 AND id_producto=@pGuantes),N',"cant_recibida":20},',
            N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra=@compra2 AND id_producto=@pGel),N',"cant_recibida":40}]'
        );
        EXEC dbo.usp_Recepcion_Registrar @id_compra=@compra2, @fecha=@fecha, @detalle=@json, @id_usuario=@demo;
        SET @recep = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra=@compra2);
        EXEC dbo.usp_Recepcion_Confirmar @id_recepcion=@recep, @id_usuario=@demo;

        SET @monto = (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra=@compra1);
        IF @monto > 0
            EXEC dbo.usp_PagoProveedor_Registrar
                @id_compra=@compra1, @monto=100, @fecha=@hoy, @id_medio=@transf,
                @referencia=N'DEMO-AMP-PROV-001', @id_usuario=@demo;

        PRINT N'4. Inventario: movimientos de ajuste de ejemplo';
        DECLARE @loteAmp INT = (SELECT TOP (1) id_lote FROM dbo.Lote WHERE id_producto=@pLora AND numero_lote=N'LOR-AMP-001');
        IF @loteAmp IS NOT NULL
            EXEC dbo.usp_Inventario_Ajustar
                @id_lote=@loteAmp, @tipo=N'AjusteSalida', @cantidad=1,
                @motivo=N'Ajuste de demostración por diferencia de conteo físico',
                @id_usuario=@farmaceutico, @id_aprobador=@demo;

        PRINT N'5. Ventas y crédito';

        /* datos_demo.sql deja un turno abierto para demo.cajero. Se reutiliza. */
        SET @ses = (
            SELECT TOP (1) id_sesion
            FROM dbo.SesionCaja
            WHERE id_usuario=@cajero AND estado=N'Abierta'
            ORDER BY id_sesion DESC
        );
        IF @ses IS NULL
        BEGIN
            THROW 51103, 'No existe una sesión abierta para demo.cajero. No se abrirá otra caja automáticamente; revise datos_demo.sql.', 1;
        END;

        /* Venta de contado pagada por QR. */
        SET @json = CONCAT(
            N'[{"id_producto":',@pLora,N',"cantidad":3},',
            N'{"id_producto":',@pSales,N',"cantidad":5},',
            N'{"id_producto":',@pGel,N',"cantidad":2}]'
        );
        EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@ses, @detalle=@json;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta=@venta);
        EXEC dbo.usp_Cobro_Registrar
            @id_venta=@venta, @id_medio=@qr, @monto=@monto,
            @referencia=N'DEMO-AMP-QR-001', @id_usuario=@cajero;
        EXEC dbo.usp_Venta_Confirmar @id_venta=@venta, @id_usuario=@cajero;

        /* Venta a crédito con anticipo y saldo pendiente. */
        SET @json = CONCAT(
            N'[{"id_producto":',@pComplejo,N',"cantidad":4},',
            N'{"id_producto":',@pProtector,N',"cantidad":2},',
            N'{"id_producto":',@pVenda,N',"cantidad":5}]'
        );
        EXEC dbo.usp_Venta_Registrar
            @id_usuario=@cajero, @id_sesion=@ses, @id_cliente=@cliB, @detalle=@json;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta);
        EXEC dbo.usp_Cobro_Registrar
            @id_venta=@venta, @id_medio=@transf, @monto=100,
            @referencia=N'DEMO-AMP-ANT-001', @id_usuario=@cajero;
        EXEC dbo.usp_Venta_Confirmar @id_venta=@venta, @id_usuario=@cajero, @a_credito=1;

        SET @cxc = (SELECT id_cuenta FROM dbo.CuentaPorCobrar WHERE id_venta=@venta);
        IF @cxc IS NOT NULL
            EXEC dbo.usp_CuentaPorCobrar_RegistrarCobro
                @id_cuenta=@cxc, @monto=50, @id_medio=@efectivo,
                @id_sesion=@ses, @id_usuario=@cajero;

        /* Segunda venta de contado para ampliar filtros por fecha y producto. */
        SET @json = CONCAT(
            N'[{"id_producto":',@pGuantes,N',"cantidad":1},',
            N'{"id_producto":',@pProtector,N',"cantidad":1}]'
        );
        EXEC dbo.usp_Venta_Registrar @id_usuario=@cajero, @id_sesion=@ses, @id_cliente=@cliA, @detalle=@json;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta=@venta);
        EXEC dbo.usp_Cobro_Registrar
            @id_venta=@venta, @id_medio=@efectivo, @monto=@monto, @id_usuario=@cajero;
        EXEC dbo.usp_Venta_Confirmar @id_venta=@venta, @id_usuario=@cajero;

        PRINT N'6. Gastos operativos y caja';
        EXEC dbo.usp_Gasto_Registrar
            @tipo=N'Operativo', @clasificacion=N'Mantenimiento',
            @importe=95, @fecha=@hoy, @respaldo=N'REC-DEMO-AMP-001',
            @id_medio=@transf, @id_usuario=@demo;

        EXEC dbo.usp_Gasto_Registrar
            @tipo=N'Operativo', @clasificacion=N'Papelería',
            @importe=42, @fecha=@hoy, @respaldo=N'REC-DEMO-AMP-002',
            @id_medio=@transf, @id_usuario=@demo;

        PRINT N'7. Contabilidad';
        EXEC dbo.usp_Asiento_GenerarPendientes @id_usuario=@demo;

        COMMIT TRANSACTION;
        PRINT N'Datos ampliados cargados correctamente.';
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        DECLARE @error NVARCHAR(2048) =
            CONCAT(N'Falló la carga ampliada; se revirtieron los cambios. ',
                   ERROR_MESSAGE(), N' [', COALESCE(ERROR_PROCEDURE(),N'adhoc'),
                   N', línea ', ERROR_LINE(), N']');
        THROW 51110, @error, 1;
    END CATCH;
END;
GO

/* Resumen de datos para verificar la carga. */
SELECT N'Productos' AS modulo, COUNT(*) AS total FROM dbo.Producto
UNION ALL SELECT N'Proveedores', COUNT(*) FROM dbo.Proveedor
UNION ALL SELECT N'Clientes', COUNT(*) FROM dbo.Cliente
UNION ALL SELECT N'Compras', COUNT(*) FROM dbo.Compra
UNION ALL SELECT N'Recepciones', COUNT(*) FROM dbo.Recepcion
UNION ALL SELECT N'Lotes', COUNT(*) FROM dbo.Lote
UNION ALL SELECT N'Movimientos de inventario', COUNT(*) FROM dbo.MovimientoInventario
UNION ALL SELECT N'Ventas', COUNT(*) FROM dbo.Venta
UNION ALL SELECT N'Cuentas por cobrar', COUNT(*) FROM dbo.CuentaPorCobrar
UNION ALL SELECT N'Cobros', COUNT(*) FROM dbo.Cobro
UNION ALL SELECT N'Gastos', COUNT(*) FROM dbo.Gasto
UNION ALL SELECT N'Asientos contables', COUNT(*) FROM dbo.Asiento;
GO
