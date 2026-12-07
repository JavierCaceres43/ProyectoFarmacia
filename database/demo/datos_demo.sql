/* =====================================================================
   FARMACIA MAMAN - Datos de demostración (opcional)
   Carga datos de ejemplo coherentes en los 11 módulos, con al menos 5
   registros en cada uno, para que ninguna pantalla aparezca vacía.

   - Ejecutar DESPUÉS de install/01 a 06 y de todas las migraciones,
     sobre una base recién creada (sin datos de prueba del script 07).
   - Todo se carga con los procedimientos almacenados reales: los lotes
     salen de las recepciones, las ventas descuentan stock por FEFO, la
     caja y los asientos contables se generan solos.
   - La persona de demostración es «Leandro Demo» (usuario demo, rol
     Administradora). Una cajera y un cajero registran las ventas.
   - Todo o nada: si un paso falla, se deshace la carga completa.
   - Si los datos de demostración ya están cargados, no hace nada.
   - Los usuarios de demostración quedan SIN contraseña utilizable: para
     ingresar con ellos ejecute en backend/:
        $env:DEMO_PASSWORD = '<clave>'; npm run demo:claves
     (la contraseña nunca se guarda en el repositorio).

   Forma de ejecutarlo (Windows):
     sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i database\demo\datos_demo.sql -o "$env:TEMP\datos_demo.log"
   o bien: database\scripts\rebuild.ps1 -Force -ConDemo
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET XACT_ABORT ON;
GO
IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE usuario = N'demo')
BEGIN
    PRINT N'Los datos de demostración ya estaban cargados (existe el usuario demo). No se hizo nada.';
    SET NOEXEC ON;
END
GO
DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolAdmin INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
DECLARE @rolContable INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
DECLARE @efectivo INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Efectivo');
DECLARE @transf INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Transferencia bancaria');
DECLARE @qr INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'QR');
DECLARE @tarjeta INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Tarjeta');
DECLARE @cajaPrincipal INT = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'Caja principal');
DECLARE @PH NVARCHAR(100) = N'REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION';
DECLARE @demo INT, @cajera INT, @cajero INT, @contadora INT, @farmaceutico INT;
DECLARE @j NVARCHAR(MAX), @n INT, @monto DECIMAL(12,2), @d DATE, @msg NVARCHAR(400);
DECLARE @catAnalg INT, @catAntib INT, @catVit INT, @catCuid INT, @catCur INT, @catGastro INT;
DECLARE @pPara INT, @pIbu INT, @pAmox INT, @pVitC INT, @pOme INT, @pGel INT, @pGasa INT, @pJer INT, @pTermo INT;
DECLARE @prov1 INT, @prov2 INT, @prov3 INT, @prov4 INT, @prov5 INT;
DECLARE @cli1 INT, @cli2 INT, @cli3 INT, @cli4 INT, @cli5 INT;
DECLARE @c1 INT, @c2 INT, @c3 INT, @c4 INT, @c5 INT, @rec INT, @costo INT, @dTermo INT;
DECLARE @cajaMostrador INT, @ses1 INT, @ses2 INT, @banco INT;
DECLARE @v INT, @v1 INT, @v2 INT, @v3 INT, @v4 INT, @v5 INT, @v6 INT, @v7 INT, @v8 INT, @cxc INT, @dv INT;
DECLARE @camp1 INT, @camp2 INT, @camp3 INT, @camp4 INT, @camp5 INT, @promo INT;
DECLARE @lote INT, @cta_bancos INT, @cta_capital INT;

/* Compras y recepciones con fechas de las últimas semanas: el periodo contable de esos meses debe existir */
INSERT dbo.PeriodoContable(mes, anio)
SELECT DISTINCT MONTH(f), YEAR(f)
FROM (VALUES (DATEADD(DAY,-30,@hoy)),(DATEADD(DAY,-15,@hoy)),(@hoy)) x(f)
WHERE NOT EXISTS (SELECT 1 FROM dbo.PeriodoContable p WHERE p.mes = MONTH(x.f) AND p.anio = YEAR(x.f));

BEGIN TRY
BEGIN TRAN;

/* ---------- 1. SEGURIDAD: la persona demo y su equipo ---------- */
PRINT N'1. Seguridad';
EXEC dbo.usp_Usuario_Registrar @nombre = N'Leandro Demo', @usuario = N'demo', @contrasena_cifrada = @PH, @id_rol = @rolAdmin, @id_usuario_admin = @admin;
SET @demo = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo');
-- desde aquí, todo lo registra la persona demo
EXEC dbo.usp_Usuario_Registrar N'María Quispe', N'demo.cajera', @PH, @rolPersonal, @demo;
EXEC dbo.usp_Usuario_Registrar N'Jorge Mamani', N'demo.cajero', @PH, @rolPersonal, @demo;
EXEC dbo.usp_Usuario_Registrar N'Ana Rojas', N'demo.contadora', @PH, @rolContable, @demo;
EXEC dbo.usp_Usuario_Registrar N'Carlos Vargas', N'demo.farmaceutico', @PH, @rolPersonal, @demo;
SET @cajera = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.cajera');
SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.cajero');
SET @contadora = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.contadora');
SET @farmaceutico = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'demo.farmaceutico');
-- un ingreso exitoso de cada uno para que el historial y el último acceso no estén vacíos
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @demo, @exitoso = 1;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @cajera, @exitoso = 1;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @cajero, @exitoso = 1;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @contadora, @exitoso = 1;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @farmaceutico, @exitoso = 0;   -- un intento fallido (sin bloquear)

