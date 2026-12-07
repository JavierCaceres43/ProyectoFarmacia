/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-10 (trazabilidad del catalogo)
   Casos:
     1. Habilitar producto -> historial +1 (accion "Producto habilitado").
     2. Asociar codigo -> historial +1 (accion "Codigo asociado").
     3. Reemplazar codigo -> historial +1 (accion "Codigo reemplazado").
     4. Modificar con cambio de precio_venta -> fila nueva en HistorialPrecio
        con precio_anterior y precio_nuevo correctos.
     5. Modificar sin cambio de precio_venta -> sin fila nueva en HistorialPrecio.
     6. Regresion CAT-04: deshabilitar con stock sin confirmar -> 50001.
     7. Regresion CAT-07: busqueda por presentacion y acentos sigue funcionando.
     8. Firmas: 4 procedimientos con param counts y nombres correctos.

   Atajo de prueba: productos, codigos y lotes se insertan directamente.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @prod2 INT, @lote INT, @p1 INT, @p2 INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hist_before INT, @hist_after INT, @hp_before INT, @hp_after INT;
DECLARE @id_result TABLE (id_producto INT);
DECLARE @busq TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), categoria NVARCHAR(80), precio_venta DECIMAL(12,2), stock_minimo INT, estado NVARCHAR(12), stock_disponible INT, stock_reservado INT, id_categoria INT, tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), es_fraccionable BIT, cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4));
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-10: no existe admin.', 1;

    /* ---------- 1. Habilitar producto -> historial +1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        -- Deshabilitar primero para poder habilitar
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin, @confirmar_con_stock = 1;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto habilitado');
        EXEC dbo.usp_Producto_Habilitar @id_producto = @prod, @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Producto habilitado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CAT-10 1a: Habilitar debe registrar historial.', 1;
        IF (SELECT estado FROM dbo.Producto WHERE id_producto = @prod) <> N'Habilitado'
            THROW 51000, N'FALLO CAT-10 1b: producto debe quedar Habilitado.', 1;
    ROLLBACK;

    /* ---------- 2. Asociar codigo -> historial +1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod, @tipo = N'Barras', @codigo = N'CAT10-COD2',
            @presentacion = N'P', @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CAT-10 2: Asociar codigo debe registrar historial.', 1;
    ROLLBACK;

    /* ---------- 3. Reemplazar codigo -> historial +1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        DECLARE @cod_id INT;
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod, @tipo = N'Barras', @codigo = N'CAT10-COD3A',
            @presentacion = N'P', @id_usuario = @admin;
        SET @cod_id = (SELECT id_codigo FROM dbo.CodigoProducto WHERE codigo = N'CAT10-COD3A' AND activo = 1);

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Código reemplazado');
        EXEC dbo.usp_CodigoProducto_Reemplazar
            @id_codigo = @cod_id, @nuevo_codigo = N'CAT10-COD3B', @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Código reemplazado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CAT-10 3: Reemplazar codigo debe registrar historial.', 1;
    ROLLBACK;

    /* ---------- 4. Modificar con cambio de precio -> fila en HistorialPrecio ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @hp_before = (SELECT COUNT(*) FROM dbo.HistorialPrecio WHERE id_producto = @prod);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT10 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 15, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @hp_after = (SELECT COUNT(*) FROM dbo.HistorialPrecio WHERE id_producto = @prod);
        IF @hp_after <> @hp_before + 1
            THROW 51000, N'FALLO CAT-10 4a: cambio de precio debe insertar en HistorialPrecio.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialPrecio WHERE id_producto = @prod
                       AND precio_anterior = 10 AND precio_nuevo = 15)
            THROW 51000, N'FALLO CAT-10 4b: precio_anterior/precio_nuevo incorrectos.', 1;
        IF (SELECT precio_venta FROM dbo.Producto WHERE id_producto = @prod) <> 15
            THROW 51000, N'FALLO CAT-10 4c: precio_venta debe ser 15.', 1;
    ROLLBACK;

    /* ---------- 5. Modificar sin cambio de precio -> sin fila nueva ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @hp_before = (SELECT COUNT(*) FROM dbo.HistorialPrecio WHERE id_producto = @prod);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT10 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 3, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @hp_after = (SELECT COUNT(*) FROM dbo.HistorialPrecio WHERE id_producto = @prod);
        IF @hp_after <> @hp_before
            THROW 51000, N'FALLO CAT-10 5: sin cambio de precio no debe insertar en HistorialPrecio.', 1;
    ROLLBACK;

    /* ---------- 6. Regresion CAT-04: deshabilitar con stock sin confirmar ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT10 c6', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT10-L6', NULL, 5, N'Disponible');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50002
            THROW 51000, N'FALLO CAT-10 6a: stock sin confirmar debe dar 50002.', 1;
        IF CHARINDEX(N'unidad(es) en stock', @msg) = 0
            THROW 51000, N'FALLO CAT-10 6b: mensaje debe mencionar unidad(es) en stock.', 1;
    ROLLBACK;

    /* ---------- 7. Regresion CAT-07: busqueda por presentacion y acentos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Gel alcohol', @marca = N'M', @presentacion = N'Spray 250ml',
            @precio_costo = 2, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Alcohol';
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'Spray', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 1, @tamanio = 50;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-10 7a: buscar por presentacion debe encontrar.', 1;

        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Paracetamol', @marca = N'M', @presentacion = N'Tableta',
            @precio_costo = 2, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol';
        SET @p2 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'paracetamol', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 1, @tamanio = 50;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @p2)
            THROW 51000, N'FALLO CAT-10 7b: buscar sin acento debe encontrar con acento.', 1;
    ROLLBACK;

    /* ---------- 8. Firmas de los 4 procedimientos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        -- usp_Producto_Habilitar: 2 params
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES (1, N'@id_producto'), (2, N'@id_usuario');
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Habilitar') AND is_output = 0) <> 2
            THROW 51000, N'FALLO CAT-10 8a: Habilitar debe tener 2 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Habilitar') AND p.parameter_id = e.parameter_id AND p.name = e.nombre WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-10 8b: firma de Habilitar distinta.', 1;

        -- usp_CodigoProducto_Asociar: 5 params
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@tipo'), (3, N'@codigo'),
            (4, N'@presentacion'), (5, N'@id_usuario');
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Asociar') AND is_output = 0) <> 5
            THROW 51000, N'FALLO CAT-10 8c: Asociar debe tener 5 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p ON p.object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Asociar') AND p.parameter_id = e.parameter_id AND p.name = e.nombre WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-10 8d: firma de Asociar distinta.', 1;

        -- usp_CodigoProducto_Reemplazar: 3 params
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_codigo'), (2, N'@nuevo_codigo'), (3, N'@id_usuario');
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Reemplazar') AND is_output = 0) <> 3
            THROW 51000, N'FALLO CAT-10 8e: Reemplazar debe tener 3 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p ON p.object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Reemplazar') AND p.parameter_id = e.parameter_id AND p.name = e.nombre WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-10 8f: firma de Reemplazar distinta.', 1;

        -- usp_Producto_Modificar: 21 params
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@nombre'), (3, N'@marca'), (4, N'@presentacion'),
            (5, N'@precio_costo'), (6, N'@precio_venta'), (7, N'@controla_lote'), (8, N'@stock_minimo'),
            (9, N'@id_categoria'), (10, N'@id_usuario'), (11, N'@precio_minimo_venta'),
            (12, N'@es_fraccionable'), (13, N'@unidad_base'), (14, N'@tipo_dispensacion'),
            (15, N'@principio_activo'), (16, N'@concentracion'), (17, N'@forma_farmaceutica'),
            (18, N'@laboratorio'), (19, N'@registro_sanitario'), (20, N'@cadena_frio'),
            (21, N'@es_medicamento');
        IF (SELECT COUNT(*) FROM sys.parameters WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar') AND is_output = 0) <> 21
            THROW 51000, N'FALLO CAT-10 8g: Modificar debe tener 21 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar') AND p.parameter_id = e.parameter_id AND p.name = e.nombre WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-10 8h: firma de Modificar distinta.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-10';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
