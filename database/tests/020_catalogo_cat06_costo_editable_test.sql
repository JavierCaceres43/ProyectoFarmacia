/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-06 (el costo de compra manda)
   Casos:
     1. Sin recepciones: el costo enviado se guarda.
     2. Recepcion Confirmada de mercaderia con cantidad > 0: el costo
        enviado se ignora, se conserva el guardado y no hay error.
     3. Recepcion solo Pendiente: el costo enviado se acepta.
     4. Recepcion Confirmada solo de lineas BienDurable: el costo sigue
        siendo editable.
     5. Recepcion Confirmada con toda la mercaderia dañada
        (cant_recibida - cant_danada = 0): el costo sigue editable.
     6. @precio_costo NULL sin recepciones: conserva el costo guardado
        (cambio documentado: antes quedaba en 0).
     7. @precio_costo NULL con recepcion confirmada: conserva el guardado.
     8. PRO-02 con costo efectivo: recibido con costo guardado 10 y
        @precio_minimo_venta = 5 enviando costo 0 -> 50001.
     9. Mismo escenario con minimo 15: pasa y guarda costo 10 / minimo 15.
    10. Coherencia: en los 5 escenarios, Obtener.costo_editable coincide
        con que Modificar acepte o ignore el costo.
    11. Obtener.costo_editable visible para Personal de atencion.
    12. Regresion CAT-05: 0->1 con lote con stock y sin vencimiento falla;
        0->1 sin lotes funciona.
    13. Regresion CAT-02: Modificar persiste datos farmaceuticos.
    14. Regresion PRO-02: minimo > venta -> 50001.
    15. id inexistente -> 50001 "El producto no existe." y sin historial.
    16. Estructura: firmas de Modificar (21) y Obtener (2) sin cambios.

   Atajo de prueba: las recepciones se insertan directamente en Compra,
   DetalleCompra, Recepcion y DetalleRecepcion dentro de la transaccion,
   sin pasar por usp_Compra_Registrar ni usp_Recepcion_Registrar.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @personal INT, @rol_personal INT;