/* ---------- 2. CATÁLOGO ---------- */
PRINT N'2. Catálogo';
EXEC dbo.usp_Categoria_Registrar @nombre = N'Analgésicos y antiinflamatorios', @id_usuario = @demo;
EXEC dbo.usp_Categoria_Registrar @nombre = N'Antibióticos', @id_usuario = @demo;
EXEC dbo.usp_Categoria_Registrar @nombre = N'Vitaminas y suplementos', @id_usuario = @demo;
EXEC dbo.usp_Categoria_Registrar @nombre = N'Gastrointestinales', @id_usuario = @demo;
EXEC dbo.usp_Categoria_Registrar @nombre = N'Cuidado personal', @id_usuario = @demo;
EXEC dbo.usp_Categoria_Registrar @nombre = N'Material de curación y equipos', @id_usuario = @demo;
SET @catAnalg = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Analgésicos y antiinflamatorios');
SET @catAntib = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Antibióticos');
SET @catVit = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Vitaminas y suplementos');
SET @catGastro = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Gastrointestinales');
SET @catCuid = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cuidado personal');
SET @catCur = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Material de curación y equipos');

-- medicamentos (controlan lote y vencimiento); el costo real lo fija la recepción
EXEC dbo.usp_Producto_Registrar @nombre = N'Paracetamol', @marca = N'Genérico demo', @presentacion = N'500 mg x 20 comprimidos', @precio_costo = 0, @precio_venta = 5.00,
     @controla_lote = 1, @stock_minimo = 30, @id_categoria = @catAnalg, @id_usuario = @demo,
     @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol', @concentracion = N'500 mg', @forma_farmaceutica = N'Comprimido', @laboratorio = N'Laboratorio Demo', @es_medicamento = 1;
EXEC dbo.usp_Producto_Registrar @nombre = N'Ibuprofeno', @marca = N'Genérico demo', @presentacion = N'400 mg x 10 comprimidos', @precio_costo = 0, @precio_venta = 6.00,
     @controla_lote = 1, @stock_minimo = 20, @id_categoria = @catAnalg, @id_usuario = @demo,
     @tipo_dispensacion = N'OTC', @principio_activo = N'Ibuprofeno', @concentracion = N'400 mg', @forma_farmaceutica = N'Comprimido', @laboratorio = N'Laboratorio Demo', @es_medicamento = 1;
EXEC dbo.usp_Producto_Registrar @nombre = N'Amoxicilina', @marca = N'Genérico demo', @presentacion = N'500 mg x 12 cápsulas', @precio_costo = 0, @precio_venta = 25.00,
     @controla_lote = 1, @stock_minimo = 10, @id_categoria = @catAntib, @id_usuario = @demo,
     @tipo_dispensacion = N'RecetaSimple', @principio_activo = N'Amoxicilina', @concentracion = N'500 mg', @forma_farmaceutica = N'Cápsula', @laboratorio = N'Laboratorio Demo', @es_medicamento = 1;
EXEC dbo.usp_Producto_Registrar @nombre = N'Vitamina C efervescente', @marca = N'VitaDemo', @presentacion = N'1 g x 10 tabletas', @precio_costo = 0, @precio_venta = 18.00,
     @controla_lote = 1, @stock_minimo = 10, @id_categoria = @catVit, @id_usuario = @demo,
     @tipo_dispensacion = N'OTC', @principio_activo = N'Ácido ascórbico', @concentracion = N'1 g', @forma_farmaceutica = N'Tableta efervescente', @laboratorio = N'Laboratorio Demo', @es_medicamento = 1;
EXEC dbo.usp_Producto_Registrar @nombre = N'Omeprazol', @marca = N'Genérico demo', @presentacion = N'20 mg x 14 cápsulas', @precio_costo = 0, @precio_venta = 14.00,
     @controla_lote = 1, @stock_minimo = 10, @id_categoria = @catGastro, @id_usuario = @demo,
     @tipo_dispensacion = N'OTC', @principio_activo = N'Omeprazol', @concentracion = N'20 mg', @forma_farmaceutica = N'Cápsula', @laboratorio = N'Laboratorio Demo', @es_medicamento = 1;
-- productos sin control de lote
EXEC dbo.usp_Producto_Registrar @nombre = N'Alcohol en gel', @marca = N'LimpiaDemo', @presentacion = N'250 ml', @precio_costo = 0, @precio_venta = 15.00,
     @controla_lote = 0, @stock_minimo = 10, @id_categoria = @catCuid, @id_usuario = @demo;
EXEC dbo.usp_Producto_Registrar @nombre = N'Gasa estéril', @marca = N'CuraDemo', @presentacion = N'10 x 10 cm, sobre x 10', @precio_costo = 0, @precio_venta = 7.00,
     @controla_lote = 0, @stock_minimo = 15, @id_categoria = @catCur, @id_usuario = @demo;
EXEC dbo.usp_Producto_Registrar @nombre = N'Jeringa descartable', @marca = N'CuraDemo', @presentacion = N'5 ml con aguja', @precio_costo = 0, @precio_venta = 2.00,
     @controla_lote = 0, @stock_minimo = 50, @id_categoria = @catCur, @id_usuario = @demo;
-- equipo de la farmacia: se compra como bien durable (activo fijo), no como mercadería
EXEC dbo.usp_Producto_Registrar @nombre = N'Termohigrómetro digital', @marca = N'MedidaDemo', @presentacion = N'Unidad', @precio_costo = 0, @precio_venta = 450.00,
     @controla_lote = 0, @stock_minimo = 0, @id_categoria = @catCur, @id_usuario = @demo;
