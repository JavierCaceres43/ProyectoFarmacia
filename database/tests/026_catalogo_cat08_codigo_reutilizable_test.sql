/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-08 (codigo reemplazado reutilizable)
   Casos:
     1. Reemplazar un codigo y volver a asociar el viejo a otro producto
        funciona (sin error).
     2. Dos codigos activos iguales: proc lanza 50001; insert directo lanza
        error de indice unico (2601/2627).
     3. Reemplazo deja el viejo inactivo y el nuevo activo.
     4. Regresion CAT-10: historial se registra al asociar y reemplazar.
     5. Regresion CAT-07: ObtenerPorCodigo devuelve stock y vencimiento.

   Atajo de prueba: productos y codigos se insertan/asocian directamente.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod1 INT, @prod2 INT, @cod_id INT, @nuevo_id INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist_before INT, @hist_after INT;
DECLARE @id_result TABLE (id_producto INT);
DECLARE @codigo TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), estado NVARCHAR(12), stock_disponible INT, proximo_vencimiento DATE, tipo_dispensacion NVARCHAR(20), es_fraccionable BIT, unidad_base NVARCHAR(30), controla_lote BIT, cadena_frio BIT, es_medicamento BIT, id_presentacion INT, presentacion_venta NVARCHAR(60), factor INT, precio_presentacion DECIMAL(12,2));
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-08: no existe admin.', 1;

    /* ---------- 1. Reemplazar y reutilizar el viejo codigo ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT08 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT08 cat1');
        -- Producto 1
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c1a', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT TOP 1 id_producto FROM @id_result);
        -- Producto 2
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c1b', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);

        -- Asociar codigo X al producto 1
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod1, @tipo = N'Barras', @codigo = N'CAT08-REUSE',
            @presentacion = N'P', @id_usuario = @admin;
        SET @cod_id = (SELECT id_codigo FROM dbo.CodigoProducto WHERE codigo = N'CAT08-REUSE' AND activo = 1);

        -- Reemplazar codigo X por codigo Y
        EXEC dbo.usp_CodigoProducto_Reemplazar
            @id_codigo = @cod_id, @nuevo_codigo = N'CAT08-NEW', @id_usuario = @admin;

        -- Reutilizar el viejo codigo X en el producto 2 (debe funcionar)
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod2, @tipo = N'Barras', @codigo = N'CAT08-REUSE',
            @presentacion = N'P', @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = N'CAT08-REUSE' AND id_producto = @prod2 AND activo = 1)
            THROW 51000, N'FALLO CAT-08 1: reutilizar codigo reemplazado debe funcionar.', 1;
    ROLLBACK;

    /* ---------- 2. Dos codigos activos iguales ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT08 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT08 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c2a', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT TOP 1 id_producto FROM @id_result);
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c2b', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);

        -- Asociar codigo X al producto 1
        PRINT N'debug: prod1=' + CAST(@prod1 AS NVARCHAR(10)) + N' prod2=' + CAST(@prod2 AS NVARCHAR(10));
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod1, @tipo = N'Barras', @codigo = N'CAT08-DUP',
            @presentacion = N'P', @id_usuario = @admin;
        PRINT N'debug: associate 1 OK';

        -- Intentar asociar el mismo codigo al producto 2 -> 50001
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_CodigoProducto_Asociar
                @id_producto = @prod2, @tipo = N'Barras', @codigo = N'CAT08-DUP',
                @presentacion = N'P', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-08 2a: codigo activo duplicado debe dar 50001.', 1;
        IF CHARINDEX(N'ya está asociado', @msg) = 0 AND CHARINDEX(N'ya esta asociado', @msg) = 0
            THROW 51000, N'FALLO CAT-08 2b: mensaje de duplicado incorrecto.', 1;

        -- Insert directo de codigo activo duplicado -> error de indice unico (2601/2627)
        -- Nota: se usa un codigo nuevo para probar el indice unico directamente,
        -- ya que CAT08-DUP ya existe por el primer associate (y no se puede duplicar).
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
            VALUES (N'Barras', N'CAT08-UNIQUE-IDX', N'P', @prod1, 1);
            INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
            VALUES (N'Barras', N'CAT08-UNIQUE-IDX', N'P', @prod2, 1);
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n NOT IN (2601, 2627)
            THROW 51000, N'FALLO CAT-08 2c: insert directo duplicado debe dar 2601/2627.', 1;
    ROLLBACK;

    /* ---------- 3. Reemplazo deja viejo inactivo y nuevo activo ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT08 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT08 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod1, @tipo = N'Barras', @codigo = N'CAT08-OLD',
            @presentacion = N'P', @id_usuario = @admin;
        SET @cod_id = (SELECT id_codigo FROM dbo.CodigoProducto WHERE codigo = N'CAT08-OLD' AND activo = 1);

        EXEC dbo.usp_CodigoProducto_Reemplazar
            @id_codigo = @cod_id, @nuevo_codigo = N'CAT08-NEW2', @id_usuario = @admin;

        -- El viejo debe quedar inactivo
        IF (SELECT activo FROM dbo.CodigoProducto WHERE codigo = N'CAT08-OLD') <> 0
            THROW 51000, N'FALLO CAT-08 3a: el codigo viejo debe quedar inactivo.', 1;
        -- El nuevo debe estar activo
        IF NOT EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = N'CAT08-NEW2' AND activo = 1)
            THROW 51000, N'FALLO CAT-08 3b: el codigo nuevo debe estar activo.', 1;
    ROLLBACK;

    /* ---------- 4. Regresion CAT-10: historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT08 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT08 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT TOP 1 id_producto FROM @id_result);

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod1, @tipo = N'Barras', @codigo = N'CAT08-HIST',
            @presentacion = N'P', @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CAT-08 4a: Asociar debe registrar historial.', 1;

        SET @cod_id = (SELECT id_codigo FROM dbo.CodigoProducto WHERE codigo = N'CAT08-HIST' AND activo = 1);
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Código reemplazado');
        EXEC dbo.usp_CodigoProducto_Reemplazar
            @id_codigo = @cod_id, @nuevo_codigo = N'CAT08-HIST2', @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Código reemplazado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CAT-08 4b: Reemplazar debe registrar historial.', 1;
    ROLLBACK;

    /* ---------- 5. Regresion CAT-07: ObtenerPorCodigo con stock ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT08 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT08 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT08 c5', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod1, @tipo = N'Barras', @codigo = N'CAT08-COD5',
            @presentacion = N'Tab', @id_usuario = @admin;
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod1, N'CAT08-L5', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 10, N'Disponible');

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'CAT08-COD5', @id_usuario_consulta = @admin;
        IF (SELECT stock_disponible FROM @codigo) <> 10
            THROW 51000, N'FALLO CAT-08 5a: stock_disponible debe ser 10.', 1;
        IF (SELECT proximo_vencimiento FROM @codigo) IS NULL
            THROW 51000, N'FALLO CAT-08 5b: proximo_vencimiento no debe ser NULL.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-08';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
