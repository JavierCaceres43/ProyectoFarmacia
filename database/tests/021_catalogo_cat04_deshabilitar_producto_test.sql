/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-04 (deshabilitar producto con stock o ventas pendientes)
   Casos:
     1. Sin stock ni ventas pendientes: se deshabilita OK.
     2. Venta Pendiente con el producto: 50001 exacto, estado sigue Habilitado.
     3. Stock > 0 y @confirmar_con_stock = 0: 50001 con "stock disponible", estado sigue Habilitado.
     4. Stock > 0 y @confirmar_con_stock = 1: se deshabilita OK.
     5. id inexistente: 50001 "El producto no existe." y sin historial nuevo.
     6. Sin permiso (id_usuario = 0): 50003.
     7. Regresion CAT-05: controla_lote 0->1 con lote stock sin vencimiento sigue fallando.
     8. Firma: 3 parametros en orden (@id_producto, @id_usuario, @confirmar_con_stock).

   Atajo de prueba: se insertan SesionCaja, Venta, Lote y DetalleVenta directamente
   dentro de la transaccion para forzar una venta pendiente.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @lote INT, @venta INT, @sesion INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist_before INT;
DECLARE @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-04: no existe admin.', 1;

    /* ---------- 1. Sin stock ni ventas pendientes: se deshabilita OK ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO CAT-04 1: producto sin stock ni ventas pendientes debe deshabilitarse.', 1;
    ROLLBACK;

    /* ---------- 2. Venta Pendiente con el producto: 50001 exacto ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT04-L2', NULL, 5, N'Disponible');
        SET @lote = SCOPE_IDENTITY();

        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (1, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();

        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @venta = SCOPE_IDENTITY();

        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original,
                                descuento_promo, descuento_manual)
        VALUES (@venta, @prod, @lote, 2, 5, 0, 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-04 2a: venta pendiente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede deshabilitar el producto: tiene ventas pendientes.'
            THROW 51000, N'FALLO CAT-04 2b: mensaje de venta pendiente distinto al esperado.', 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Habilitado'
            THROW 51000, N'FALLO CAT-04 2c: con venta pendiente el producto debe seguir Habilitado.', 1;
    ROLLBACK;

    /* ---------- 3. Stock > 0 y @confirmar_con_stock = 0: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT04-L3', NULL, 7, N'Disponible');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-04 3a: stock sin confirmar debe dar 50001.', 1;
        IF CHARINDEX(N'stock disponible', @msg) = 0
            THROW 51000, N'FALLO CAT-04 3b: el mensaje debe mencionar stock disponible.', 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Habilitado'
            THROW 51000, N'FALLO CAT-04 3c: con stock sin confirmar el producto debe seguir Habilitado.', 1;
    ROLLBACK;

    /* ---------- 4. Stock > 0 y @confirmar_con_stock = 1: se deshabilita OK ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT04-L4', NULL, 3, N'Disponible');

        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin,
                                           @confirmar_con_stock = 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Deshabilitado'
            THROW 51000, N'FALLO CAT-04 4: con confirmar_con_stock = 1 debe deshabilitarse.', 1;
    ROLLBACK;

    /* ---------- 5. id inexistente: 50001 y sin historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat5');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar
                @id_producto = 2147483647, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-04 5a: id inexistente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CAT-04 5b: mensaje distinto a "El producto no existe."', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Producto deshabilitado') <> @hist_before
            THROW 51000, N'FALLO CAT-04 5c: no debe registrarse historial si el producto no existe.', 1;
    ROLLBACK;

    /* ---------- 6. Sin permiso (id_usuario = 0): 50003 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c6', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CAT-04 6: sin permiso debe dar 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-04 6b: mensaje de permiso distinto al esperado.', 1;
    ROLLBACK;

    /* ---------- 7. Regresion CAT-05: controla_lote 0->1 con lote stock sin vencimiento ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT04 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT04 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT04 c7', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT04-L7', NULL, 5, N'Disponible');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT04 c7', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-04 7a: la regla CAT-05 debe seguir fallando.', 1;
    ROLLBACK;

    /* ---------- 8. Firma: 3 parametros en orden ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@id_usuario'), (3, N'@confirmar_con_stock');

        IF OBJECT_ID(N'dbo.usp_Producto_Deshabilitar') IS NULL
            THROW 51000, N'FALLO CAT-04 8a: no existe usp_Producto_Deshabilitar.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Deshabilitar') AND is_output = 0) <> 3
            THROW 51000, N'FALLO CAT-04 8b: usp_Producto_Deshabilitar debe tener 3 parametros.', 1;
        IF EXISTS (
            SELECT 1 FROM @firma e
            LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Deshabilitar')
                  AND p.parameter_id = e.parameter_id
                  AND p.name = e.nombre
            WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-04 8c: nombre u orden de parametros distinto al anterior.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-04';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