SET @pPara = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Paracetamol' AND marca = N'Genérico demo');
SET @pIbu = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Ibuprofeno' AND marca = N'Genérico demo');
SET @pAmox = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Amoxicilina' AND marca = N'Genérico demo');
SET @pVitC = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Vitamina C efervescente');
SET @pOme = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Omeprazol' AND marca = N'Genérico demo');
SET @pGel = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Alcohol en gel');
SET @pGasa = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Gasa estéril');
SET @pJer = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Jeringa descartable' AND marca = N'CuraDemo');
SET @pTermo = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Termohigrómetro digital');
-- códigos de barras (prefijo 779 de ejemplo) y un QR interno
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pPara, @tipo = N'Barras', @codigo = N'7790000000017', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pIbu,  @tipo = N'Barras', @codigo = N'7790000000024', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pAmox, @tipo = N'Barras', @codigo = N'7790000000031', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pVitC, @tipo = N'Barras', @codigo = N'7790000000048', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pOme,  @tipo = N'Barras', @codigo = N'7790000000055', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pGel,  @tipo = N'Barras', @codigo = N'7790000000062', @id_usuario = @demo;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @pGasa, @tipo = N'Barras', @codigo = N'7790000000079', @id_usuario = @demo;
EXEC dbo.usp_Producto_GenerarQRInterno @id_producto = @pJer, @id_usuario = @demo;

/* ---------- 3. PROVEEDORES Y CLIENTES ---------- */
PRINT N'3. Proveedores y clientes';
EXEC dbo.usp_Proveedor_Registrar @nombre = N'Droguería Andina Demo S.R.L.', @nit = N'1000000011', @id_usuario = @demo, @contacto = N'Luis Fernández', @telefono = N'70000001', @correo = N'ventas@andina-demo.example', @direccion = N'Av. Ejemplo 100', @dias_credito = 30;
EXEC dbo.usp_Proveedor_Registrar @nombre = N'Distribuidora FarmaSur Demo', @nit = N'1000000022', @id_usuario = @demo, @contacto = N'Rosa Choque', @telefono = N'70000002', @correo = N'pedidos@farmasur-demo.example', @direccion = N'Calle Muestra 200', @dias_credito = 15;
EXEC dbo.usp_Proveedor_Registrar @nombre = N'Laboratorios Del Valle Demo', @nit = N'1000000033', @id_usuario = @demo, @contacto = N'Pedro Gutiérrez', @telefono = N'70000003', @correo = N'contacto@delvalle-demo.example', @direccion = N'Parque Industrial Demo, lote 3', @dias_credito = 45;
EXEC dbo.usp_Proveedor_Registrar @nombre = N'Insumos Médicos Oriente Demo', @nit = N'1000000044', @id_usuario = @demo, @contacto = N'Silvia Paz', @telefono = N'70000004', @correo = N'insumos@oriente-demo.example', @direccion = N'Av. Prueba 400', @dias_credito = 0;
EXEC dbo.usp_Proveedor_Registrar @nombre = N'Transportes Rápido Demo', @nit = N'1000000055', @id_usuario = @demo, @contacto = N'Mario Flores', @telefono = N'70000005', @correo = N'envios@rapido-demo.example', @direccion = N'Terminal de carga Demo', @dias_credito = 15;
SET @prov1 = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000011');
SET @prov2 = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000022');
SET @prov3 = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000033');
SET @prov4 = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000044');
SET @prov5 = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1000000055');
-- precios de referencia por proveedor
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pPara, @id_proveedor = @prov1, @ultimo_costo = 2.50, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pIbu,  @id_proveedor = @prov1, @ultimo_costo = 3.00, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pAmox, @id_proveedor = @prov3, @ultimo_costo = 14.00, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pVitC, @id_proveedor = @prov2, @ultimo_costo = 10.00, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pOme,  @id_proveedor = @prov2, @ultimo_costo = 7.00, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pGel,  @id_proveedor = @prov4, @ultimo_costo = 8.00, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pGasa, @id_proveedor = @prov4, @ultimo_costo = 3.50, @id_usuario = @demo;
EXEC dbo.usp_ProductoProveedor_Registrar @id_producto = @pJer,  @id_proveedor = @prov4, @ultimo_costo = 0.80, @id_usuario = @demo;

EXEC dbo.usp_Cliente_Registrar @nombre = N'Juana Pérez', @documento = N'9000001', @limite_credito = 500, @id_usuario = @demo, @tipo_documento = N'CI', @telefono = N'71000001', @direccion = N'Barrio Demo 1', @dias_credito = 30;
EXEC dbo.usp_Cliente_Registrar @nombre = N'Roberto Salvatierra', @documento = N'9000002', @limite_credito = 300, @id_usuario = @demo, @tipo_documento = N'CI', @telefono = N'71000002', @correo = N'roberto@correo-demo.example', @dias_credito = 15;
EXEC dbo.usp_Cliente_Registrar @nombre = N'Clínica San Demo', @documento = N'2000000019', @limite_credito = 2000, @id_usuario = @demo, @tipo_documento = N'NIT', @razon_social = N'Clínica San Demo S.A.', @telefono = N'33000001', @direccion = N'Av. Salud 500', @correo = N'compras@clinica-demo.example', @dias_credito = 30;
EXEC dbo.usp_Cliente_Registrar @nombre = N'Lucía Méndez', @documento = N'9000004', @limite_credito = 0, @id_usuario = @demo, @tipo_documento = N'CI', @telefono = N'71000004';
EXEC dbo.usp_Cliente_Registrar @nombre = N'Hogar de Ancianos Demo', @documento = N'2000000027', @limite_credito = 1000, @id_usuario = @demo, @tipo_documento = N'NIT', @razon_social = N'Fundación Hogar Demo', @telefono = N'33000002', @dias_credito = 45;
SET @cli1 = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9000001');
SET @cli2 = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9000002');
SET @cli3 = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'2000000019');
SET @cli4 = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9000004');
SET @cli5 = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'2000000027');