DECLARE @cat INT, @prod INT, @prod2 INT;
DECLARE @prov INT, @compra INT, @detalle INT, @recepcion INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist_before INT;
DECLARE @editable BIT, @ed BIT, @i INT, @p INT, @nombre_prod NVARCHAR(150);
DECLARE @env DECIMAL(12,4), @fin DECIMAL(12,4);
DECLARE @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @obt TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), controla_lote BIT, stock_minimo INT, estado NVARCHAR(15), id_categoria INT, categoria NVARCHAR(80), es_fraccionable BIT, unidad_base NVARCHAR(30), tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), laboratorio NVARCHAR(100), registro_sanitario NVARCHAR(40), cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4), precio_minimo_venta DECIMAL(12,2), costo_editable BIT);
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-06: no existe admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLO CAT-06: falta el rol Personal de atención.', 1;

    /* ---------- 1. Sin recepciones: el costo enviado se guarda ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 7, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(7 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 1: sin recepciones el costo enviado debe guardarse.', 1;
    ROLLBACK;

    /* ---------- 2. Recepcion Confirmada: el costo enviado se ignora ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 4, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov2', N'CAT06-NIT-2');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C2', N'Credito', 20, 20, @prov, @admin);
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
            @id_producto = @prod, @nombre = N'Prod CAT06 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 99, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(4 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 2: con recepcion confirmada el costo enviado debe ignorarse y conservarse el guardado.', 1;
    ROLLBACK;

    /* ---------- 3. Recepcion solo Pendiente: el costo se acepta ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 4, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Pendiente (no cuenta).
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov3', N'CAT06-NIT-3');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C3', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Pendiente', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 9, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(9 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 3: una recepcion Pendiente no debe bloquear el costo enviado.', 1;
    ROLLBACK;

    /* ---------- 4. Recepcion Confirmada solo de BienDurable: costo editable ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada, pero la linea no es mercaderia.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov4', N'CAT06-NIT-4');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C4', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod, 5, 99, N'BienDurable');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 8, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(8 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 4: una linea BienDurable no sobrescribe el costo; debe seguir editable.', 1;
    ROLLBACK;

    /* ---------- 5. Recepcion Confirmada con toda la mercaderia dañada: costo editable ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 6, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada con recibida - dañada = 0.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov5', N'CAT06-NIT-5');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C5', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 5);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 7, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(7 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 5: si toda la mercaderia vino dañada, el costo debe seguir editable.', 1;
    ROLLBACK;

    /* ---------- 6. @precio_costo NULL sin recepciones: conserva el guardado ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c6', @marca = N'M', @presentacion = N'P',
            @precio_costo = 6, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c6', @marca = N'M', @presentacion = N'P',
            @precio_costo = NULL, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(6 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 6: con costo NULL debe conservarse el guardado (no 0).', 1;
    ROLLBACK;

    /* ---------- 7. @precio_costo NULL con recepcion confirmada: conserva ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c7', @marca = N'M', @presentacion = N'P',
            @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov7', N'CAT06-NIT-7');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C7', N'Credito', 20, 20, @prov, @admin);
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
            @id_producto = @prod, @nombre = N'Prod CAT06 c7', @marca = N'M', @presentacion = N'P',
            @precio_costo = NULL, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(10 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 7: con costo NULL y recepcion confirmada debe conservarse el guardado.', 1;
    ROLLBACK;

    /* ---------- 8. PRO-02 usa el costo efectivo: no se puede saltar con costo 0 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c8', @marca = N'M', @presentacion = N'P',
            @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov8', N'CAT06-NIT-8');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C8', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT06 c8', @marca = N'M', @presentacion = N'P',
                @precio_costo = 0, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 5;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-06 8a: el minimo debe compararse contra el costo efectivo, no contra el enviado.', 1;
        IF ISNULL(@msg, N'') <> N'El precio mínimo de venta no puede ser menor que el costo real del producto.'
            THROW 51000, N'FALLO CAT-06 8b: mensaje distinto al de PRO-02.', 1;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(10 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 8c: el costo guardado no debe cambiar.', 1;
    ROLLBACK;

    /* ---------- 9. Mismo escenario con minimo 15: pasa ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c9', @marca = N'M', @presentacion = N'P',
            @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov9', N'CAT06-NIT-9');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C9', N'Credito', 20, 20, @prov, @admin);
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
            @id_producto = @prod, @nombre = N'Prod CAT06 c9', @marca = N'M', @presentacion = N'P',
            @precio_costo = 0, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 15;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(10 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 9a: el costo guardado debe seguir siendo 10.', 1;
        IF (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @prod) <> CAST(15 AS DECIMAL(12,2))
            THROW 51000, N'FALLO CAT-06 9b: el minimo 15 debe guardarse.', 1;
    ROLLBACK;

    /* ---------- 10. Coherencia: costo_editable vs. lo que hace Modificar ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat10');
        DECLARE @esc TABLE (id INT PRIMARY KEY, id_producto INT NOT NULL, editable BIT NOT NULL,
                            costo_enviado DECIMAL(12,4) NOT NULL, costo_final DECIMAL(12,4) NOT NULL);
        DELETE @esc;

        -- Escenario 1: sin recepciones.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 coh1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 2, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        INSERT @esc(id, id_producto, editable, costo_enviado, costo_final)
        SELECT 1, id_producto, 1, 11, 11 FROM @id_result;

        -- Escenario 2: recepcion Confirmada de mercaderia con cantidad.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 coh2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 2, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov10', N'CAT06-NIT-10');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C10', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod2, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        INSERT @esc VALUES (2, @prod2, 0, 12, 2);

        -- Escenario 3: recepcion Pendiente.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 coh3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 2, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov10b', N'CAT06-NIT-10B');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C10B', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod2, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Pendiente', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        INSERT @esc VALUES (3, @prod2, 1, 13, 13);

        -- Escenario 4: recepcion Confirmada solo de BienDurable.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 coh4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 2, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov10c', N'CAT06-NIT-10C');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C10C', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod2, 5, 99, N'BienDurable');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);
        INSERT @esc VALUES (4, @prod2, 1, 14, 14);

        -- Escenario 5: recepcion Confirmada con toda la mercaderia dañada.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 coh5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 2, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov10d', N'CAT06-NIT-10D');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C10D', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod2, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 5);
        INSERT @esc VALUES (5, @prod2, 1, 15, 15);

        SET @i = 1;
        WHILE @i <= 5
        BEGIN
            SELECT @p = id_producto, @ed = editable, @env = costo_enviado, @fin = costo_final FROM @esc WHERE id = @i;
            DELETE @obt;
            INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @p, @id_usuario_consulta = @admin;
            SET @editable = (SELECT costo_editable FROM @obt);
            IF @editable <> @ed
                THROW 51000, N'FALLO CAT-06 10a: Obtener.costo_editable no coincide con el escenario.', 1;
            SET @nombre_prod = (SELECT nombre FROM dbo.Producto WHERE id_producto = @p);
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @p, @nombre = @nombre_prod, @marca = N'M', @presentacion = N'P',
                @precio_costo = @env, @precio_venta = 30, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
            IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @p) <> @fin
                THROW 51000, N'FALLO CAT-06 10b: el costo guardado no coincide con costo_editable.', 1;
            SET @i = @i + 1;
        END
    ROLLBACK;

    /* ---------- 11. costo_editable visible para Personal de atencion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat11');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c11a', @marca = N'M', @presentacion = N'P',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c11b', @marca = N'M', @presentacion = N'P',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: recepcion Confirmada de mercaderia con cantidad.
        INSERT dbo.Proveedor(nombre, nit) VALUES (N'CAT06 prov11', N'CAT06-NIT-11');
        SET @prov = SCOPE_IDENTITY();
        INSERT dbo.Compra(fecha, documento_ref, condicion_pago, total, saldo_por_pagar, id_proveedor, id_usuario)
        VALUES (@fecha, N'CAT06-C11', N'Credito', 20, 20, @prov, @admin);
        SET @compra = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra, id_producto, cantidad, costo_unitario, destino)
        VALUES (@compra, @prod2, 5, 99, N'Mercaderia');
        SET @detalle = SCOPE_IDENTITY();
        INSERT dbo.Recepcion(id_compra, fecha, estado, id_usuario)
        VALUES (@compra, @fecha, N'Confirmada', @admin);
        SET @recepcion = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion, id_detalle_compra, cant_recibida, cant_danada)
        VALUES (@recepcion, @detalle, 5, 0);

        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT06 personal', @usuario = N'CAT06_personal',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @personal = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT06_personal');

        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @prod, @id_usuario_consulta = @personal;
        IF (SELECT costo_editable FROM @obt) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-06 11a: sin recepciones costo_editable debe ser 1.', 1;
        IF (SELECT precio_costo FROM @obt) IS NOT NULL
            THROW 51000, N'FALLO CAT-06 11b: Personal de atencion no debe ver el costo.', 1;
        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @prod2, @id_usuario_consulta = @personal;
        IF (SELECT costo_editable FROM @obt) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-06 11c: con recepcion confirmada costo_editable debe ser 0.', 1;
        IF (SELECT precio_costo FROM @obt) IS NOT NULL
            THROW 51000, N'FALLO CAT-06 11d: Personal de atencion no debe ver el costo.', 1;
    ROLLBACK;

    /* ---------- 12. Regresion CAT-05: controla_lote 0 -> 1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat12', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat12');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c12', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote con stock y sin vencimiento.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT06-L12', NULL, 5, N'Disponible');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT06 c12', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-06 12a: la regla CAT-05 debe seguir fallando.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede cambiar a control por lote: hay lotes con stock y sin vencimiento; corríjalos con usp_Lote_CorregirVencimiento.'
            THROW 51000, N'FALLO CAT-06 12b: mensaje de CAT-05 distinto al esperado.', 1;
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c12b', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod2, @nombre = N'Prod CAT06 c12b', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod2) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-06 12c: sin lotes el cambio a control por lote debe funcionar.', 1;
    ROLLBACK;

    /* ---------- 13. Regresion CAT-02: datos farmaceuticos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat13', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat13');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c13', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT06 c13', @marca = N'M', @presentacion = N'P',
            @precio_costo = NULL, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'RecetaSimple', @principio_activo = N'Ibuprofeno';
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'RecetaSimple'
            THROW 51000, N'FALLO CAT-06 13a: Modificar debe persistir el tipo de dispensacion.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Ibuprofeno'
            THROW 51000, N'FALLO CAT-06 13b: Modificar debe persistir el principio activo.', 1;
        IF (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @prod) <> CAST(3 AS DECIMAL(12,4))
            THROW 51000, N'FALLO CAT-06 13c: el costo NULL debe conservar el guardado.', 1;
    ROLLBACK;

    /* ---------- 14. Regresion PRO-02: minimo > venta ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat14', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat14');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT06 c14', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT06 c14', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 11;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-06 14a: el minimo mayor que la venta debe seguir fallando.', 1;
        IF ISNULL(@msg, N'') <> N'El precio mínimo de venta no puede ser mayor que el precio de venta.'
            THROW 51000, N'FALLO CAT-06 14b: mensaje de PRO-02 distinto al esperado.', 1;
    ROLLBACK;

    /* ---------- 15. id inexistente -> 50001 y sin historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT06 cat15', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT06 cat15');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto modificado');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = 2147483647, @nombre = N'Prod CAT06 noex', @marca = N'M', @presentacion = N'P',
                @precio_costo = NULL, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-06 15a: un id inexistente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CAT-06 15b: mensaje distinto a "El producto no existe.". ', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Producto modificado') <> @hist_before
            THROW 51000, N'FALLO CAT-06 15c: no debe registrarse historial si el producto no existe.', 1;
    ROLLBACK;

    /* ---------- 16. Estructura: firmas sin cambios ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@nombre'), (3, N'@marca'), (4, N'@presentacion'),
            (5, N'@precio_costo'), (6, N'@precio_venta'), (7, N'@controla_lote'), (8, N'@stock_minimo'),
            (9, N'@id_categoria'), (10, N'@id_usuario'), (11, N'@precio_minimo_venta'),
            (12, N'@es_fraccionable'), (13, N'@unidad_base'), (14, N'@tipo_dispensacion'),
            (15, N'@principio_activo'), (16, N'@concentracion'), (17, N'@forma_farmaceutica'),
            (18, N'@laboratorio'), (19, N'@registro_sanitario'), (20, N'@cadena_frio'),
            (21, N'@es_medicamento');
        IF OBJECT_ID(N'dbo.usp_Producto_Modificar') IS NULL
            THROW 51000, N'FALLO CAT-06 16a: no existe usp_Producto_Modificar.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar') AND is_output = 0) <> 21
            THROW 51000, N'FALLO CAT-06 16b: usp_Producto_Modificar debe tener 21 parametros.', 1;
        IF EXISTS (SELECT 1
                   FROM @firma e
                   LEFT JOIN sys.parameters p
                          ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar')
                         AND p.parameter_id = e.parameter_id
                         AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-06 16c: nombre u orden de parametros de Modificar distinto al anterior.', 1;

        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES (1, N'@id_producto'), (2, N'@id_usuario_consulta');
        IF OBJECT_ID(N'dbo.usp_Producto_Obtener') IS NULL
            THROW 51000, N'FALLO CAT-06 16d: no existe usp_Producto_Obtener.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Obtener') AND is_output = 0) <> 2
            THROW 51000, N'FALLO CAT-06 16e: usp_Producto_Obtener debe tener 2 parametros.', 1;
        IF EXISTS (SELECT 1
                   FROM @firma e
                   LEFT JOIN sys.parameters p
                          ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Obtener')
                         AND p.parameter_id = e.parameter_id
                         AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-06 16f: nombre u orden de parametros de Obtener distinto al anterior.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-06';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
