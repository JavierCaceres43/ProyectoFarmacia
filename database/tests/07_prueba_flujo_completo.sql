/* =====================================================================
   FARMACIA MAMAN - Script 07: prueba de punta a punta del modelo
   Ejecutar DESPUÉS de los scripts 01 a 06 y sobre una base recién creada.
   Recorre: seguridad, catálogo, compras con costos adicionales y recepción,
   FEFO, promociones, ventas (contado, crédito, devolución, anulación),
   caja, inventario, asientos, periodos y depreciación.
   Cada verificación falla con un THROW 51000 que dice qué regla no se cumplió.
   Al final, un SELECT resume el resultado. Si algo falla, el mensaje de error
   indica el paso. Los datos de prueba quedan en la base: use una copia.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
DECLARE @pasos INT = 0, @n INT, @hoy DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
DECLARE @efectivo INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Efectivo');
DECLARE @transf INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Transferencia bancaria');
DECLARE @qr INT = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'QR');
DECLARE @caja INT = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'Caja principal');
DECLARE @j NVARCHAR(MAX), @vend INT, @cat INT, @p1 INT, @p2 INT, @p3 INT, @prov INT, @cli INT;
DECLARE @c1 INT, @c2 INT, @costo INT, @rec INT, @ses INT, @camp INT, @promo INT;
DECLARE @l1 INT, @l2 INT, @v1 INT, @v2 INT, @v3 INT, @v4 INT, @cxc INT, @dv INT;
DECLARE @d1 INT, @d2 INT, @d3 INT, @c3 INT;
DECLARE @ini DATE = DATEADD(DAY,-1,@hoy), @fin DATE = DATEADD(DAY,30,@hoy), @d0 DATE = DATEADD(YEAR,-1,@hoy), @d9 DATE = EOMONTH(@hoy);
DECLARE @anio SMALLINT = YEAR(@hoy), @mes TINYINT = MONTH(@hoy), @a INT, @cta_caja INT, @cta_capital INT;

/* ---------- 1. SEGURIDAD ---------- */
PRINT N'1. Seguridad';
EXEC dbo.usp_Usuario_Registrar @nombre = N'Vendedora de prueba', @usuario = N'vendedora', @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'vendedora');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Usuario_Registrar N'Otra', N'vendedora', N'X', @rolPersonal, @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 1a: debía rechazar un usuario duplicado.', 1;
-- tres intentos fallidos bloquean la cuenta
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @vend, @exitoso = 0;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @vend, @exitoso = 0;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @vend, @exitoso = 0;
IF (SELECT bloqueado_hasta FROM dbo.Usuario WHERE id_usuario = @vend) IS NULL THROW 51000, N'FALLÓ 1b: tras 3 intentos fallidos la cuenta debía quedar bloqueada.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @vend, @exitoso = 1; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 1c: una cuenta bloqueada no debía poder ingresar.', 1;
EXEC dbo.usp_Usuario_Habilitar @id_usuario = @vend, @id_usuario_admin = @admin;
EXEC dbo.usp_Usuario_RegistrarIngreso @id_usuario = @vend, @exitoso = 1;
-- permisos: el personal de atención no puede crear productos
SET @n = 0; BEGIN TRY EXEC dbo.usp_Categoria_Registrar @nombre = N'No permitida', @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 1d: el personal de atención no debía gestionar productos.', 1;
-- no se puede deshabilitar a la única administradora
SET @n = 0; BEGIN TRY EXEC dbo.usp_Usuario_Deshabilitar @id_usuario = @admin, @id_usuario_admin = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 1e: no debía deshabilitar a la única administradora.', 1;
SET @pasos += 1;

/* ---------- 2. CATÁLOGO ---------- */
PRINT N'2. Catálogo';
EXEC dbo.usp_Categoria_Registrar @nombre = N'Medicamentos', @id_usuario = @admin;
SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Medicamentos');
EXEC dbo.usp_Producto_Registrar N'Paracetamol', N'Genérico', N'500 mg x 20', 0, 2.50, 1, 10, @cat, @admin;
EXEC dbo.usp_Producto_Registrar N'Jeringa descartable', N'MedPro', N'5 ml', 0, 1.00, 0, 20, @cat, @admin;
EXEC dbo.usp_Producto_Registrar N'Balanza digital', N'Cuadrante', N'Unidad', 0, 900, 0, 0, @cat, @admin;
SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Paracetamol');
SET @p2 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Jeringa descartable');
SET @p3 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Balanza digital');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Producto_Registrar N'Paracetamol', N'Genérico', N'500 mg x 20', 0, 2.5, 1, 10, @cat, @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 2a: debía rechazar un producto duplicado.', 1;
EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @p1, @tipo = N'Barras', @codigo = N'7770000000011', @id_usuario = @admin;
SET @n = 0; BEGIN TRY EXEC dbo.usp_CodigoProducto_Asociar @id_producto = @p2, @tipo = N'Barras', @codigo = N'7770000000011', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 2b: un código no puede estar en dos productos.', 1;
EXEC dbo.usp_Producto_GenerarQRInterno @id_producto = @p2, @id_usuario = @admin;
IF NOT EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE id_producto = @p2 AND tipo = N'QR interno') THROW 51000, N'FALLÓ 2c: no se generó el QR interno.', 1;
SET @pasos += 1;

/* ---------- 3. PROVEEDOR Y CLIENTE ---------- */
PRINT N'3. Proveedor y cliente';
EXEC dbo.usp_Proveedor_Registrar N'Droguería Central', N'1020304050', @admin;
SET @prov = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'1020304050');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Proveedor_Registrar N'Otra', N'1020304050', @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 3a: el NIT no puede repetirse.', 1;
EXEC dbo.usp_Cliente_Registrar @nombre = N'Cliente de prueba', @documento = N'9988776', @limite_credito = 200, @id_usuario = @admin;
SET @cli = (SELECT id_cliente FROM dbo.Cliente WHERE documento = N'9988776');
SET @pasos += 1;

/* ---------- 4. APERTURA DE CAJA ---------- */
PRINT N'4. Caja';
EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 100, @id_usuario = @vend;
SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
SET @n = 0; BEGIN TRY EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 50, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 4a: no debía abrir una caja que ya está abierta.', 1;
SET @pasos += 1;

/* ---------- 5. COMPRA 1 (crédito): costos adicionales, recepción y pago ---------- */
PRINT N'5. Compra 1';
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":100,"costo_unitario":1.20,"destino":"Mercaderia"},',
                N'{"id_producto":',@p2,N',"cantidad":50,"costo_unitario":0.50,"destino":"Mercaderia"},',
                N'{"id_producto":',@p3,N',"cantidad":1,"costo_unitario":600,"destino":"BienDurable"}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0001', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @admin;
