/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-03
   usp_Producto_Modificar debe validar la categoria igual que el alta:
   debe existir y estar habilitada (THROW 50001, mensaje claro).

   Casos:
     1. Modificar con categoria habilitada: funciona.
     2. Modificar con categoria deshabilitada: falla con 50001 y el
        producto no cambia.
     3. Modificar con categoria inexistente: falla con 50001 (no con el
        error crudo de la llave foranea 547) y el producto no cambia.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   Los CATCH internos solo capturan el error; el CATCH exterior revierte
   y relanza. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat_ok INT, @cat_off INT, @prod INT, @n INT, @msg NVARCHAR(400), @id_inexistente INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ CAT-03: no existe el usuario admin.', 1;

    BEGIN TRAN;

        /* ---------- Preparación ---------- */
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT03 habilitada', @id_usuario = @admin;
        SET @cat_ok = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT03 habilitada');
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT03 deshabilitada', @id_usuario = @admin;
        SET @cat_off = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT03 deshabilitada');
        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat_off, @id_usuario = @admin;

        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Producto CAT03', @marca = N'Marca CAT03', @presentacion = N'Presentación CAT03',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat_ok, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto
                     WHERE nombre = N'Producto CAT03' AND marca = N'Marca CAT03' AND presentacion = N'Presentación CAT03');
        IF @prod IS NULL THROW 51000, N'FALLÓ CAT-03: no se pudo crear el producto de prueba.', 1;

        /* ---------- Caso 1: categoría habilitada -> funciona ---------- */
        EXEC dbo.usp_Producto_Modificar
             @id_producto = @prod, @nombre = N'Producto CAT03 editado', @marca = N'Marca CAT03', @presentacion = N'Presentación CAT03',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat_ok, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @prod AND nombre = N'Producto CAT03 editado' AND id_categoria = @cat_ok)
            THROW 51000, N'FALLÓ CAT-03 1: la modificación con categoría habilitada debía funcionar.', 1;

        /* ---------- Caso 2: categoría deshabilitada -> 50001 ---------- */
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                 @id_producto = @prod, @nombre = N'Producto CAT03 rechazado', @marca = N'Marca CAT03', @presentacion = N'Presentación CAT03',
                 @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                 @id_categoria = @cat_off, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ CAT-03 2a: con categoría deshabilitada debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La categoría no existe o está deshabilitada.'
            THROW 51000, N'FALLÓ CAT-03 2b: el mensaje de la categoría deshabilitada no es claro.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @prod AND nombre = N'Producto CAT03 editado' AND id_categoria = @cat_ok)
            THROW 51000, N'FALLÓ CAT-03 2c: el producto cambió pese al error de categoría deshabilitada.', 1;

        /* ---------- Caso 3: categoría inexistente -> 50001 (no 547) ---------- */
        SET @id_inexistente = (SELECT MAX(id_categoria) + 1000 FROM dbo.Categoria);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                 @id_producto = @prod, @nombre = N'Producto CAT03 rechazado', @marca = N'Marca CAT03', @presentacion = N'Presentación CAT03',
                 @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                 @id_categoria = @id_inexistente, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ CAT-03 3a: con categoría inexistente debía fallar con 50001 (no con la llave foránea 547).', 1;
        IF ISNULL(@msg, N'') <> N'La categoría no existe o está deshabilitada.'
            THROW 51000, N'FALLÓ CAT-03 3b: el mensaje de la categoría inexistente no es claro.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @prod AND nombre = N'Producto CAT03 editado' AND id_categoria = @cat_ok)
            THROW 51000, N'FALLÓ CAT-03 3c: el producto cambió pese al error de categoría inexistente.', 1;

    ROLLBACK;
    PRINT N'PRUEBAS COMPLETADAS CAT-03';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