/* ---------- 4. CAJA Y TESORERÍA: cajas, cuenta bancaria ---------- */
PRINT N'4. Caja y tesorería';
EXEC dbo.usp_Caja_Registrar @nombre = N'Caja mostrador', @id_usuario = @demo;
SET @cajaMostrador = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'Caja mostrador');
SET @cta_bancos = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'1.1.2');
EXEC dbo.usp_CuentaBancaria_Registrar @banco = N'Banco Demo', @numero = N'1000-200300-1', @moneda = N'BOB', @id_cuenta_contable = @cta_bancos, @id_usuario = @demo, @saldo_inicial = 0;
SET @banco = (SELECT id_cuenta FROM dbo.CuentaBancaria WHERE numero = N'1000-200300-1');
-- los cobros por transferencia, QR y tarjeta llegan a esa cuenta
EXEC dbo.usp_MedioPago_Modificar @id_medio = @transf, @nombre = N'Transferencia bancaria', @id_cuenta_contable = @cta_bancos, @id_usuario = @demo, @id_cuenta_bancaria = @banco;
EXEC dbo.usp_MedioPago_Modificar @id_medio = @qr, @nombre = N'QR', @id_cuenta_contable = @cta_bancos, @id_usuario = @demo, @id_cuenta_bancaria = @banco;
EXEC dbo.usp_MedioPago_Modificar @id_medio = @tarjeta, @nombre = N'Tarjeta', @id_cuenta_contable = @cta_bancos, @id_usuario = @demo, @id_cuenta_bancaria = @banco;

/* ---------- 5. CONTABILIDAD: aporte de capital inicial ---------- */
PRINT N'5. Aporte de capital';
SET @cta_capital = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'3.1.1');
SET @d = DATEADD(DAY,-30,@hoy);
SET @j = CONCAT(N'[{"id_cuenta":',@cta_bancos,N',"debe":20000,"haber":0},{"id_cuenta":',@cta_capital,N',"debe":0,"haber":20000}]');
EXEC dbo.usp_Asiento_RegistrarAjuste @fecha = @d, @glosa = N'Aporte de capital inicial (demo)', @lineas = @j, @id_usuario = @demo;
EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta = @banco, @tipo = N'Depósito', @monto = 20000, @referencia = N'Aporte de capital inicial', @fecha = @d, @id_usuario = @demo;

/* ---------- 6. COMPRAS Y RECEPCIÓN: crean los lotes del inventario ---------- */
PRINT N'6. Compras';
-- Compra 1 (crédito, Droguería Andina): analgésicos, con flete del mismo proveedor
SET @d = DATEADD(DAY,-25,@hoy);
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":200,"costo_unitario":2.50,"destino":"Mercaderia"},',
                N'{"id_producto":',@pIbu,N',"cantidad":120,"costo_unitario":3.00,"destino":"Mercaderia"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov1, @fecha = @d, @documento_ref = N'DEMO-F-1001', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @demo;
SET @c1 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'DEMO-F-1001');
EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Flete', @importe = 40, @fecha = @d, @id_usuario = @demo;
SET @costo = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c1);
EXEC dbo.usp_DistribucionCosto_Calcular @id_costo = @costo, @criterio = N'Valor', @id_usuario = @demo;
SET @j = CONCAT(N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @pPara),
                N',"cant_recibida":200,"numero_lote":"PAR-2401","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,40,@hoy),23),N'"},',
                N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @pIbu),
                N',"cant_recibida":120,"numero_lote":"IBU-2410","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,540,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c1, @fecha = @d, @detalle = @j, @id_usuario = @demo;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c1);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @demo;

-- Compra 2 (contado por transferencia, FarmaSur): vitamina C y omeprazol, con 3 unidades dañadas
SET @d = DATEADD(DAY,-20,@hoy);
SET @j = CONCAT(N'[{"id_producto":',@pVitC,N',"cantidad":60,"costo_unitario":10.00,"destino":"Mercaderia"},',
                N'{"id_producto":',@pOme,N',"cantidad":80,"costo_unitario":7.00,"destino":"Mercaderia"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov2, @fecha = @d, @documento_ref = N'DEMO-F-2001', @condicion_pago = N'Contado', @detalle = @j, @id_usuario = @demo, @id_medio_pago = @transf, @referencia_pago = N'TRF-DEMO-0001';
SET @c2 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'DEMO-F-2001');
SET @j = CONCAT(N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c2 AND id_producto = @pVitC),
                N',"cant_recibida":60,"cant_danada":3,"numero_lote":"VTC-2405","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,300,@hoy),23),N'"},',
                N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c2 AND id_producto = @pOme),
                N',"cant_recibida":80,"numero_lote":"OME-2402","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,25,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c2, @fecha = @d, @detalle = @j, @id_usuario = @demo;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c2);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @demo;

-- Compra 3 (crédito, Laboratorios Del Valle): amoxicilina, con encomienda cobrada por un transportista
SET @d = DATEADD(DAY,-15,@hoy);
SET @j = CONCAT(N'[{"id_producto":',@pAmox,N',"cantidad":50,"costo_unitario":14.00,"destino":"Mercaderia"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov3, @fecha = @d, @documento_ref = N'DEMO-F-3001', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @demo;
SET @c3 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'DEMO-F-3001');
EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c3, @tipo = N'Encomienda', @importe = 25, @fecha = @d, @id_usuario = @demo, @cobrado_por = N'Tercero', @id_proveedor = @prov5;
SET @costo = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c3);
EXEC dbo.usp_DistribucionCosto_Calcular @id_costo = @costo, @criterio = N'Cantidad', @id_usuario = @demo;
SET @j = CONCAT(N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c3),
                N',"cant_recibida":50,"numero_lote":"AMX-2409","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,365,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c3, @fecha = @d, @detalle = @j, @id_usuario = @demo;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c3);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @demo;

