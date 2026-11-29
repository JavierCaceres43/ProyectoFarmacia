/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-09 (sugerencia de precios)
   Casos:
     1. Producto con costo 10, venta 15, margen 30%: recargo=50, margen_real=33.33,
        precio_sugerido=13, cubre_costo=1, sin_costo=0.
     2. Producto con costo 0: sin_costo=1, precio_sugerido=0, cubre_costo=0.
     3. @margen_porc = 12.5 (decimal): acepta y calcula con 12.5.
     4. @solo_problemas = 1: devuelve solo productos que no cubren el margen
        (incluye costo 0).
     5. Sin permiso (id_usuario = 0): 50003.
     6. Regresion CAT-06: costo efectivo se mantiene (no cambia).
     7. Firma: 3 parametros en orden (@margen_porc, @solo_problemas, @id_usuario_consulta).

   Atajo de prueba: productos se insertan directamente.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @p1 INT, @p2 INT, @p3 INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @sug TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_costo DECIMAL(12,4), precio_venta DECIMAL(12,2), recargo_sobre_costo_porc DECIMAL(8,2), margen_real_porc DECIMAL(8,2), precio_sugerido DECIMAL(12,2), cubre_costo BIT, sin_costo BIT);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-09: no existe admin.', 1;

    /* ---------- 1. Producto normal: recargo, margen real, precio sugerido ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT09 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT09 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT09 c1', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 10, @precio_venta = 15, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @sug;
        INSERT INTO @sug EXEC dbo.usp_Producto_SugerirPrecios
            @margen_porc = 30, @solo_problemas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-09 1a: el producto debe aparecer en la sugerencia.', 1;
        IF (SELECT recargo_sobre_costo_porc FROM @sug WHERE id_producto = @p1) <> CAST(50.00 AS DECIMAL(8,2))
            THROW 51000, N'FALLO CAT-09 1b: recargo_sobre_costo_porc debe ser 50.', 1;
        IF (SELECT margen_real_porc FROM @sug WHERE id_producto = @p1) <> CAST(33.33 AS DECIMAL(8,2))
            THROW 51000, N'FALLO CAT-09 1c: margen_real_porc debe ser 33.33.', 1;
        IF (SELECT precio_sugerido FROM @sug WHERE id_producto = @p1) <> CAST(13.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO CAT-09 1d: precio_sugerido debe ser 13.', 1;
        IF (SELECT cubre_costo FROM @sug WHERE id_producto = @p1) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-09 1e: cubre_costo debe ser 1.', 1;
        IF (SELECT sin_costo FROM @sug WHERE id_producto = @p1) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-09 1f: sin_costo debe ser 0.', 1;
    ROLLBACK;

    /* ---------- 2. Producto con costo 0: sin_costo = 1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT09 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT09 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT09 c2', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 0, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @sug;
        INSERT INTO @sug EXEC dbo.usp_Producto_SugerirPrecios
            @margen_porc = 30, @solo_problemas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-09 2a: producto con costo 0 debe aparecer.', 1;
        IF (SELECT sin_costo FROM @sug WHERE id_producto = @p1) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-09 2b: sin_costo debe ser 1.', 1;
        IF (SELECT precio_sugerido FROM @sug WHERE id_producto = @p1) <> CAST(0.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO CAT-09 2c: precio_sugerido debe ser 0.', 1;
        IF (SELECT cubre_costo FROM @sug WHERE id_producto = @p1) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-09 2d: cubre_costo debe ser 0.', 1;
    ROLLBACK;

    /* ---------- 3. @margen_porc = 12.5 (decimal) ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT09 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT09 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT09 c3', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 10, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @sug;
        INSERT INTO @sug EXEC dbo.usp_Producto_SugerirPrecios
            @margen_porc = 12.5, @solo_problemas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-09 3a: el producto debe aparecer.', 1;
        -- precio_sugerido = ROUND(10 * (1 + 12.5/100), 2) = 11.25
        IF (SELECT precio_sugerido FROM @sug WHERE id_producto = @p1) <> CAST(11.25 AS DECIMAL(12,2))
            THROW 51000, N'FALLO CAT-09 3b: precio_sugerido con 12.5 debe ser 11.25.', 1;
    ROLLBACK;

    /* ---------- 4. @solo_problemas = 1: solo no cubren + costo 0 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT09 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT09 cat4');
        -- Producto que cubre el margen (venta 20, costo 10, margen 30% -> sugerido 13)
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod cubre', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);
        -- Producto que no cubre el margen (venta 11, costo 10, sugerido 13)
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod no cubre', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 10, @precio_venta = 11, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p2 = (SELECT TOP 1 id_producto FROM @id_result);
        -- Producto con costo 0
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod sin costo', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 0, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p3 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @sug;
        INSERT INTO @sug EXEC dbo.usp_Producto_SugerirPrecios
            @margen_porc = 30, @solo_problemas = 1, @id_usuario_consulta = @admin;
        -- El que cubre NO debe aparecer
        IF EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-09 4a: el producto que cubre no debe aparecer con solo_problemas.', 1;
        -- El que no cubre SI debe aparecer
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p2)
            THROW 51000, N'FALLO CAT-09 4b: el producto que no cubre debe aparecer.', 1;
        -- El de costo 0 SI debe aparecer
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p3)
            THROW 51000, N'FALLO CAT-09 4c: el producto con costo 0 debe aparecer.', 1;
    ROLLBACK;

    /* ---------- 5. Sin permiso: 50003 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_SugerirPrecios
                @margen_porc = 30, @solo_problemas = 0, @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CAT-09 5a: sin permiso debe dar 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar costos y precios.'
            THROW 51000, N'FALLO CAT-09 5b: mensaje de permiso distinto al esperado.', 1;
    ROLLBACK;

    /* ---------- 6. Regresion CAT-06: costo efectivo se mantiene ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT09 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT09 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT09 c6', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        -- Verificar que el costo sigue siendo 5 en la sugerencia
        DELETE @sug;
        INSERT INTO @sug EXEC dbo.usp_Producto_SugerirPrecios
            @margen_porc = 30, @solo_problemas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @sug WHERE id_producto = @p1 AND precio_costo = 5)
            THROW 51000, N'FALLO CAT-09 6: el costo debe seguir siendo 5.', 1;
    ROLLBACK;

    /* ---------- 7. Firma: 3 parametros en orden ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@margen_porc'), (2, N'@solo_problemas'), (3, N'@id_usuario_consulta');
        IF OBJECT_ID(N'dbo.usp_Producto_SugerirPrecios') IS NULL
            THROW 51000, N'FALLO CAT-09 7a: no existe usp_Producto_SugerirPrecios.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_SugerirPrecios') AND is_output = 0) <> 3
            THROW 51000, N'FALLO CAT-09 7b: debe tener 3 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_SugerirPrecios')
                  AND p.parameter_id = e.parameter_id AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-09 7c: firma distinta al esperado.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-09';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
