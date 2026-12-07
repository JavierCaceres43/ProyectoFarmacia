/* =====================================================================
   FARMACIA MAMAN - Prueba 031 (aviso de stock al deshabilitar producto)
   Casos:
     1. Sin ventas ni stock: deshabilita y la referencia es el id.
     2. Una venta pendiente: 50001 "tiene 1 venta(s) pendiente(s)".
     3. DOS ventas pendientes (una con dos lineas del mismo producto):
        "tiene 2 venta(s) pendiente(s)".
     4. Una venta no pendiente no bloquea.
     5. Lote de 7 unidades sin confirmar: 50002 "tiene 7 unidad(es) en stock";
        el producto sigue Habilitado.
     6. El caso del error: stock solo en un lote Bloqueado de 4 unidades, sin
        confirmar: 50002 (la base cuenta TODOS los lotes).
     7. @confirmar_con_stock = 1 con lote de 5: deshabilita y la referencia
        contiene "deshabilitado con 5 unidades en stock".
     8. @confirmar_con_stock = 1 sin stock: la referencia es el id.
     9. Venta pendiente Y confirmar = 1: sigue fallando con 50001.
    10. Producto ya deshabilitado: no falla.
    11. Sin permiso: 50003 con un usuario REAL de rol "Personal de atencion".
    12. id inexistente: 50001 "El producto no existe." y sin fila de historial.
    13. Estructura: firma original con @confirmar_con_stock BIT = 0 al final.

   Atajo de prueba: lotes, sesiones, ventas y detalle se insertan directo
   dentro de la transaccion. Cada caso que falla va en su propio BEGIN TRAN
   con el ROLLBACK fuera del CATCH (el proc tiene XACT_ABORT ON).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @lote INT, @venta INT, @sesion INT;
DECLARE @n INT, @msg NVARCHAR(500), @ref NVARCHAR(200);
DECLARE @hist_before INT, @rol_personal INT, @id_personal INT;
DECLARE @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO 031: no existe admin.', 1;

    /* ---------- 1. Sin ventas ni stock:La referencia es el id ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO 031 1a: debe deshabilitarse.', 1;
        SET @ref = (SELECT TOP 1 referencia FROM dbo.HistorialActividad
                    WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado'
                      AND id_usuario = @admin ORDER BY id_historial DESC);
        IF @ref <> CAST(@prod AS NVARCHAR(20))
            THROW 51000, N'FALLO 031 1b: la referencia debe ser el id del producto.', 1;
    ROLLBACK;

    /* ---------- 2. Una venta pendiente: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L2', NULL, 2, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO 031 2a: debe dar 50001.', 1;
        IF CHARINDEX(N'No se puede deshabilitar el producto: tiene 1 venta(s) pendiente(s). Anúlelas o confírmelas primero.', @msg) = 0
            THROW 51000, N'FALLO 031 2b: mensaje de venta pendiente distinto.', 1;
    ROLLBACK;

    /* ---------- 3. DOS ventas pendientes (una con dos lineas) ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L3', NULL, 4, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();
        -- Venta A con dos lineas del mismo producto: debe contar como UNA venta
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 20, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);
        -- Venta B con una linea
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO 031 3a: debe dar 50001.', 1;
        IF CHARINDEX(N'No se puede deshabilitar el producto: tiene 2 venta(s) pendiente(s). Anúlelas o confírmelas primero.', @msg) = 0
            THROW 51000, N'FALLO 031 3b: deben contarse 2 ventas distintas.', 1;
    ROLLBACK;

    /* ---------- 4. Una venta NO pendiente no bloquea ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L4', NULL, 2, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Confirmada', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);

        -- Confirmar = 1 para aislar la regla: el bloqueo por venta no pendiente no debe aplicar.
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin,
                                           @confirmar_con_stock = 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO 031 4: una venta confirmada no debe bloquear.', 1;
    ROLLBACK;

    /* ---------- 5. Lote de 7 sin confirmar: 50002 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L5', NULL, 7, N'Disponible');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50002
            THROW 51000, N'FALLO 031 5a: stock sin confirmar debe dar 50002.', 1;
        IF CHARINDEX(N'El producto tiene 7 unidad(es) en stock. Confirme que desea deshabilitarlo de todos modos.', @msg) = 0
            THROW 51000, N'FALLO 031 5b: mensaje de stock distinto.', 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Habilitado'
            THROW 51000, N'FALLO 031 5c: debe seguir Habilitado.', 1;
    ROLLBACK;

    /* ---------- 6. Stock solo en lote Bloqueado: 50002 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod6', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L6', NULL, 4, N'Bloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50002
            THROW 51000, N'FALLO 031 6a: la base cuenta todos los lotes, debe dar 50002.', 1;
        IF CHARINDEX(N'El producto tiene 4 unidad(es) en stock. Confirme que desea deshabilitarlo de todos modos.', @msg) = 0
            THROW 51000, N'FALLO 031 6b: mensaje de stock bloqueado distinto.', 1;
    ROLLBACK;

    /* ---------- 7. Confirmar = 1 con lote de 5: referencia especial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod7', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L7', NULL, 5, N'Disponible');

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin,
                                           @confirmar_con_stock = 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO 031 7a: debe deshabilitarse.', 1;
        SET @ref = (SELECT TOP 1 referencia FROM dbo.HistorialActividad
                    WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado'
                      AND id_usuario = @admin ORDER BY id_historial DESC);
        IF CHARINDEX(N'deshabilitado con 5 unidades en stock', @ref) = 0
            THROW 51000, N'FALLO 031 7b: la referencia debe avisar las 5 unidades.', 1;
    ROLLBACK;

    /* ---------- 8. Confirmar = 1 sin stock: referencia es el id ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod8', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin,
                                           @confirmar_con_stock = 1;
        SET @ref = (SELECT TOP 1 referencia FROM dbo.HistorialActividad
                    WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado'
                      AND id_usuario = @admin ORDER BY id_historial DESC);
        IF @ref <> CAST(@prod AS NVARCHAR(20))
            THROW 51000, N'FALLO 031 8: sin stock la referencia debe ser el id.', 1;
    ROLLBACK;

    /* ---------- 9. Venta pendiente + confirmar = 1: sigue bloqueando ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod9', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'031-L9', NULL, 2, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 1, 5, 0, 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin,
                                               @confirmar_con_stock = 1;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO 031 9a: las ventas pendientes siempre bloquean.', 1;
        IF CHARINDEX(N'venta(s) pendiente(s)', @msg) = 0
            THROW 51000, N'FALLO 031 9b: mensaje de ventas pendiente distinto.', 1;
    ROLLBACK;

    /* ---------- 10. Producto ya deshabilitado: no falla ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat10');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod10', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO 031 10: deshabilitar dos veces no debe fallar.', 1;
    ROLLBACK;

    /* ---------- 11. Sin permiso: usuario REAL de Personal de atencion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'031 cat11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'031 cat11');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'031 prod11', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
        IF @rol_personal IS NULL THROW 51000, N'FALLO 031 11a: falta el rol Personal de atención.', 1;
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Usuario_Registrar
            @nombre = N'031 personal', @usuario = N'031_personal_031',
            @contrasena_cifrada = N'hash', @id_rol = @rol_personal,
            @id_usuario_admin = @admin;
        SET @id_personal = (SELECT TOP 1 id_producto FROM @id_result);
        IF @id_personal IS NULL THROW 51000, N'FALLO 031 11b: no se creo el usuario de prueba.', 1;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @id_personal;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO 031 11c: sin permiso debe dar 50003.', 1;
    ROLLBACK;

    /* ---------- 12. id inexistente: 50001 y sin historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = 2147483647, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO 031 12a: id inexistente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO 031 12b: mensaje distinto a "El producto no existe."', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado') <> @hist_before
            THROW 51000, N'FALLO 031 12c: no debe registrarse historial.', 1;
    ROLLBACK;

    /* ---------- 13. Estructura: firma original ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@id_usuario'), (3, N'@confirmar_con_stock');

        IF OBJECT_ID(N'dbo.usp_Producto_Deshabilitar') IS NULL
            THROW 51000, N'FALLO 031 13a: no existe el procedimiento.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Deshabilitar') AND is_output = 0) <> 3
            THROW 51000, N'FALLO 031 13b: deben ser 3 parametros.', 1;
        IF EXISTS (
            SELECT 1 FROM @firma e
            LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Deshabilitar')
                  AND p.parameter_id = e.parameter_id
                  AND p.name = e.nombre
            WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO 031 13c: nombre u orden de parametros distinto.', 1;
        IF (SELECT is_output FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Deshabilitar')
              AND name = N'@confirmar_con_stock') <> 0
            THROW 51000, N'FALLO 031 13d: @confirmar_con_stock debe ser de entrada.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS 031';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