-- Compra 4 (crédito, Insumos Oriente): insumos sin lote y el termohigrómetro como bien durable
SET @d = DATEADD(DAY,-10,@hoy);
SET @j = CONCAT(N'[{"id_producto":',@pGel,N',"cantidad":40,"costo_unitario":8.00,"destino":"Mercaderia"},',
                N'{"id_producto":',@pGasa,N',"cantidad":60,"costo_unitario":3.50,"destino":"Mercaderia"},',
                N'{"id_producto":',@pJer,N',"cantidad":300,"costo_unitario":0.80,"destino":"Mercaderia"},',
                N'{"id_producto":',@pTermo,N',"cantidad":1,"costo_unitario":360,"destino":"BienDurable"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov4, @fecha = @d, @documento_ref = N'DEMO-F-4001', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @demo;
SET @c4 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'DEMO-F-4001');
SET @dTermo = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c4 AND id_producto = @pTermo);
SET @j = CONCAT(N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c4 AND id_producto = @pGel),N',"cant_recibida":40},',
                N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c4 AND id_producto = @pGasa),N',"cant_recibida":60},',
                N'{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c4 AND id_producto = @pJer),N',"cant_recibida":300},',
                N'{"id_detalle_compra":',@dTermo,N',"cant_recibida":1}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c4, @fecha = @d, @detalle = @j, @id_usuario = @demo;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c4);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @demo;

-- Compra 5 (crédito, Droguería Andina): reposición de paracetamol con otro lote (vence más tarde: FEFO usa primero el anterior)
SET @d = DATEADD(DAY,-5,@hoy);
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":100,"costo_unitario":2.40,"destino":"Mercaderia"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov1, @fecha = @d, @documento_ref = N'DEMO-F-1002', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @demo;
SET @c5 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'DEMO-F-1002');
SET @j = CONCAT(N'[{"id_detalle_compra":',(SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c5),
                N',"cant_recibida":100,"numero_lote":"PAR-2412","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,720,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c5, @fecha = @d, @detalle = @j, @id_usuario = @demo;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c5);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @demo;

-- pagos a proveedores (por transferencia, con referencia)
EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c1, @monto = 400, @fecha = @hoy, @id_medio = @transf, @referencia = N'TRF-DEMO-0002', @id_usuario = @demo;
SET @monto = (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @c4);
EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c4, @monto = @monto, @fecha = @hoy, @id_medio = @transf, @referencia = N'TRF-DEMO-0003', @id_usuario = @demo;
EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c3, @monto = 300, @fecha = @hoy, @id_medio = @transf, @referencia = N'TRF-DEMO-0004', @id_usuario = @demo;
SET @costo = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c3);
EXEC dbo.usp_PagoCostoAdicional_Registrar @id_costo = @costo, @monto = 25, @fecha = @hoy, @id_medio = @transf, @referencia = N'TRF-DEMO-0005', @id_usuario = @demo;

-- devolución al proveedor: las 3 vitaminas dañadas no entraron al stock; se devuelven 2 omeprazol con envase roto
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pOme AND numero_lote = N'OME-2402');
SET @j = CONCAT(N'[{"id_lote":',@lote,N',"cantidad":2}]');
EXEC dbo.usp_DevolucionProveedor_Registrar @id_compra = @c2, @fecha = @hoy, @motivo = N'Envases rotos detectados en estantería', @compensacion = N'NotaCredito', @detalle = @j, @id_usuario = @demo;

/* ---------- 7. INVENTARIO: ajustes, bloqueo y alertas ---------- */
PRINT N'7. Inventario';
-- el farmacéutico registra y la persona demo aprueba
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pIbu AND numero_lote = N'IBU-2410');
EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 2, @motivo = N'Blísteres dañados por humedad', @id_usuario = @farmaceutico, @id_aprobador = @demo;
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pGasa);
EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteEntrada', @cantidad = 1, @motivo = N'Sobrante encontrado en el conteo físico', @id_usuario = @farmaceutico, @id_aprobador = @demo;
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pGel);
EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1, @motivo = N'Envase con fuga', @id_usuario = @farmaceutico, @id_aprobador = @demo;
-- un lote en cuarentena (bloqueado) para que la pantalla de lotes muestre ese estado
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pAmox AND numero_lote = N'AMX-2409');
EXEC dbo.usp_Lote_Bloquear @id_lote = @lote, @motivo = N'Cuarentena: verificación de cadena de custodia', @id_usuario = @demo;
EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote, @id_usuario = @demo, @motivo = N'Verificación conforme';
SET @lote = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @pVitC AND numero_lote = N'VTC-2405');
EXEC dbo.usp_Lote_Bloquear @id_lote = @lote, @motivo = N'Cuarentena: revisión de muestras por el laboratorio', @id_usuario = @demo;
-- PAR-2401 (vence en 40 días) y OME-2402 (vence en 25 días) aparecen en las alertas de vencimiento

