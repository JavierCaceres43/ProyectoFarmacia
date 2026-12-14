/* =====================================================================
   FARMACIA MAMAN - Prueba 032: usp_Producto_ObtenerPorCodigo con datos de
   dispensacion (D-01, D-03, CAT-07, VTA-06).
   Casos:
     1. Producto con RecetaSimple, fraccionable, unidad_base 'tableta',
        controla_lote 1, cadena_frio 1, es_medicamento 1: seis valores exactos.
     2. Valores por defecto: OTC, 0, NULL (y es_medicamento 1).
     3. es_medicamento 0 devuelve 0.
     4. Columnas anteriores siguen: id, nombre, marca, presentacion,
        precio_venta, estado, stock_disponible 10 de un lote de 10,
        proximo_vencimiento.
     5. Producto deshabilitado se devuelve con estado 'Deshabilitado'.
     6. Codigo inactivo (reemplazado) e inexistente: 0 filas sin error.
     7. Usuario REAL del rol 'Responsable contable' (sin PRODUCTOS_CONSULTAR
        en 02_datos_iniciales.sql): 50003 con la frase completa.
     8. Estructura: 2 parametros en orden y las 6 columnas nuevas al final
        del result set (sys.dm_exec_describe_first_result_set_for_object).

   Atajo de prueba: productos, codigos y lotes se insertan directo dentro
   de la transaccion. CATCH internos sin ROLLBACK; CATCH externo con
   ROLLBACK y THROW. Cada caso que falla en su propio BEGIN TRAN con el
   ROLLBACK fuera del CATCH.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @lote INT, @cod_id INT;
DECLARE @n INT, @msg NVARCHAR(500);
DECLARE @rol_sin_consultar INT, @id_sin_consultar INT;
DECLARE @id_result TABLE (id_producto INT);
DECLARE @codigo TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), estado NVARCHAR(15), stock_disponible INT, proximo_vencimiento DATE, tipo_dispensacion NVARCHAR(20), es_fraccionable BIT, unidad_base NVARCHAR(30), controla_lote BIT, cadena_frio BIT, es_medicamento BIT, id_presentacion INT, presentacion_venta NVARCHAR(60), factor INT, precio_presentacion DECIMAL(12,2));
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);
DECLARE @cols TABLE (ord INT IDENTITY(1,1) PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO 032: no existe admin.', 1;

    /* ---------- 1. Los seis valores de dispensacion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod1', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'RecetaSimple', @es_fraccionable = 1,
            @unidad_base = N'tableta', @cadena_frio = 1, @es_medicamento = 1;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD1', N'Tab', @prod, 1);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD1', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @codigo) <> 1
            THROW 51000, N'FALLO 032 1a: debe devolver 1 fila.', 1;
        IF (SELECT tipo_dispensacion FROM @codigo) <> N'RecetaSimple'
            THROW 51000, N'FALLO 032 1b: tipo_dispensacion incorrecto.', 1;
        IF (SELECT es_fraccionable FROM @codigo) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 032 1c: es_fraccionable debe ser 1.', 1;
        IF (SELECT unidad_base FROM @codigo) <> N'tableta'
            THROW 51000, N'FALLO 032 1d: unidad_base incorrecta.', 1;
        IF (SELECT controla_lote FROM @codigo) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 032 1e: controla_lote debe ser 1.', 1;
        IF (SELECT cadena_frio FROM @codigo) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 032 1f: cadena_frio debe ser 1.', 1;
        IF (SELECT es_medicamento FROM @codigo) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 032 1g: es_medicamento debe ser 1.', 1;
    ROLLBACK;

    /* ---------- 2. Valores por defecto ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod2', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD2', N'Tab', @prod, 1);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD2', @id_usuario_consulta = @admin;
        IF (SELECT tipo_dispensacion FROM @codigo) <> N'OTC'
            THROW 51000, N'FALLO 032 2a: tipo por defecto debe ser OTC.', 1;
        IF (SELECT es_fraccionable FROM @codigo) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO 032 2b: es_fraccionable por defecto debe ser 0.', 1;
        IF (SELECT unidad_base FROM @codigo) IS NOT NULL
            THROW 51000, N'FALLO 032 2c: unidad_base por defecto debe ser NULL.', 1;
        IF (SELECT es_medicamento FROM @codigo) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 032 2d: es_medicamento por defecto debe ser 1.', 1;
    ROLLBACK;

    /* ---------- 3. es_medicamento = 0 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod3', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @es_medicamento = 0;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD3', N'Tab', @prod, 1);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD3', @id_usuario_consulta = @admin;
        IF (SELECT es_medicamento FROM @codigo) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO 032 3: es_medicamento debe ser 0.', 1;
    ROLLBACK;

    /* ---------- 4. Columnas anteriores y stock de 10 unidades ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod4', @marca = N'Marca4', @presentacion = N'Caja',
            @precio_costo = 2, @precio_venta = 25, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD4', N'Caja', @prod, 1);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'032-L4', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 10, N'Disponible');

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD4', @id_usuario_consulta = @admin;
        IF (SELECT id_producto FROM @codigo) <> @prod
            THROW 51000, N'FALLO 032 4a: id_producto incorrecto.', 1;
        IF (SELECT nombre FROM @codigo) <> N'032 prod4'
            THROW 51000, N'FALLO 032 4b: nombre incorrecto.', 1;
        IF (SELECT marca FROM @codigo) <> N'Marca4'
            THROW 51000, N'FALLO 032 4c: marca incorrecta.', 1;
        IF (SELECT presentacion FROM @codigo) <> N'Caja'
            THROW 51000, N'FALLO 032 4d: presentacion incorrecta.', 1;
        IF (SELECT precio_venta FROM @codigo) <> CAST(25 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 032 4e: precio_venta incorrecto.', 1;
        IF (SELECT estado FROM @codigo) <> N'Habilitado'
            THROW 51000, N'FALLO 032 4f: estado incorrecto.', 1;
        IF (SELECT stock_disponible FROM @codigo) <> 10
            THROW 51000, N'FALLO 032 4g: stock_disponible debe ser 10.', 1;
        IF (SELECT proximo_vencimiento FROM @codigo) IS NULL
            THROW 51000, N'FALLO 032 4h: proximo_vencimiento no debe ser NULL.', 1;
    ROLLBACK;

    /* ---------- 5. Producto deshabilitado ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod5', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod, @id_usuario = @admin;
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD5', N'Tab', @prod, 1);

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD5', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @codigo) <> 1
            THROW 51000, N'FALLO 032 5a: debe devolver el producto deshabilitado.', 1;
        IF (SELECT estado FROM @codigo) <> N'Deshabilitado'
            THROW 51000, N'FALLO 032 5b: el estado debe ser Deshabilitado.', 1;
    ROLLBACK;

    /* ---------- 6. Codigo inactivo e inexistente: 0 filas sin error ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'032 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'032 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'032 prod6', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'032-COD6A', N'Tab', @prod, 1);
        SET @cod_id = (SELECT id_codigo FROM dbo.CodigoProducto WHERE codigo = N'032-COD6A' AND activo = 1);
        EXEC dbo.usp_CodigoProducto_Reemplazar
            @id_codigo = @cod_id, @nuevo_codigo = N'032-COD6B', @id_usuario = @admin;

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-COD6A', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @codigo) <> 0
            THROW 51000, N'FALLO 032 6a: el codigo inactivo debe devolver 0 filas.', 1;
        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'032-NOEXISTE', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @codigo) <> 0
            THROW 51000, N'FALLO 032 6b: el codigo inexistente debe devolver 0 filas.', 1;
    ROLLBACK;

    /* ---------- 7. Sin permiso: rol real sin PRODUCTOS_CONSULTAR ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        SET @rol_sin_consultar = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
        IF @rol_sin_consultar IS NULL
            THROW 51000, N'FALLO 032 7a: falta el rol Responsable contable de 02_datos_iniciales.sql.', 1;
        IF EXISTS (SELECT 1 FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
                   WHERE rp.id_rol = @rol_sin_consultar AND p.nombre = N'PRODUCTOS_CONSULTAR')
            THROW 51000, N'FALLO 032 7b: el rol ya tiene PRODUCTOS_CONSULTAR; revisar 02_datos_iniciales.sql.', 1;
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Usuario_Registrar
            @nombre = N'032 contable', @usuario = N'032_contable',
            @contrasena_cifrada = N'hash', @id_rol = @rol_sin_consultar,
            @id_usuario_admin = @admin;
        SET @id_sin_consultar = (SELECT TOP 1 id_producto FROM @id_result);
        IF @id_sin_consultar IS NULL
            THROW 51000, N'FALLO 032 7c: no se creo el usuario sin permiso.', 1;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_ObtenerPorCodigo
                @codigo = N'032-COD-X', @id_usuario_consulta = @id_sin_consultar;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO 032 7d: sin permiso debe dar 50003.', 1;
        IF CHARINDEX(N'No tiene permiso para consultar productos.', @msg) = 0
            THROW 51000, N'FALLO 032 7e: mensaje de permiso distinto.', 1;
    ROLLBACK;

    /* ---------- 8. Estructura: firma y orden de columnas ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@codigo'), (2, N'@id_usuario_consulta');
        IF OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') IS NULL
            THROW 51000, N'FALLO 032 8a: no existe el procedimiento.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') AND is_output = 0) <> 2
            THROW 51000, N'FALLO 032 8b: deben ser 2 parametros.', 1;
        IF EXISTS (SELECT 1 FROM @firma e LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo')
                  AND p.parameter_id = e.parameter_id AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO 032 8c: nombre u orden de parametros distinto.', 1;

        DELETE @cols;
        INSERT @cols(nombre)
        SELECT name FROM sys.dm_exec_describe_first_result_set_for_object(
            OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo'), 0)
        WHERE error_type IS NULL AND name IS NOT NULL
        ORDER BY column_ordinal;
        IF (SELECT COUNT(*) FROM @cols) <> 18
            THROW 51000, N'FALLO 032 8d: deben ser 18 columnas.', 1;
        IF (SELECT nombre FROM @cols WHERE ord = 9) <> N'tipo_dispensacion'
            OR (SELECT nombre FROM @cols WHERE ord = 10) <> N'es_fraccionable'
            OR (SELECT nombre FROM @cols WHERE ord = 11) <> N'unidad_base'
            OR (SELECT nombre FROM @cols WHERE ord = 12) <> N'controla_lote'
            OR (SELECT nombre FROM @cols WHERE ord = 13) <> N'cadena_frio'
            OR (SELECT nombre FROM @cols WHERE ord = 14) <> N'es_medicamento'
            THROW 51000, N'FALLO 032 8e: las 6 columnas de dispensacion deben ir al final en orden.', 1;
        IF (SELECT nombre FROM @cols WHERE ord = 15) <> N'id_presentacion'
            OR (SELECT nombre FROM @cols WHERE ord = 16) <> N'presentacion_venta'
            OR (SELECT nombre FROM @cols WHERE ord = 17) <> N'factor'
            OR (SELECT nombre FROM @cols WHERE ord = 18) <> N'precio_presentacion'
            THROW 51000, N'FALLO 032 8f: las 4 columnas de presentacion deben ir al final en orden.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS 032';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