SET @c1 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'F-0001');
IF (SELECT total FROM dbo.Compra WHERE id_compra = @c1) <> 745 OR (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @c1) <> 745
    THROW 51000, N'FALLÓ 5a: total o saldo de la compra 1 incorrectos (se esperaba 745).', 1;
EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Flete', @importe = 30, @fecha = @hoy, @id_usuario = @admin;
SET @costo = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c1);
SET @n = 0; BEGIN TRY EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Flete', @importe = 30, @fecha = @hoy, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5b: un costo adicional no puede registrarse dos veces.', 1;
EXEC dbo.usp_DistribucionCosto_Calcular @id_costo = @costo, @criterio = N'Valor', @id_usuario = @admin;
IF (SELECT SUM(monto_asignado) FROM dbo.DistribucionCosto WHERE id_costo = @costo) <> 30 THROW 51000, N'FALLÓ 5c: lo distribuido debe sumar el costo adicional.', 1;
IF (SELECT total FROM dbo.Compra WHERE id_compra = @c1) <> 775 OR (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @c1) <> 775
    THROW 51000, N'FALLÓ 5c2: el flete cobrado por el mismo proveedor debía subir el total y la deuda a 775.', 1;
IF ABS((SELECT costo_ajustado FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @p1) - 1.4483) > 0.0002 THROW 51000, N'FALLÓ 5d: costo ajustado del producto 1 incorrecto (se esperaba 1.4483).', 1;
SET @d1 = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @p1);
SET @d2 = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @p2);
SET @d3 = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @p3);
-- otros costos de traer la mercadería: una empresa de transporte la cobra aparte y la farmacia paga un viaje con su movilidad
DECLARE @trans INT, @cT INT, @cP INT;
EXEC dbo.usp_Proveedor_Registrar N'Transportes Andes', N'3040506070', @admin;
SET @trans = (SELECT id_proveedor FROM dbo.Proveedor WHERE nit = N'3040506070');
SET @n = 0; BEGIN TRY EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Encomienda', @importe = 20, @fecha = @hoy, @id_usuario = @admin, @cobrado_por = N'Tercero'; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5d2: un costo de un tercero debía indicar la empresa que lo cobra.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Viaje', @importe = 10, @fecha = @hoy, @id_usuario = @admin, @cobrado_por = N'Propio'; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5d3: un costo pagado por la farmacia debía indicar el medio de pago.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Otro flete', @importe = 5, @fecha = @hoy, @id_usuario = @admin, @cobrado_por = N'Proveedor', @id_proveedor = @trans; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5d4: un costo del mismo proveedor no debía indicar otra empresa.', 1;
EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Encomienda', @importe = 20, @fecha = @hoy, @id_usuario = @admin, @cobrado_por = N'Tercero', @id_proveedor = @trans;
SET @cT = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c1 AND cobrado_por = N'Tercero');
EXEC dbo.usp_CostoAdicional_Registrar @id_compra = @c1, @tipo = N'Viaje con movilidad propia', @importe = 10, @fecha = @hoy, @id_usuario = @admin, @cobrado_por = N'Propio', @id_medio = @transf, @respaldo = N'TR-VIAJE-1';
SET @cP = (SELECT id_costo FROM dbo.CostoAdicional WHERE id_compra = @c1 AND cobrado_por = N'Propio');
IF (SELECT total FROM dbo.Compra WHERE id_compra = @c1) <> 775 OR (SELECT saldo_por_pagar FROM dbo.CostoAdicional WHERE id_costo = @cT) <> 20
    THROW 51000, N'FALLÓ 5d5: el costo de un tercero es deuda aparte y no debía cambiar el total de la compra (775).', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'CostoTercero' AND id_origen = @cT) OR NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'CostoPropio' AND id_origen = @cP)
    THROW 51000, N'FALLÓ 5d6: los costos de terceros y propios debían contabilizarse solos.', 1;