/* ---------- 8. PROMOCIONES ---------- */
PRINT N'8. Promociones';
-- 1) Vigente: 10% en paracetamol
SET @d = DATEADD(DAY,-3,@hoy);
DECLARE @fin DATE = DATEADD(DAY,27,@hoy);
EXEC dbo.usp_Campana_Registrar @nombre = N'Temporada de resfríos', @tipo = N'Descuento', @fecha_inicio = @d, @fecha_fin = @fin, @id_usuario = @demo;
SET @camp1 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Temporada de resfríos');
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp1, @nombre = N'10% en paracetamol', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @demo;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp1);
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @demo;
EXEC dbo.usp_Campana_Activar @id_campana = @camp1, @id_usuario = @demo;
-- 2) Vigente: Bs 2 de descuento en alcohol en gel
EXEC dbo.usp_Campana_Registrar @nombre = N'Semana de la higiene', @tipo = N'Descuento', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @demo;
SET @camp2 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Semana de la higiene');
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp2, @nombre = N'Bs 2 menos en alcohol en gel', @tipo_descuento = N'Monto', @valor = 2, @id_usuario = @demo;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp2);
SET @j = CONCAT(N'[{"id_producto":',@pGel,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @demo;
EXEC dbo.usp_Campana_Activar @id_campana = @camp2, @id_usuario = @demo;
-- 3) Pendiente (empieza en 10 días): 15% en vitamina C
SET @d = DATEADD(DAY,10,@hoy);
EXEC dbo.usp_Campana_Registrar @nombre = N'Fin de año saludable', @tipo = N'Descuento', @fecha_inicio = @d, @fecha_fin = @fin, @id_usuario = @demo;
SET @camp3 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Fin de año saludable');
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp3, @nombre = N'15% en vitamina C', @tipo_descuento = N'Porcentaje', @valor = 15, @id_usuario = @demo;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp3);
SET @j = CONCAT(N'[{"id_producto":',@pVitC,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @demo;
-- 4) Finalizada: campaña de omeprazol que ya terminó
EXEC dbo.usp_Campana_Registrar @nombre = N'Cuida tu estómago', @tipo = N'Descuento', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @demo;
SET @camp4 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Cuida tu estómago');
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp4, @nombre = N'5% en omeprazol', @tipo_descuento = N'Porcentaje', @valor = 5, @id_usuario = @demo;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp4);
SET @j = CONCAT(N'[{"id_producto":',@pOme,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @demo;
EXEC dbo.usp_Campana_Activar @id_campana = @camp4, @id_usuario = @demo;
EXEC dbo.usp_Campana_Finalizar @id_campana = @camp4, @desactivar = 0, @motivo = NULL, @id_usuario = @demo;
-- 5) Desactivada: liquidación de jeringas cancelada
EXEC dbo.usp_Campana_Registrar @nombre = N'Liquidación de jeringas', @tipo = N'Descuento', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @demo;
SET @camp5 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Liquidación de jeringas');
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp5, @nombre = N'Bs 0.50 menos por jeringa', @tipo_descuento = N'Monto', @valor = 0.50, @id_usuario = @demo;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp5);
SET @j = CONCAT(N'[{"id_producto":',@pJer,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @demo;
EXEC dbo.usp_Campana_Finalizar @id_campana = @camp5, @desactivar = 1, @motivo = N'El proveedor subió el costo', @id_usuario = @demo;

/* ---------- 9. VENTAS: turno 1 de la cajera (Caja principal) ---------- */
PRINT N'9. Ventas';
EXEC dbo.usp_SesionCaja_Abrir @id_caja = @cajaPrincipal, @saldo_inicial = 200, @id_usuario = @cajera;
SET @ses1 = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @cajera AND estado = N'Abierta');
-- V1 contado en efectivo: paracetamol con promoción (FEFO: sale de PAR-2401) e ibuprofeno
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":4},{"id_producto":',@pIbu,N',"cantidad":2}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @detalle = @j;
SET @v1 = (SELECT MAX(id_venta) FROM dbo.Venta);
SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v1);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v1, @id_medio = @efectivo, @monto = @monto, @id_usuario = @cajera;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v1, @id_usuario = @cajera;
-- V2 contado por QR: amoxicilina (con receta) y omeprazol, a nombre de un cliente
SET @j = CONCAT(N'[{"id_producto":',@pAmox,N',"cantidad":1},{"id_producto":',@pOme,N',"cantidad":2}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @id_cliente = @cli2, @detalle = @j;
SET @v2 = (SELECT MAX(id_venta) FROM dbo.Venta);
SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v2);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v2, @id_medio = @qr, @monto = @monto, @referencia = N'QR-DEMO-0001', @id_usuario = @cajera;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v2, @id_usuario = @cajera;
-- V3 contado con pago mixto (efectivo + tarjeta): alcohol en gel con promoción y gasas
SET @j = CONCAT(N'[{"id_producto":',@pGel,N',"cantidad":2},{"id_producto":',@pGasa,N',"cantidad":3}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @detalle = @j;
SET @v3 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v3, @id_medio = @efectivo, @monto = 20, @id_usuario = @cajera;
SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v3) - 20;
EXEC dbo.usp_Cobro_Registrar @id_venta = @v3, @id_medio = @tarjeta, @monto = @monto, @referencia = N'POS-DEMO-0001', @id_usuario = @cajera;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v3, @id_usuario = @cajera;
-- V4 a crédito: la Clínica San Demo se lleva insumos, con un anticipo en efectivo
SET @j = CONCAT(N'[{"id_producto":',@pJer,N',"cantidad":100},{"id_producto":',@pGasa,N',"cantidad":20},{"id_producto":',@pAmox,N',"cantidad":5}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @id_cliente = @cli3, @detalle = @j;
SET @v4 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v4, @id_medio = @efectivo, @monto = 100, @id_usuario = @cajera;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v4, @id_usuario = @cajera, @a_credito = 1;
-- V5 a crédito: Juana Pérez (sin anticipo)
SET @j = CONCAT(N'[{"id_producto":',@pIbu,N',"cantidad":3},{"id_producto":',@pOme,N',"cantidad":1}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @id_cliente = @cli1, @detalle = @j;
SET @v5 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Venta_Confirmar @id_venta = @v5, @id_usuario = @cajera, @a_credito = 1;
-- V6 contado: se registra por error y la persona demo autoriza anularla (el stock vuelve)
SET @j = CONCAT(N'[{"id_producto":',@pJer,N',"cantidad":5}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajera, @id_sesion = @ses1, @detalle = @j;
SET @v6 = (SELECT MAX(id_venta) FROM dbo.Venta);
SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v6);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v6, @id_medio = @efectivo, @monto = @monto, @id_usuario = @cajera;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v6, @id_usuario = @cajera;
EXEC dbo.usp_Venta_Anular @id_venta = @v6, @motivo = N'Producto equivocado al registrar', @id_usuario = @cajera, @id_autoriza = @demo;
-- devolución de 1 paracetamol de la V1 (reutilizable): se reembolsa en efectivo desde la caja
SET @dv = (SELECT TOP 1 id_detalle FROM dbo.DetalleVenta WHERE id_venta = @v1 AND id_producto = @pPara ORDER BY id_detalle);
SET @j = CONCAT(N'[{"id_detalle_venta":',@dv,N',"cantidad":1,"estado_producto":"Reutilizable"}]');
EXEC dbo.usp_DevolucionVenta_Registrar @id_venta = @v1, @motivo = N'El cliente compró de más', @tipo_efecto = N'Reembolso', @detalle = @j, @id_usuario = @cajera, @id_sesion = @ses1;
-- cobro parcial del crédito de la clínica, en efectivo
SET @cxc = (SELECT id_cuenta FROM dbo.CuentaPorCobrar WHERE id_venta = @v4);
EXEC dbo.usp_CuentaPorCobrar_RegistrarCobro @id_cuenta = @cxc, @monto = 50, @id_medio = @efectivo, @id_sesion = @ses1, @id_usuario = @cajera;
-- gasto menor en efectivo y un movimiento manual de caja
EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Limpieza', @importe = 35, @fecha = @hoy, @respaldo = N'Recibo DEMO-R-01', @id_medio = @efectivo, @id_sesion = @ses1, @id_usuario = @cajera;
EXEC dbo.usp_MovimientoCaja_Registrar @id_sesion = @ses1, @tipo = N'Egreso', @monto = 10, @concepto = N'Compra de bolsas para despacho', @id_usuario = @cajera;
-- depósito del excedente al banco y cierre del turno sin diferencia
EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja @id_cuenta = @banco, @id_sesion = @ses1, @monto = 100, @referencia = N'DEP-DEMO-0001', @id_usuario = @cajera;
SET @monto = dbo.fn_SaldoEsperadoCaja(@ses1);
EXEC dbo.usp_SesionCaja_Cerrar @id_sesion = @ses1, @saldo_contado = @monto, @id_usuario = @cajera;

-- tres turnos cortos más en la Caja principal (uno cierra con un faltante explicado)
DECLARE @t INT = 1, @turnoUsuario INT, @ses INT;
WHILE @t <= 3
BEGIN
    SET @turnoUsuario = CASE @t WHEN 1 THEN @farmaceutico WHEN 2 THEN @cajera ELSE @demo END;
    EXEC dbo.usp_SesionCaja_Abrir @id_caja = @cajaPrincipal, @saldo_inicial = 100, @id_usuario = @turnoUsuario;
    SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @turnoUsuario AND estado = N'Abierta');
    SET @j = CASE @t WHEN 1 THEN CONCAT(N'[{"id_producto":',@pIbu,N',"cantidad":1},{"id_producto":',@pGasa,N',"cantidad":1}]')
                     WHEN 2 THEN CONCAT(N'[{"id_producto":',@pOme,N',"cantidad":1}]')
                     ELSE CONCAT(N'[{"id_producto":',@pAmox,N',"cantidad":2}]') END;
    EXEC dbo.usp_Venta_Registrar @id_usuario = @turnoUsuario, @id_sesion = @ses, @detalle = @j;
    SET @v = (SELECT MAX(id_venta) FROM dbo.Venta);
    SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v);
    IF @t = 3
        EXEC dbo.usp_Cobro_Registrar @id_venta = @v, @id_medio = @qr, @monto = @monto, @referencia = N'QR-DEMO-0002', @id_usuario = @turnoUsuario;
    ELSE
        EXEC dbo.usp_Cobro_Registrar @id_venta = @v, @id_medio = @efectivo, @monto = @monto, @id_usuario = @turnoUsuario;
    EXEC dbo.usp_Venta_Confirmar @id_venta = @v, @id_usuario = @turnoUsuario;
    SET @monto = dbo.fn_SaldoEsperadoCaja(@ses);
    IF @t = 2
    BEGIN
        SET @monto = @monto - 0.50;
        EXEC dbo.usp_SesionCaja_Cerrar @id_sesion = @ses, @saldo_contado = @monto, @explicacion = N'Faltante de 50 centavos por cambio entregado de más', @id_usuario = @turnoUsuario;
    END
    ELSE
        EXEC dbo.usp_SesionCaja_Cerrar @id_sesion = @ses, @saldo_contado = @monto, @id_usuario = @turnoUsuario;
    SET @t += 1;
