/* =====================================================================
   FARMACIA MAMAN - Prueba 068: CAT-01 tanda B (precios al modificar y
   ObtenerPorCodigo con presentacion).
   Casos:
     1. Cambiar precio_venta 45 -> 60 recalcula: base 2.00, blister 20.00, caja 60.00.
     2. Modificar sin cambiar precio_venta: precios intactos.
     3. es_fraccionable 1 -> 0 con presentacion factor > 1: 50001.
     4. es_fraccionable 1 -> 0 sin presentaciones extra: funciona y la base pasa a 'Unidad'.
     5. ObtenerPorCodigo con el codigo de la caja: factor 30 y precio 45.
     6. ObtenerPorCodigo con un codigo sin presentacion: devuelve la base (factor 1).
     7. Regresion CAT-06: con recepcion confirmada el costo enviado se ignora.
     8. Regresion CAT-07: stock_disponible y proximo_vencimiento.
     9. Sincronizar unidad_base renombra la base.
    10. Renombrar la base a un nombre ya usado: 50001.
    11. Firmas: Modificar 21 parametros; ObtenerPorCodigo 2.

   Atajo de prueba: productos, codigos, lotes, proveedor y recepcion se
   insertan directo dentro de la transaccion. CATCH internos sin ROLLBACK;
   CATCH externo con ROLLBACK y THROW. Cada caso que falla va en su propio
   BEGIN TRAN con el ROLLBACK fuera del CATCH (los procedimientos usan
   XACT_ABORT ON).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @base INT, @caja INT, @blister INT, @prov INT, @compra INT, @detalle INT, @recepcion INT;
DECLARE @n INT, @msg NVARCHAR(500);
DECLARE @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @pres TABLE (id_presentacion INT, nombre NVARCHAR(60), factor INT, precio_venta DECIMAL(12,2), estado NVARCHAR(15), es_referencia BIT);
DECLARE @codigo TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), estado NVARCHAR(12), stock_disponible INT, proximo_vencimiento DATE, tipo_dispensacion NVARCHAR(20), es_fraccionable BIT, unidad_base NVARCHAR(30), controla_lote BIT, cadena_frio BIT, es_medicamento BIT, id_presentacion INT, presentacion_venta NVARCHAR(60), factor INT, precio_presentacion DECIMAL(12,2));
DECLARE @obt TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), controla_lote BIT, stock_minimo INT, estado NVARCHAR(15), id_categoria INT, categoria NVARCHAR(80), es_fraccionable BIT, unidad_base NVARCHAR(30), tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), laboratorio NVARCHAR(100), registro_sanitario NVARCHAR(40), cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4), precio_minimo_venta DECIMAL(12,2), costo_editable BIT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO 068: no existe admin.', 1;

    /* ---------- 1. Cambiar precio_venta recalcula presentaciones ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod1', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Blister', @factor = 10, @id_usuario = @admin;

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'068 prod1', @marca = N'M', @presentacion = N'Caja',
            @precio_costo = 1, @precio_venta = 60, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(2.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 1a: base debe ser 2.00.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 10) <> CAST(20.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 1b: blister debe ser 20.00.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 30) <> CAST(60.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 1c: caja debe ser 60.00.', 1;
    ROLLBACK;

    /* ---------- 2. Modificar sin cambiar precio: precios intactos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod2', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'068 prod2', @marca = N'M', @presentacion = N'Caja',
            @precio_costo = 1, @precio_venta = 45, @controla_lote = 0, @stock_minimo = 2,
            @id_categoria = @cat, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(1.50 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 2a: la base no debe cambiar si el precio no cambia.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 30) <> CAST(45.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 2b: la caja no debe cambiar si el precio no cambia.', 1;
    ROLLBACK;

    /* ---------- 3. Dejar de fraccionar con presentacion extra: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod3', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'068 prod3', @marca = N'M', @presentacion = N'Caja',
                @precio_costo = 1, @precio_venta = 45, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 068 3a: debe dar 50001.', 1;
        IF CHARINDEX(N'No se puede dejar de fraccionar: el producto tiene presentaciones con factor mayor a 1.', @msg) = 0
            THROW 51000, N'FALLO 068 3b: mensaje distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 4. Dejar de fraccionar sin extras: la base pasa a 'Unidad' ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod4', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'068 prod4', @marca = N'M', @presentacion = N'Caja',
            @precio_costo = 1, @precio_venta = 45, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 0;

        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO 068 4a: debe quedar no fraccionable.', 1;
        IF (SELECT nombre FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> N'Unidad'
            THROW 51000, N'FALLO 068 4b: la base debe llamarse Unidad.', 1;
    ROLLBACK;

    /* ---------- 5. ObtenerPorCodigo con el codigo de la caja ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod5', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        SET @caja = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 30);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo, id_presentacion)
        VALUES (N'Barras', N'068-COD5', N'Caja', @prod, 1, @caja);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo @codigo = N'068-COD5', @id_usuario_consulta = @admin;
        IF (SELECT factor FROM @codigo) <> 30
            THROW 51000, N'FALLO 068 5a: factor debe ser 30.', 1;
        IF (SELECT precio_presentacion FROM @codigo) <> CAST(45.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 5b: precio de la caja debe ser 45.00.', 1;
        IF (SELECT presentacion_venta FROM @codigo) <> N'Caja'
            THROW 51000, N'FALLO 068 5c: nombre de la presentacion incorrecto.', 1;
    ROLLBACK;

    /* ---------- 6. ObtenerPorCodigo sin presentacion: devuelve la base ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod6', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 20,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @base = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'068-COD6', N'Caja', @prod, 1);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo @codigo = N'068-COD6', @id_usuario_consulta = @admin;
        IF (SELECT factor FROM @codigo) <> 1
            THROW 51000, N'FALLO 068 6a: sin presentacion debe devolver la base (factor 1).', 1;
        IF (SELECT id_presentacion FROM @codigo) <> @base
            THROW 51000, N'FALLO 068 6b: debe devolver el id de la base.', 1;
        IF (SELECT precio_presentacion FROM @codigo) <> CAST(20.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 068 6c: el precio de la base debe ser el de venta.', 1;
    ROLLBACK;

    /* ---------- 7. Regresion CAT-06: costo no editable con recepcion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod7', @marca = N'M', @presentacion = N'Tab', @precio_costo = 4, @precio_venta = 20,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        -- Atajo: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'068 prov', N'068-NIT');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'068-C7', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'068 prod7', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 99, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(4 AS DECIMAL(12,4))
            THROW 51000, N'FALLO 068 7: con recepcion el costo enviado debe ignorarse.', 1;
    ROLLBACK;

    /* ---------- 8. Regresion CAT-07: stock y proximo vencimiento ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod8', @marca = N'M', @presentacion = N'Tab', @precio_costo = 1, @precio_venta = 10,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'068-COD8', N'Tab', @prod, 1);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'068-L8', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 10, N'Disponible');

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo @codigo = N'068-COD8', @id_usuario_consulta = @admin;
        IF (SELECT stock_disponible FROM @codigo) <> 10
            THROW 51000, N'FALLO 068 8a: stock_disponible debe ser 10.', 1;
        IF (SELECT proximo_vencimiento FROM @codigo) IS NULL
            THROW 51000, N'FALLO 068 8b: proximo_vencimiento no debe ser NULL.', 1;
    ROLLBACK;

    /* ---------- 9. Sincronizar unidad_base renombra la base ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod9', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'068 prod9', @marca = N'M', @presentacion = N'Caja',
            @precio_costo = 1, @precio_venta = 45, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @unidad_base = N'cápsula';

        IF (SELECT nombre FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> N'cápsula'
            THROW 51000, N'FALLO 068 9: la base debe renombrarse a la unidad base.', 1;
    ROLLBACK;

    /* ---------- 10. Renombrar la base a un nombre ya usado: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'068 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'068 cat10');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'068 prod10', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'cápsula', @factor = 5, @id_usuario = @admin;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'068 prod10', @marca = N'M', @presentacion = N'Caja',
                @precio_costo = 1, @precio_venta = 45, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @unidad_base = N'cápsula';
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 068 10a: nombre de base ya usado debe dar 50001.', 1;
        IF CHARINDEX(N'ya existe otra presentación con ese nombre', @msg) = 0
            THROW 51000, N'FALLO 068 10b: mensaje distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 11. Firmas ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar') AND is_output = 0) <> 21
            THROW 51000, N'FALLO 068 11a: Modificar debe tener 21 parametros.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') AND is_output = 0) <> 2
            THROW 51000, N'FALLO 068 11b: ObtenerPorCodigo debe tener 2 parametros.', 1;
        IF (SELECT name FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') AND parameter_id = 1) <> N'@codigo'
            THROW 51000, N'FALLO 068 11c: el primer parametro debe ser @codigo.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS 068';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