-- no se puede recibir la mercadería con costos sin repartir
SET @j = CONCAT(N'[{"id_detalle_compra":',@d1,N',"cant_recibida":100,"numero_lote":"L-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,400,@hoy),23),N'"}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Recepcion_Registrar @id_compra = @c1, @fecha = @hoy, @detalle = @j, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5d7: no debía recibir mientras haya costos sin repartir.', 1;
EXEC dbo.usp_DistribucionCosto_Calcular @id_costo = @cT, @criterio = N'Valor', @id_usuario = @admin;
EXEC dbo.usp_DistribucionCosto_Calcular @id_costo = @cP, @criterio = N'Valor', @id_usuario = @admin;
-- todo lo que cuesta traer el producto se suma a su costo: 1.20 + (30 + 20 + 10) * 120/145 / 100 = 1.6966
IF ABS((SELECT costo_ajustado FROM dbo.DetalleCompra WHERE id_compra = @c1 AND id_producto = @p1) - 1.6966) > 0.0002
    THROW 51000, N'FALLÓ 5d8: el costo del producto 1 debía incluir los tres costos adicionales (1.6966).', 1;
-- recepción: un producto con lote exige número y vencimiento
SET @j = CONCAT(N'[{"id_detalle_compra":',@d1,N',"cant_recibida":100}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Recepcion_Registrar @id_compra = @c1, @fecha = @hoy, @detalle = @j, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5e: un producto con control de lote debía exigir número de lote y vencimiento.', 1;
SET @j = CONCAT(N'[{"id_detalle_compra":',@d1,N',"cant_recibida":100,"numero_lote":"L-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,400,@hoy),23),N'"},',
                N'{"id_detalle_compra":',@d2,N',"cant_recibida":50,"cant_danada":2},',
                N'{"id_detalle_compra":',@d3,N',"cant_recibida":1}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c1, @fecha = @hoy, @detalle = @j, @id_usuario = @admin;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c1);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @admin;
IF (SELECT COALESCE(SUM(cantidad),0) FROM dbo.Lote WHERE id_producto = @p1) <> 100 THROW 51000, N'FALLÓ 5f: el stock del producto 1 debía ser 100.', 1;
IF ABS((SELECT precio_costo FROM dbo.Producto WHERE id_producto = @p1) - 1.6966) > 0.0002 THROW 51000, N'FALLÓ 5f2: el costo del producto debía quedar en 1.6966 (con 4 decimales).', 1;
CREATE TABLE #sp(id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_costo DECIMAL(12,4), precio_venta DECIMAL(12,2), recargo_sobre_costo_porc DECIMAL(8,2), margen_real_porc DECIMAL(8,2), precio_sugerido DECIMAL(12,2), cubre_costo BIT, sin_costo BIT);
INSERT #sp EXEC dbo.usp_Producto_SugerirPrecios @margen_porc = 20, @id_usuario_consulta = @admin;
IF (SELECT precio_sugerido FROM #sp WHERE id_producto = @p1) <> 2.04 THROW 51000, N'FALLÓ 5f3: el precio sugerido del producto 1 con 20% de margen debía ser 2.04.', 1;
IF (SELECT COALESCE(SUM(cantidad),0) FROM dbo.Lote WHERE id_producto = @p2) <> 48 THROW 51000, N'FALLÓ 5g: el stock del producto 2 debía ser 48 (50 menos 2 dañadas).', 1;
IF EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @p3) THROW 51000, N'FALLÓ 5h: un bien durable no debe crear stock.', 1;
IF (SELECT estado FROM dbo.Compra WHERE id_compra = @c1) <> N'Recibida' THROW 51000, N'FALLÓ 5i: la compra debía quedar Recibida.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Compra' AND id_origen = @c1) THROW 51000, N'FALLÓ 5i2: la compra totalmente recibida debía contabilizarse sola.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5j: una recepción no puede confirmarse dos veces.', 1;
-- pago parcial por transferencia (exige referencia)
SET @n = 0; BEGIN TRY EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c1, @monto = 100, @fecha = @hoy, @id_medio = @transf, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5k: la transferencia debía exigir referencia.', 1;
EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c1, @monto = 100, @fecha = @hoy, @id_medio = @transf, @referencia = N'TR-0001', @id_usuario = @admin;
SET @n = 0; BEGIN TRY EXEC dbo.usp_PagoProveedor_Registrar @id_compra = @c1, @monto = 99999, @fecha = @hoy, @id_medio = @transf, @referencia = N'TR-X', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5l: no debía pagar más que el saldo.', 1;
IF (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @c1) <> 675 THROW 51000, N'FALLÓ 5m: el saldo debía quedar en 675 (775 con el flete menos 100 pagados).', 1;
-- la deuda con el transportista se paga aparte
SET @n = 0; BEGIN TRY EXEC dbo.usp_PagoCostoAdicional_Registrar @id_costo = @cT, @monto = 25, @fecha = @hoy, @id_medio = @transf, @referencia = N'TR-FLETE', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 5m2: no debía pagar más de lo que se debe al transportista.', 1;
EXEC dbo.usp_PagoCostoAdicional_Registrar @id_costo = @cT, @monto = 20, @fecha = @hoy, @id_medio = @transf, @referencia = N'TR-FLETE', @id_usuario = @admin;
IF (SELECT saldo_por_pagar FROM dbo.CostoAdicional WHERE id_costo = @cT) <> 0 THROW 51000, N'FALLÓ 5m3: la deuda con el transportista debía quedar en cero.', 1;
SET @pasos += 1;

/* ---------- 6. COMPRA 2 (contado, con pago automático) ---------- */
PRINT N'6. Compra 2';
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":20,"costo_unitario":1.30}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0002', @condicion_pago = N'Contado', @detalle = @j,
     @id_usuario = @admin, @id_medio_pago = @transf, @referencia_pago = N'TR-0002';
SET @c2 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'F-0002');
IF (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @c2) <> 0 THROW 51000, N'FALLÓ 6a: una compra al contado con medio de pago debía quedar pagada.', 1;
SET @d1 = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c2);
SET @j = CONCAT(N'[{"id_detalle_compra":',@d1,N',"cant_recibida":20,"numero_lote":"L-002","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,45,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c2, @fecha = @hoy, @detalle = @j, @id_usuario = @admin;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c2);
EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @admin;
SET @l1 = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @p1 AND numero_lote = N'L-001');
SET @l2 = (SELECT id_lote FROM dbo.Lote WHERE id_producto = @p1 AND numero_lote = N'L-002');
IF (SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @p1) <> 120 THROW 51000, N'FALLÓ 6b: el stock del producto 1 debía ser 120.', 1;
SET @pasos += 1;

-- compra al contado: exige el medio de pago y no puede quedar con deuda; a crédito no lleva pago inmediato
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":1,"costo_unitario":1.30}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0004', @condicion_pago = N'Contado', @detalle = @j, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 6c: una compra al contado sin medio de pago debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0005', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @admin, @id_medio_pago = @transf, @referencia_pago = N'TR-X'; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 6d: una compra a crédito con medio de pago debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0006', @condicion_pago = N'Contado', @detalle = @j, @id_usuario = @admin, @id_medio_pago = @efectivo; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 6e: el pago en efectivo sin caja debía rechazar la compra.', 1;
IF EXISTS (SELECT 1 FROM dbo.Compra WHERE documento_ref IN (N'F-0004',N'F-0005',N'F-0006')) THROW 51000, N'FALLÓ 6f: una compra rechazada no debía quedar registrada a medias.', 1;

/* ---------- 7. PROMOCIÓN ---------- */
PRINT N'7. Promoción';
EXEC dbo.usp_Campana_Registrar @nombre = N'Campaña de prueba', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Campaña de prueba');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Exagerada', @tipo_descuento = N'Porcentaje', @valor = 90, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 7a: un porcentaje sobre el máximo autorizado debía rechazarse.', 1;
EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'10% en paracetamol', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE id_campana = @camp);
SET @n = 0; BEGIN TRY EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 7b: no debía activar una campaña sin productos asociados.', 1;
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"excluido":false}]');
EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
IF (SELECT estado FROM dbo.Campana WHERE id_campana = @camp) <> N'Vigente' THROW 51000, N'FALLÓ 7c: la campaña debía quedar Vigente.', 1;
SET @pasos += 1;

