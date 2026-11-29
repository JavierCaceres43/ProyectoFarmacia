/* =====================================================================
   FARMACIA MAMAN - Prueba gap: listar codigos de un producto
   Casos:
     1. Producto con 2 codigos (1 activo, 1 inactivo): devuelve 2 filas,
        activo primero.
     2. Producto sin codigos: devuelve 0 filas (sin error).
     3. id inexistente: 50001 "El producto no existe."
     4. Sin permiso (id_usuario = 0): 50003.
     5. Regresion CAT-10: asociar codigo registra historial ("Codigo asociado").
     6. Firma: 2 parametros en orden (@id_producto, @id_usuario_consulta).

   Atajo de prueba: productos y codigos se insertan directamente.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @prod2 INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist_before INT, @hist_after INT;
DECLARE @id_result TABLE (id_producto INT);
DECLARE @cods TABLE (id_codigo INT, tipo NVARCHAR(20), codigo NVARCHAR(60), presentacion NVARCHAR(100), activo BIT, id_presentacion INT);
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO codigos-listar: no existe admin.', 1;

    /* ---------- 1. Producto con 2 codigos (1 activo, 1 inactivo) ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CL cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CL cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CL c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        -- Atajo: insertar un codigo activo y uno inactivo directamente.
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'CL-COD1A', N'P', @prod, 1);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'CL-COD1B', N'P', @prod, 0);

        DELETE @cods;
        INSERT INTO @cods EXEC dbo.usp_CodigoProducto_Listar
            @id_producto = @prod, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @cods) <> 2
            THROW 51000, N'FALLO CL 1a: debe devolver 2 filas.', 1;
        -- activo primero
        IF (SELECT TOP 1 activo FROM @cods ORDER BY id_codigo) <> 1
            THROW 51000, N'FALLO CL 1b: el primer codigo (por id_codigo) no es el esperado.', 1;
        -- verificar que hay al menos un activo y un inactivo
        IF (SELECT COUNT(*) FROM @cods WHERE activo = 1) <> 1
            THROW 51000, N'FALLO CL 1c: debe haber 1 codigo activo.', 1;
        IF (SELECT COUNT(*) FROM @cods WHERE activo = 0) <> 1
            THROW 51000, N'FALLO CL 1d: debe haber 1 codigo inactivo.', 1;
    ROLLBACK;

    /* ---------- 2. Producto sin codigos: 0 filas ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CL cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CL cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CL c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @cods;
        INSERT INTO @cods EXEC dbo.usp_CodigoProducto_Listar
            @id_producto = @prod, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @cods) <> 0
            THROW 51000, N'FALLO CL 2: producto sin codigos debe devolver 0 filas.', 1;
    ROLLBACK;

    /* ---------- 3. id inexistente: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_CodigoProducto_Listar @id_producto = 2147483647, @id_usuario_consulta = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CL 3a: id inexistente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CL 3b: mensaje distinto a "El producto no existe."', 1;
    ROLLBACK;

    /* ---------- 4. Sin permiso: 50003 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CL cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CL cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CL c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_CodigoProducto_Listar @id_producto = @prod, @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CL 4a: sin permiso debe dar 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar productos.'
            THROW 51000, N'FALLO CL 4b: mensaje de permiso distinto al esperado.', 1;
    ROLLBACK;

    /* ---------- 5. Regresion CAT-10: asociar registra historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CL cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CL cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CL c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        EXEC dbo.usp_CodigoProducto_Asociar
            @id_producto = @prod, @tipo = N'Barras', @codigo = N'CL-COD5',
            @presentacion = N'P', @id_usuario = @admin;
        SET @hist_after = (SELECT COUNT(*) FROM dbo.HistorialActividad
                           WHERE modulo = N'Catálogo' AND accion = N'Código asociado');
        IF @hist_after <> @hist_before + 1
            THROW 51000, N'FALLO CL 5: Asociar debe registrar historial.', 1;

        -- Verificar que Listar devuelve el codigo asociado
        DELETE @cods;
        INSERT INTO @cods EXEC dbo.usp_CodigoProducto_Listar
            @id_producto = @prod, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @cods) <> 1
            THROW 51000, N'FALLO CL 5b: Listar debe devolver 1 codigo.', 1;
        IF (SELECT codigo FROM @cods) <> N'CL-COD5'
            THROW 51000, N'FALLO CL 5c: codigo incorrecto.', 1;
    ROLLBACK;

    /* ---------- 6. Firma: 2 parametros en orden ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES (1, N'@id_producto'), (2, N'@id_usuario_consulta');
        IF OBJECT_ID(N'dbo.usp_CodigoProducto_Listar') IS NULL
            THROW 51000, N'FALLO CL 6a: no existe usp_CodigoProducto_Listar.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Listar') AND is_output = 0) <> 2
            THROW 51000, N'FALLO CL 6b: debe tener 2 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_CodigoProducto_Listar')
                  AND p.parameter_id = e.parameter_id AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CL 6c: firma distinta al esperado.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CL';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