END

/* ---------- 10. VENTAS: turno 2 del cajero (Caja mostrador, queda abierto) ---------- */
PRINT N'10. Turno abierto';
EXEC dbo.usp_SesionCaja_Abrir @id_caja = @cajaMostrador, @saldo_inicial = 150, @id_usuario = @cajero;
SET @ses2 = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @cajero AND estado = N'Abierta');
-- V7 contado en efectivo
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":2},{"id_producto":',@pJer,N',"cantidad":3}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajero, @id_sesion = @ses2, @detalle = @j;
SET @v7 = (SELECT MAX(id_venta) FROM dbo.Venta);
SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @v7);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v7, @id_medio = @efectivo, @monto = @monto, @id_usuario = @cajero;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v7, @id_usuario = @cajero;
-- V8 a crédito: Hogar de Ancianos, pago parcial por transferencia
SET @j = CONCAT(N'[{"id_producto":',@pPara,N',"cantidad":20},{"id_producto":',@pOme,N',"cantidad":10}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @cajero, @id_sesion = @ses2, @id_cliente = @cli5, @detalle = @j;
SET @v8 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v8, @id_medio = @transf, @monto = 50, @referencia = N'TRF-DEMO-0006', @id_usuario = @cajero;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v8, @id_usuario = @cajero, @a_credito = 1;
-- Juana Pérez paga su deuda completa en este turno
SET @cxc = (SELECT id_cuenta FROM dbo.CuentaPorCobrar WHERE id_venta = @v5);
SET @monto = (SELECT saldo FROM dbo.CuentaPorCobrar WHERE id_cuenta = @cxc);
EXEC dbo.usp_CuentaPorCobrar_RegistrarCobro @id_cuenta = @cxc, @monto = @monto, @id_medio = @efectivo, @id_sesion = @ses2, @id_usuario = @cajero;

/* ---------- 11. GASTOS (no efectivo) ---------- */
PRINT N'11. Gastos';
SET @d = DATEADD(DAY,-12,@hoy);
EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Alquiler', @importe = 1500, @fecha = @d, @respaldo = N'Contrato DEMO-ALQ, recibo 11', @id_medio = @transf, @id_usuario = @demo;
EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Servicios', @importe = 180, @fecha = @d, @respaldo = N'Factura luz DEMO-L-55', @id_medio = @qr, @id_usuario = @demo;
EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Internet y telefonía', @importe = 150, @fecha = @hoy, @respaldo = N'Factura DEMO-T-09', @id_medio = @transf, @id_usuario = @demo;
EXEC dbo.usp_Gasto_Registrar @tipo = N'CompraInterna', @clasificacion = N'Material de escritorio', @importe = 60, @fecha = @hoy, @respaldo = N'Nota DEMO-E-03', @id_proveedor = @prov4, @id_medio = @transf, @id_usuario = @demo;

/* ---------- 12. CONTABILIDAD: activo fijo, depreciación y pendientes ---------- */
PRINT N'12. Contabilidad';
EXEC dbo.usp_ActivoFijo_Registrar @descripcion = N'Termohigrómetro digital', @costo = 360, @fecha_adquisicion = @hoy, @vida_util_meses = 36, @id_detalle_compra = @dTermo, @id_usuario = @demo;
DECLARE @anio SMALLINT = YEAR(@hoy), @mes TINYINT = MONTH(@hoy);
EXEC dbo.usp_ActivoFijo_CalcularDepreciacion @anio = @anio, @mes = @mes, @id_usuario = @contadora;
EXEC dbo.usp_Asiento_GenerarPendientes @id_usuario = @contadora;
IF (SELECT SUM(debe) - SUM(haber) FROM dbo.DetalleAsiento) <> 0 THROW 51000, N'Los asientos de la demostración no cuadran.', 1;

/* ---------- 13. ADMINISTRACIÓN: parámetros ---------- */
PRINT N'13. Administración';
EXEC dbo.usp_Parametro_Modificar @clave = N'DIAS_CREDITO_DEFECTO', @valor = N'30', @id_usuario = @demo;
EXEC dbo.usp_Parametro_Modificar @clave = N'DIAS_ALERTA_VENCIMIENTO', @valor = N'60', @id_usuario = @demo;

COMMIT;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    SET @msg = CONCAT(N'FALLÓ la carga de datos de demostración (no se guardó nada): ', ERROR_MESSAGE(), N' [', ERROR_PROCEDURE(), N', línea ', ERROR_LINE(), N']');
    THROW 51000, @msg, 1;
END CATCH;

/* ---------- Resumen: registros por módulo ---------- */
SELECT N'DATOS DE DEMOSTRACIÓN CARGADOS' AS resultado;
SELECT m.modulo, m.registros FROM (VALUES
 (1,  N'Seguridad: usuarios',                    (SELECT COUNT(*) FROM dbo.Usuario)),
 (2,  N'Catálogo: categorías',                   (SELECT COUNT(*) FROM dbo.Categoria)),
 (3,  N'Catálogo: productos',                    (SELECT COUNT(*) FROM dbo.Producto)),
 (4,  N'Proveedores',                            (SELECT COUNT(*) FROM dbo.Proveedor)),
 (5,  N'Clientes',                               (SELECT COUNT(*) FROM dbo.Cliente)),
 (6,  N'Compras',                                (SELECT COUNT(*) FROM dbo.Compra)),
 (7,  N'Inventario: lotes',                      (SELECT COUNT(*) FROM dbo.Lote)),
 (8,  N'Inventario: movimientos',                (SELECT COUNT(*) FROM dbo.MovimientoInventario)),
 (9,  N'Ventas',                                 (SELECT COUNT(*) FROM dbo.Venta)),
 (10, N'Ventas: cuentas por cobrar',             (SELECT COUNT(*) FROM dbo.CuentaPorCobrar)),
 (11, N'Promociones: campañas',                  (SELECT COUNT(*) FROM dbo.Campana)),
 (12, N'Caja: sesiones',                         (SELECT COUNT(*) FROM dbo.SesionCaja)),
 (13, N'Caja: movimientos',                      (SELECT COUNT(*) FROM dbo.MovimientoCaja)),
 (14, N'Tesorería: movimientos bancarios',       (SELECT COUNT(*) FROM dbo.MovimientoBancario)),
 (15, N'Gastos',                                 (SELECT COUNT(*) FROM dbo.Gasto)),
 (16, N'Contabilidad: asientos',                 (SELECT COUNT(*) FROM dbo.Asiento)),
 (17, N'Administración: historial de actividad', (SELECT COUNT(*) FROM dbo.HistorialActividad))
) m(orden, modulo, registros) ORDER BY m.orden;
GO
SET NOEXEC OFF;
GO