/* ---------- 8. VENTAS ---------- */
PRINT N'8. Ventas';
-- Venta 1 (contado): 3 de paracetamol (FEFO: sale del lote que vence antes) y 2 jeringas
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":3},{"id_producto":',@p2,N',"cantidad":2}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
SET @v1 = (SELECT MAX(id_venta) FROM dbo.Venta);
IF (SELECT total FROM dbo.Venta WHERE id_venta = @v1) <> 8.75 THROW 51000, N'FALLÓ 8a: total de la venta 1 incorrecto (se esperaba 8.75 = 7.50 - 0.75 de promoción + 2.00).', 1;
IF (SELECT descuento_total FROM dbo.Venta WHERE id_venta = @v1) <> 0.75 THROW 51000, N'FALLÓ 8b: el descuento por promoción debía ser 0.75.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.DetalleVenta WHERE id_venta = @v1 AND id_producto = @p1 AND id_lote = @l2) THROW 51000, N'FALLÓ 8c: FEFO: debía salir del lote que vence primero (L-002).', 1;
-- no se puede confirmar sin cobrar
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Confirmar @id_venta = @v1, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 8d: no debía confirmar una venta sin cobrar.', 1;
EXEC dbo.usp_Cobro_Registrar @id_venta = @v1, @id_medio = @efectivo, @monto = 8.75, @id_usuario = @vend;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v1, @id_usuario = @vend;
IF (SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @p1) <> 117 OR (SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @p2) <> 46
    THROW 51000, N'FALLÓ 8e: la venta debía descontar el stock (117 y 46).', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Venta' AND id_origen = @v1)
    THROW 51000, N'FALLÓ 8n: la venta confirmada por la vendedora debía generar su asiento sola, sin que ella tenga permisos contables.', 1;
IF (SELECT SUM(cantidad_reservada) FROM dbo.Lote) <> 0 THROW 51000, N'FALLÓ 8t: al confirmar, la venta debía consumir su reserva y no dejar unidades apartadas.', 1;
-- Venta 2 (crédito): 20 unidades cruzan dos lotes (17 de L-002 y 3 de L-001)
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":20}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @id_cliente = @cli, @detalle = @j;
SET @v2 = (SELECT MAX(id_venta) FROM dbo.Venta);
IF (SELECT COUNT(*) FROM dbo.DetalleVenta WHERE id_venta = @v2) <> 2 OR (SELECT total FROM dbo.Venta WHERE id_venta = @v2) <> 45
    THROW 51000, N'FALLÓ 8f: la venta 2 debía repartirse en 2 lotes y totalizar 45.', 1;
EXEC dbo.usp_Cobro_Registrar @id_venta = @v2, @id_medio = @qr, @monto = 5, @referencia = N'QR-001', @id_usuario = @vend;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v2, @id_usuario = @vend, @a_credito = 1;
SET @cxc = (SELECT id_cuenta FROM dbo.CuentaPorCobrar WHERE id_venta = @v2);
IF (SELECT saldo FROM dbo.CuentaPorCobrar WHERE id_cuenta = @cxc) <> 40 THROW 51000, N'FALLÓ 8g: la cuenta por cobrar debía ser 40.', 1;
IF (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Agotado' THROW 51000, N'FALLÓ 8h: el lote L-002 debía quedar Agotado.', 1;
-- Venta 3: supera el límite de crédito del cliente
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":85}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @id_cliente = @cli, @detalle = @j;
SET @v3 = (SELECT MAX(id_venta) FROM dbo.Venta);
-- reserva: las 85 unidades quedan apartadas y otra venta pendiente no puede tomar las mismas existencias
IF (SELECT SUM(cantidad_reservada) FROM dbo.Lote WHERE id_producto = @p1) <> 85 THROW 51000, N'FALLÓ 8p: la venta pendiente debía reservar 85 unidades.', 1;
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":20}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 8q: una segunda venta pendiente no debía poder reservar las mismas existencias (error 50002).', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Inventario_Ajustar @id_lote = @l1, @tipo = N'AjusteSalida', @cantidad = 50, @motivo = N'Prueba de reserva', @id_usuario = @vend, @id_aprobador = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 8r: las unidades reservadas no se podían sacar por un ajuste (error 50002).', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Confirmar @id_venta = @v3, @id_usuario = @vend, @a_credito = 1; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50004 THROW 51000, N'FALLÓ 8i: debía rechazar la venta por superar el límite de crédito (error 50004).', 1;
EXEC dbo.usp_Venta_CancelarPendiente @id_venta = @v3, @id_usuario = @vend;
IF (SELECT estado FROM dbo.Venta WHERE id_venta = @v3) <> N'Anulada' THROW 51000, N'FALLÓ 8j: la venta pendiente debía cancelarse.', 1;
IF (SELECT SUM(cantidad_reservada) FROM dbo.Lote WHERE id_producto = @p1) <> 0 THROW 51000, N'FALLÓ 8s: cancelar la venta pendiente debía liberar su reserva.', 1;
-- stock insuficiente
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":5000}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 8k: debía rechazar una venta sin stock suficiente (error 50002).', 1;
-- descuento manual sobre el límite: el personal no puede, la administradora sí autoriza
SET @j = CONCAT(N'[{"id_producto":',@p2,N',"cantidad":1,"descuento_manual":0.80}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 8l: un descuento manual sobre el límite debía exigir autorización.', 1;
-- cobro del crédito en efectivo
EXEC dbo.usp_CuentaPorCobrar_RegistrarCobro @id_cuenta = @cxc, @monto = 40, @id_medio = @efectivo, @id_sesion = @ses, @id_usuario = @vend;
IF (SELECT estado FROM dbo.CuentaPorCobrar WHERE id_cuenta = @cxc) <> N'Pagada' THROW 51000, N'FALLÓ 8m: la cuenta por cobrar debía quedar Pagada.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'CobroCredito') THROW 51000, N'FALLÓ 8o: el cobro de crédito debía contabilizarse solo.', 1;
SET @pasos += 1;

/* ---------- 9. DEVOLUCIÓN Y ANULACIÓN ---------- */
PRINT N'9. Devolución y anulación';
SET @dv = (SELECT id_detalle FROM dbo.DetalleVenta WHERE id_venta = @v1 AND id_producto = @p1);
SET @j = CONCAT(N'[{"id_detalle_venta":',@dv,N',"cantidad":1,"estado_producto":"Reutilizable"}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_DevolucionVenta_Registrar @id_venta = @v1, @motivo = N'Prueba', @tipo_efecto = N'Reembolso', @detalle = @j, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9a: un reembolso en efectivo sin caja indicada debía rechazarse.', 1;
EXEC dbo.usp_DevolucionVenta_Registrar @id_venta = @v1, @motivo = N'Cliente no lo necesita', @tipo_efecto = N'Reembolso', @detalle = @j, @id_usuario = @vend, @id_sesion = @ses;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l2) <> 1 THROW 51000, N'FALLÓ 9b: la unidad reutilizable debía volver a su lote.', 1;
SET @j = CONCAT(N'[{"id_detalle_venta":',@dv,N',"cantidad":5,"estado_producto":"Reutilizable"}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_DevolucionVenta_Registrar @id_venta = @v1, @motivo = N'Exceso', @tipo_efecto = N'Cambio', @detalle = @j, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9c: no debía devolver más de lo vendido.', 1;
-- venta 4 y su anulación
SET @j = CONCAT(N'[{"id_producto":',@p2,N',"cantidad":1}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
SET @v4 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v4, @id_medio = @efectivo, @monto = 1, @id_usuario = @vend;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v4, @id_usuario = @vend;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Anular @id_venta = @v4, @motivo = N'Error', @id_usuario = @vend, @id_autoriza = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 9d: la anulación sin autorización debía rechazarse.', 1;
EXEC dbo.usp_Venta_Anular @id_venta = @v4, @motivo = N'Error de digitación', @id_usuario = @vend, @id_autoriza = @admin;
IF (SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @p2) <> 46 THROW 51000, N'FALLÓ 9e: la anulación debía devolver el stock (46).', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Anular @id_venta = @v1, @motivo = N'Intento', @id_usuario = @vend, @id_autoriza = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9f: no debía anular una venta que tiene devoluciones.', 1;
IF (SELECT estado FROM dbo.Asiento WHERE tipo_origen = N'Venta' AND id_origen = @v4) <> N'Revertido'
   OR NOT EXISTS (SELECT 1 FROM dbo.Asiento r JOIN dbo.Asiento o ON o.id_asiento = r.id_asiento_revierte WHERE r.tipo_origen = N'Reversion' AND o.tipo_origen = N'Venta' AND o.id_origen = @v4)
    THROW 51000, N'FALLÓ 9g: al anular una venta contabilizada su asiento debía revertirse.', 1;
-- la contabilización automática no bloquea la venta: sin modelo activo la venta se confirma y queda pendiente de asiento
DECLARE @mod INT = (SELECT id_modelo FROM dbo.ModeloContable WHERE tipo_operacion = N'Venta' AND estado = N'Activo'), @v5 INT;
UPDATE dbo.ModeloContable SET estado = N'Inactivo' WHERE id_modelo = @mod;
SET @j = CONCAT(N'[{"id_producto":',@p2,N',"cantidad":1}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
SET @v5 = (SELECT MAX(id_venta) FROM dbo.Venta);
EXEC dbo.usp_Cobro_Registrar @id_venta = @v5, @id_medio = @efectivo, @monto = 1, @id_usuario = @vend;
EXEC dbo.usp_Venta_Confirmar @id_venta = @v5, @id_usuario = @vend;
UPDATE dbo.ModeloContable SET estado = N'Activo' WHERE id_modelo = @mod;
IF (SELECT estado FROM dbo.Venta WHERE id_venta = @v5) <> N'Confirmada' THROW 51000, N'FALLÓ 9h: un fallo contable no debía impedir confirmar la venta.', 1;
IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Venta' AND id_origen = @v5) THROW 51000, N'FALLÓ 9i: sin modelo activo no debía generarse el asiento.', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE accion = N'Asiento pendiente de contabilizar' AND referencia LIKE N'Venta ' + CAST(@v5 AS NVARCHAR(10)) + N':%')
    THROW 51000, N'FALLÓ 9j: el fallo de contabilización debía quedar anotado en el historial.', 1;
-- una venta con cobros no pierde su reserva por el tiempo; para cancelarla hay que revertir primero el cobro
DECLARE @v6 INT, @v7 INT, @cob INT;
SET @j = CONCAT(N'[{"id_producto":',@p2,N',"cantidad":2}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
SET @v6 = (SELECT MAX(id_venta) FROM dbo.Venta);
IF (SELECT SUM(cantidad_reservada) FROM dbo.Lote WHERE id_producto = @p2) <> 2 THROW 51000, N'FALLÓ 9k: la venta pendiente debía reservar 2 unidades.', 1;
EXEC dbo.usp_Cobro_Registrar @id_venta = @v6, @id_medio = @efectivo, @monto = 2, @id_usuario = @vend;
UPDATE dbo.Venta SET fecha = DATEADD(MINUTE,-60,SYSDATETIME()) WHERE id_venta = @v6;
EXEC dbo.usp_Venta_LiberarReservasVencidas @devolver = 0;
IF (SELECT estado FROM dbo.Venta WHERE id_venta = @v6) <> N'Pendiente' THROW 51000, N'FALLÓ 9l: una venta con cobros no debía perder su reserva por el tiempo.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_CancelarPendiente @id_venta = @v6, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9m: una venta con cobros no debía poder cancelarse sin revertirlos.', 1;
SET @cob = (SELECT id_cobro FROM dbo.Cobro WHERE id_venta = @v6);
SET @n = 0; BEGIN TRY EXEC dbo.usp_Cobro_Revertir @id_cobro = @cob, @motivo = N'', @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9n: revertir un cobro exige motivo.', 1;
EXEC dbo.usp_Cobro_Revertir @id_cobro = @cob, @motivo = N'El cliente no completó la compra', @id_usuario = @vend;
EXEC dbo.usp_Venta_CancelarPendiente @id_venta = @v6, @id_usuario = @vend;
IF (SELECT SUM(cantidad_reservada) FROM dbo.Lote WHERE id_producto = @p2) <> 0 OR EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @v6)
    THROW 51000, N'FALLÓ 9o: tras revertir el cobro y cancelar, no debía quedar reserva ni cobro.', 1;
-- sin cobros, la reserva vencida se libera sola
SET @j = CONCAT(N'[{"id_producto":',@p2,N',"cantidad":3}]');
EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
SET @v7 = (SELECT MAX(id_venta) FROM dbo.Venta);
UPDATE dbo.Venta SET fecha = DATEADD(MINUTE,-60,SYSDATETIME()) WHERE id_venta = @v7;
EXEC dbo.usp_Venta_LiberarReservasVencidas @devolver = 0;
IF (SELECT estado FROM dbo.Venta WHERE id_venta = @v7) <> N'Anulada' OR (SELECT motivo_anulacion FROM dbo.Venta WHERE id_venta = @v7) NOT LIKE N'Reserva vencida%'
   OR (SELECT SUM(cantidad_reservada) FROM dbo.Lote WHERE id_producto = @p2) <> 0
    THROW 51000, N'FALLÓ 9p: una venta pendiente sin cobros y fuera de plazo debía liberar su reserva.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Confirmar @id_venta = @v7, @id_usuario = @vend, @a_credito = 0; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 9q: una venta cuya reserva venció no debía poder confirmarse.', 1;
SET @pasos += 1;

/* ---------- 10. CIERRE DE CAJA ---------- */
PRINT N'10. Cierre de caja';
-- esperado: 100 inicial + 8.75 venta 1 + 40 cobro de crédito - 2.25 reembolso + 1.00 venta 5 (la venta anulada no cuenta) = 147.50
IF dbo.fn_SaldoEsperadoCaja(@ses) <> 147.50 THROW 51000, N'FALLÓ 10a: el saldo esperado de caja debía ser 147.50.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_SesionCaja_Cerrar @id_sesion = @ses, @saldo_contado = 140, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 10b: una diferencia de caja sin explicación debía rechazarse.', 1;
EXEC dbo.usp_SesionCaja_Cerrar @id_sesion = @ses, @saldo_contado = 147.50, @id_usuario = @vend;
IF (SELECT estado FROM dbo.SesionCaja WHERE id_sesion = @ses) <> N'Cerrada' OR (SELECT diferencia FROM dbo.SesionCaja WHERE id_sesion = @ses) <> 0
    THROW 51000, N'FALLÓ 10c: la caja debía cerrar sin diferencia.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Venta_Anular @id_venta = @v2, @motivo = N'Tarde', @id_usuario = @vend, @id_autoriza = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 10d: no debía anular una venta de una caja cerrada.', 1;
SET @pasos += 1;

/* ---------- 11. GASTO E INVENTARIO ---------- */
PRINT N'11. Gasto e inventario';
EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Servicios', @importe = 80, @fecha = @hoy, @respaldo = N'Factura 123', @id_medio = @qr, @id_usuario = @admin;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Gasto_Registrar @tipo = N'Operativo', @clasificacion = N'Limpieza', @importe = 20, @fecha = @hoy, @respaldo = N'Recibo 9', @id_medio = @efectivo, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 11a: un gasto en efectivo sin caja abierta debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Inventario_Ajustar @id_lote = @l1, @tipo = N'AjusteSalida', @cantidad = 2, @motivo = N'Merma de prueba', @id_usuario = @vend, @id_aprobador = NULL; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11b: un ajuste sin aprobación debía rechazarse.', 1;
EXEC dbo.usp_Inventario_Ajustar @id_lote = @l1, @tipo = N'AjusteSalida', @cantidad = 2, @motivo = N'Merma de prueba', @id_usuario = @vend, @id_aprobador = @admin;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l1) <> 95 THROW 51000, N'FALLÓ 11c: el lote L-001 debía quedar en 95 (100 - 3 de la venta 2 - 2 de ajuste).', 1;
CREATE TABLE #al(id_producto INT, nombre NVARCHAR(150), presentacion NVARCHAR(100), id_lote INT, numero_lote NVARCHAR(50), fecha_vencimiento DATE, cantidad INT, dias_restantes INT, situacion NVARCHAR(12));
INSERT #al EXEC dbo.usp_Inventario_AlertasVencimiento @id_usuario_consulta = @admin;
IF NOT EXISTS (SELECT 1 FROM #al WHERE numero_lote = N'L-002')
    THROW 51000, N'FALLÓ 11d: el lote L-002 (vence en 45 días) debía aparecer en las alertas.', 1;
SET @pasos += 1;

/* ---------- 11E. REGLAS POR ESTADO DEL LOTE ---------- */
PRINT N'11e. Estados del lote';
-- Bloqueado: no se vende, pero sí se puede retirar; solo recibe reversiones de ventas
EXEC dbo.usp_Lote_Bloquear @id_lote = @l1, @motivo = N'Prueba de estados', @id_usuario = @admin;
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l1, @tipo = N'Salida', @cantidad = 1, @motivo = N'Venta de prueba', @tipo_origen = N'Venta', @id_origen = 0, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 11e-1: un lote bloqueado no debía venderse (error 50002).', 1;
EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l1, @tipo = N'Salida', @cantidad = 1, @motivo = N'Devolución a proveedor de prueba', @tipo_origen = N'DevProveedor', @id_origen = 0, @id_usuario = @admin;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l1) <> 94 OR (SELECT estado FROM dbo.Lote WHERE id_lote = @l1) <> N'Bloqueado'
    THROW 51000, N'FALLÓ 11e-2: un lote bloqueado debía permitir retirar mercadería y seguir bloqueado.', 1;
EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l1, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Reversión de prueba', @tipo_origen = N'Venta', @id_origen = 0, @id_usuario = @admin;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l1) <> 95 OR (SELECT estado FROM dbo.Lote WHERE id_lote = @l1) <> N'Bloqueado'
    THROW 51000, N'FALLÓ 11e-3: la reversión de una venta debía sumar al lote bloqueado sin desbloquearlo.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l1, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Recepción de prueba', @tipo_origen = N'Recepcion', @id_origen = 0, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 11e-4: una entrada ordinaria en un lote bloqueado debía rechazarse.', 1;
-- recibir mercadería con el número de un lote bloqueado también se rechaza
SET @j = CONCAT(N'[{"id_producto":',@p1,N',"cantidad":5,"costo_unitario":1.30}]');
EXEC dbo.usp_Compra_Registrar @id_proveedor = @prov, @fecha = @hoy, @documento_ref = N'F-0003', @condicion_pago = N'Credito', @detalle = @j, @id_usuario = @admin;
SET @c3 = (SELECT id_compra FROM dbo.Compra WHERE documento_ref = N'F-0003');
SET @d1 = (SELECT id_detalle FROM dbo.DetalleCompra WHERE id_compra = @c3);
SET @j = CONCAT(N'[{"id_detalle_compra":',@d1,N',"cant_recibida":5,"numero_lote":"L-001","fecha_vencimiento":"',CONVERT(NVARCHAR(10),DATEADD(DAY,400,@hoy),23),N'"}]');
EXEC dbo.usp_Recepcion_Registrar @id_compra = @c3, @fecha = @hoy, @detalle = @j, @id_usuario = @admin;
SET @rec = (SELECT id_recepcion FROM dbo.Recepcion WHERE id_compra = @c3);
SET @n = 0; BEGIN TRY EXEC dbo.usp_Recepcion_Confirmar @id_recepcion = @rec, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 11e-5: no debía recibir mercadería sobre un lote bloqueado.', 1;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l1) <> 95 THROW 51000, N'FALLÓ 11e-6: la recepción rechazada no debía cambiar el stock.', 1;
EXEC dbo.usp_Lote_Desbloquear @id_lote = @l1, @motivo = N'Prueba de estados', @id_usuario = @admin;
IF (SELECT estado FROM dbo.Lote WHERE id_lote = @l1) <> N'Disponible' THROW 51000, N'FALLÓ 11e-7: el lote debía volver a Disponible.', 1;
-- Vencido: aunque el proceso programado no haya corrido, un lote con la fecha pasada se trata como vencido
UPDATE dbo.Lote SET fecha_vencimiento = DATEADD(DAY,-1,@hoy) WHERE id_lote = @l2;      -- L-002 (1 unidad, aún marcado Disponible)
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l2, @tipo = N'Salida', @cantidad = 1, @motivo = N'Venta de prueba', @tipo_origen = N'Venta', @id_origen = 0, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 OR (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Vencido' THROW 51000, N'FALLÓ 11e-8: un lote con fecha pasada debía tratarse como vencido y no venderse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l2, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Recepción de prueba', @tipo_origen = N'Recepcion', @id_origen = 0, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 11e-9: una entrada ordinaria no debía poder dar entrada a un lote vencido.', 1;
EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l2, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Devolución de cliente de prueba', @tipo_origen = N'DevVenta', @id_origen = 0, @id_usuario = @admin;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l2) <> 2 OR (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Vencido'
    THROW 51000, N'FALLÓ 11e-10: una devolución de cliente debía sumar al lote vencido sin reactivarlo.', 1;
EXEC dbo.usp_Inventario_Ajustar @id_lote = @l2, @tipo = N'AjusteSalida', @cantidad = 2, @motivo = N'Baja de producto vencido', @id_usuario = @vend, @id_aprobador = @admin;
IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l2) <> 0 OR (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Vencido'
    THROW 51000, N'FALLÓ 11e-11: la baja de un lote vencido debía permitirse y dejarlo Vencido.', 1;
-- la única vía para recuperarlo: corregir la fecha, con autorización
SET @n = 0; BEGIN TRY EXEC dbo.usp_Lote_CorregirVencimiento @id_lote = @l2, @nueva_fecha = @fin, @motivo = N'Error de digitación', @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11e-12: corregir un vencimiento sin ser quien aprueba debía rechazarse.', 1;
EXEC dbo.usp_Lote_CorregirVencimiento @id_lote = @l2, @nueva_fecha = @fin, @motivo = N'Error de digitación', @id_usuario = @admin;
IF (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Agotado' THROW 51000, N'FALLÓ 11e-13: al corregir la fecha, el lote sin unidades debía quedar Agotado.', 1;
-- Agotado: no admite salidas; una entrada válida lo reactiva
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l2, @tipo = N'Salida', @cantidad = 1, @motivo = N'Venta de prueba', @tipo_origen = N'Venta', @id_origen = 0, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50002 THROW 51000, N'FALLÓ 11e-14: un lote agotado no debía admitir salidas.', 1;
EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l2, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Devolución de cliente de prueba', @tipo_origen = N'DevVenta', @id_origen = 0, @id_usuario = @admin;
IF (SELECT estado FROM dbo.Lote WHERE id_lote = @l2) <> N'Disponible' OR (SELECT cantidad FROM dbo.Lote WHERE id_lote = @l2) <> 1
    THROW 51000, N'FALLÓ 11e-15: una entrada válida debía reactivar el lote agotado.', 1;
-- un ajuste sin aprobador se rechaza incluso llamando directo al procedimiento interno
SET @n = 0; BEGIN TRY EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @l1, @tipo = N'AjusteSalida', @cantidad = 1, @motivo = N'Sin aprobación', @tipo_origen = N'Ajuste', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11e-16: un ajuste sin aprobación debía rechazarse.', 1;
SET @pasos += 1;

/* ---------- 11F. PERMISOS ---------- */
PRINT N'11f. Permisos';
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_Consultar @id_usuario_consulta = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-1: consultar asientos sin permiso contable debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Compra_Consultar @id_usuario_consulta = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-2: consultar compras (costos) sin permiso debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Usuario_Listar @id_usuario_consulta = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-3: listar usuarios sin permiso debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Producto_GenerarQRInterno @id_producto = @p1, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-4: generar un código sin permiso de catálogo debía rechazarse.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_Generar @tipo_origen = N'Venta', @id_origen = @v1, @id_usuario = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-5: la contabilización manual exige permiso contable (la automática no).', 1;
EXEC dbo.usp_Producto_Buscar @texto = N'Para', @id_usuario_consulta = @vend;            -- la vendedora sí consulta productos
EXEC dbo.usp_SesionCaja_Consultar @id_usuario_consulta = @vend;                          -- y ve sus propias sesiones de caja
SET @n = 0; BEGIN TRY EXEC dbo.usp_Usuario_CambiarContrasena @id_usuario = @admin, @nueva_hash = N'HASH_AJENO', @id_usuario_actor = @vend; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50003 THROW 51000, N'FALLÓ 11f-6: nadie sin permiso puede cambiar la contraseña de otra persona.', 1;
EXEC dbo.usp_Usuario_CambiarContrasena @id_usuario = @vend, @nueva_hash = N'HASH_PROPIO', @id_usuario_actor = @vend;
IF (SELECT debe_cambiar_clave FROM dbo.Usuario WHERE id_usuario = @vend) <> 0 THROW 51000, N'FALLÓ 11f-7: un cambio propio no debía obligar a cambiarla de nuevo.', 1;
EXEC dbo.usp_Usuario_CambiarContrasena @id_usuario = @vend, @nueva_hash = N'HASH_RESTABLECIDO', @id_usuario_actor = @admin;
IF (SELECT debe_cambiar_clave FROM dbo.Usuario WHERE id_usuario = @vend) <> 1 THROW 51000, N'FALLÓ 11f-8: un restablecimiento por la administradora debía obligar a elegir otra contraseña.', 1;
SET @pasos += 1;

/* ---------- 12. CONTABILIDAD ---------- */
PRINT N'12. Contabilidad';
-- casi todo se contabilizó solo; quedan pendientes la compra 3 (nunca se recibió) y la venta 5 (se confirmó sin modelo activo)
IF (SELECT COUNT(*) FROM dbo.vw_OperacionesSinAsiento) <> 2 THROW 51000, N'FALLÓ 12a: debían quedar 2 operaciones por contabilizar (compra 3 y venta 5).', 1;
EXEC dbo.usp_Asiento_GenerarPendientes @id_usuario = @admin;
IF (SELECT COUNT(*) FROM dbo.Asiento WHERE tipo_origen IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio')) <> 14
    THROW 51000, N'FALLÓ 12b: debían existir 14 asientos de operaciones, incluido el de la venta 4 que se revirtió (revise usp_Asiento_GenerarPendientes).', 1;
IF EXISTS (SELECT 1 FROM dbo.vw_OperacionesSinAsiento) THROW 51000, N'FALLÓ 12c: no debían quedar operaciones sin contabilizar.', 1;
IF (SELECT SUM(debe) - SUM(haber) FROM dbo.DetalleAsiento) <> 0 THROW 51000, N'FALLÓ 12d: el debe y el haber de todos los asientos deben cuadrar.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_Generar @tipo_origen = N'Venta', @id_origen = @v1, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 12e: una operación no puede contabilizarse dos veces.', 1;
-- reversión: el asiento original no se edita, se contrarresta con uno inverso
SET @a = (SELECT id_asiento FROM dbo.Asiento WHERE tipo_origen = N'Gasto');
EXEC dbo.usp_Asiento_Revertir @id_asiento = @a, @motivo = N'Prueba de reversión', @id_usuario = @admin;
IF (SELECT estado FROM dbo.Asiento WHERE id_asiento = @a) <> N'Revertido' OR NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Reversion' AND id_asiento_revierte = @a)
    THROW 51000, N'FALLÓ 12f: la reversión debía marcar el original y crear el asiento inverso.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_Revertir @id_asiento = @a, @motivo = N'Otra vez', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 12g: un asiento ya revertido no puede revertirse de nuevo.', 1;
-- ajuste manual: aporte de capital
SET @cta_caja = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'1.1.1');
SET @cta_capital = (SELECT id_cuenta FROM dbo.CuentaContable WHERE codigo = N'3.1.1');
SET @j = CONCAT(N'[{"id_cuenta":',@cta_caja,N',"debe":500,"haber":0},{"id_cuenta":',@cta_capital,N',"debe":0,"haber":400}]');
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_RegistrarAjuste @fecha = @hoy, @glosa = N'Descuadrado', @lineas = @j, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 12h: un ajuste que no cuadra debía rechazarse.', 1;
SET @j = CONCAT(N'[{"id_cuenta":',@cta_caja,N',"debe":500,"haber":0},{"id_cuenta":',@cta_capital,N',"debe":0,"haber":500}]');
EXEC dbo.usp_Asiento_RegistrarAjuste @fecha = @hoy, @glosa = N'Aporte de capital', @lineas = @j, @id_usuario = @admin;
-- periodo: cerrado no admite asientos; reabrir exige motivo
EXEC dbo.usp_PeriodoContable_Cerrar @anio = @anio, @mes = @mes, @id_usuario = @admin;
SET @n = 0; BEGIN TRY EXEC dbo.usp_Asiento_RegistrarAjuste @fecha = @hoy, @glosa = N'En periodo cerrado', @lineas = @j, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50005 THROW 51000, N'FALLÓ 12i: un periodo cerrado no debía admitir asientos (error 50005).', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_PeriodoContable_Reabrir @anio = @anio, @mes = @mes, @motivo = N'', @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 12j: reabrir un periodo exige motivo.', 1;
EXEC dbo.usp_PeriodoContable_Reabrir @anio = @anio, @mes = @mes, @motivo = N'Prueba', @id_usuario = @admin;
-- activo fijo y depreciación (la balanza comprada como bien durable)
EXEC dbo.usp_ActivoFijo_Registrar @descripcion = N'Balanza digital', @costo = 600, @fecha_adquisicion = @hoy, @vida_util_meses = 60, @id_detalle_compra = @d3, @id_usuario = @admin;
EXEC dbo.usp_ActivoFijo_CalcularDepreciacion @anio = @anio, @mes = @mes, @id_usuario = @admin;
IF (SELECT depreciacion_acumulada FROM dbo.ActivoFijo WHERE id_detalle_compra = @d3) <> 10 THROW 51000, N'FALLÓ 12k: la cuota mensual debía ser 10 (600 / 60 meses).', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Depreciacion' AND id_origen = @anio * 100 + @mes) THROW 51000, N'FALLÓ 12l: debía generarse el asiento de depreciación.', 1;
SET @n = 0; BEGIN TRY EXEC dbo.usp_ActivoFijo_CalcularDepreciacion @anio = @anio, @mes = @mes, @id_usuario = @admin; END TRY BEGIN CATCH SET @n = ERROR_NUMBER(); IF XACT_STATE() <> 0 ROLLBACK TRAN; END CATCH
IF @n <> 50001 THROW 51000, N'FALLÓ 12m: la depreciación del mes no puede calcularse dos veces.', 1;
-- un modelo contable desequilibrado se detecta al generar el asiento
IF (SELECT SUM(debe) - SUM(haber) FROM dbo.DetalleAsiento) <> 0 THROW 51000, N'FALLÓ 12n: tras todo lo anterior el debe y el haber deben seguir cuadrando.', 1;
SET @pasos += 1;

/* ---------- 13. REPORTES ---------- */
PRINT N'13. Reportes';
CREATE TABLE #bc(codigo NVARCHAR(20), nombre NVARCHAR(100), tipo NVARCHAR(12), total_debe DECIMAL(14,2), total_haber DECIMAL(14,2), saldo_deudor DECIMAL(14,2), saldo_acreedor DECIMAL(14,2));
INSERT #bc EXEC dbo.usp_Reporte_BalanceComprobacion @desde = @d0, @hasta = @d9, @id_usuario = @admin;
IF (SELECT SUM(total_debe) - SUM(total_haber) FROM #bc) <> 0 OR (SELECT SUM(saldo_deudor) - SUM(saldo_acreedor) FROM #bc) <> 0
    THROW 51000, N'FALLÓ 13a: el balance de comprobación debe cuadrar.', 1;
EXEC dbo.usp_Reporte_Ventas @desde = @d0, @hasta = @d9, @id_usuario = @admin;
EXEC dbo.usp_Reporte_Compras @desde = @d0, @hasta = @d9, @id_usuario = @admin;
EXEC dbo.usp_Reporte_Inventario @id_usuario = @admin;
EXEC dbo.usp_Promocion_ReporteDescuentos @desde = @d0, @hasta = @d9, @id_usuario_consulta = @admin;
EXEC dbo.usp_Cliente_ConsultarSaldo @id_cliente = @cli, @id_usuario_consulta = @admin;
EXEC dbo.usp_Proveedor_ConsultarSaldo @id_proveedor = @prov, @id_usuario_consulta = @admin;
SET @pasos += 1;

SELECT N'PRUEBAS COMPLETADAS: el modelo y los procedimientos se comportan como indican los casos de uso' AS resultado,
       @pasos AS bloques_aprobados,
       (SELECT COUNT(*) FROM dbo.Asiento) AS asientos,
       (SELECT COUNT(*) FROM dbo.Venta) AS ventas,
       (SELECT COUNT(*) FROM dbo.MovimientoInventario) AS movimientos_inventario;
GO
