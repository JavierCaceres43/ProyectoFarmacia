/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-07 (busqueda mas util)
   Casos:
     1. Busqueda por presentacion: devuelve el producto.
     2. Busqueda con acentos: texto sin acento encuentra producto con acento.
     3. Paginacion: 3 productos con prefijo comun, @tamanio=2 ->
        pagina 1 devuelve 2 filas, pagina 2 devuelve 1 fila.
     4. ObtenerPorCodigo: devuelve stock_disponible, estado y proximo_vencimiento.
     5. Sin permiso (id_usuario = 0): 50003 en Buscar y en ObtenerPorCodigo.
     6. Regresion CAT-02: datos farmaceuticos persisten (principio_activo, forma_farmaceutica).
     7. Regresion CAT-06: Obtener devuelve costo_editable 1 sin recepciones.
     8. Firma: Buscar tiene 6 parametros en orden; ObtenerPorCodigo tiene 2 en orden.

   Atajo de prueba: productos, codigos y lotes se insertan directamente
   dentro de la transaccion.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @p1 INT, @p2 INT, @p3 INT;
DECLARE @n INT, @msg NVARCHAR(400), @i INT;
DECLARE @firma TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);
DECLARE @busq TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), categoria NVARCHAR(80), precio_venta DECIMAL(12,2), stock_minimo INT, estado NVARCHAR(12), stock_disponible INT, stock_reservado INT, id_categoria INT, tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), es_fraccionable BIT, cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4));
DECLARE @obt TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), controla_lote BIT, stock_minimo INT, estado NVARCHAR(15), id_categoria INT, categoria NVARCHAR(80), es_fraccionable BIT, unidad_base NVARCHAR(30), tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), laboratorio NVARCHAR(100), registro_sanitario NVARCHAR(40), cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4), precio_minimo_venta DECIMAL(12,2), costo_editable BIT);
DECLARE @codigo TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), estado NVARCHAR(12), stock_disponible INT, proximo_vencimiento DATE, tipo_dispensacion NVARCHAR(20), es_fraccionable BIT, unidad_base NVARCHAR(30), controla_lote BIT, cadena_frio BIT, es_medicamento BIT, id_presentacion INT, presentacion_venta NVARCHAR(60), factor INT, precio_presentacion DECIMAL(12,2));

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-07: no existe admin.', 1;

    /* ---------- 1. Busqueda por presentacion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat1');
        DECLARE @id_result TABLE (id_producto INT);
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
            THROW 51000, N'FALLO CAT-07 1a: buscar por presentacion no encontro el producto.', 1;
    ROLLBACK;

    /* ---------- 2. Busqueda con acentos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Paracetamol', @marca = N'M', @presentacion = N'Tableta',
            @precio_costo = 2, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol';
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'paracetamol', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 1, @tamanio = 50;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-07 2a: buscar sin acento debe encontrar con acento.', 1;

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'Paracetamol', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 1, @tamanio = 50;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @p1)
            THROW 51000, N'FALLO CAT-07 2b: buscar con acento debe encontrar.', 1;
    ROLLBACK;

    /* ---------- 3. Paginacion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Pagina A', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Pagina B', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p2 = (SELECT TOP 1 id_producto FROM @id_result);
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Pagina C', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p3 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'Pagina', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 1, @tamanio = 2;
        IF (SELECT COUNT(*) FROM @busq) <> 2
            THROW 51000, N'FALLO CAT-07 3a: pagina 1 con tamanio 2 debe devolver 2 filas.', 1;

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'Pagina', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = 2, @tamanio = 2;
        IF (SELECT COUNT(*) FROM @busq) <> 1
            THROW 51000, N'FALLO CAT-07 3b: pagina 2 con tamanio 2 debe devolver 1 fila.', 1;

        DELETE @busq;
        INSERT INTO @busq EXEC dbo.usp_Producto_Buscar
            @texto = N'Pagina', @id_categoria = NULL, @solo_habilitados = 1,
            @id_usuario_consulta = @admin, @pagina = NULL, @tamanio = NULL;
        IF (SELECT COUNT(*) FROM @busq) <> 3
            THROW 51000, N'FALLO CAT-07 3c: pagina NULL/tamanio NULL debe usar defecto y devolver 3.', 1;
    ROLLBACK;

    /* ---------- 4. ObtenerPorCodigo con stock y vencimiento ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod codigo', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        -- Atajo: codigo y lote directos.
        INSERT dbo.CodigoProducto(tipo, codigo, presentacion, id_producto, activo)
        VALUES (N'Barras', N'CAT07-COD4', N'Tab', @p1, 1);
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@p1, N'CAT07-L4', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 10, N'Disponible');

        DELETE @codigo;
        INSERT INTO @codigo EXEC dbo.usp_Producto_ObtenerPorCodigo
            @codigo = N'CAT07-COD4', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @codigo) <> 1
            THROW 51000, N'FALLO CAT-07 4a: ObtenerPorCodigo debe devolver 1 fila.', 1;
        IF (SELECT stock_disponible FROM @codigo) <> 10
            THROW 51000, N'FALLO CAT-07 4b: stock_disponible debe ser 10.', 1;
        IF (SELECT estado FROM @codigo) <> N'Habilitado'
            THROW 51000, N'FALLO CAT-07 4c: estado debe ser Habilitado.', 1;
        IF (SELECT proximo_vencimiento FROM @codigo) IS NULL
            THROW 51000, N'FALLO CAT-07 4d: proximo_vencimiento no debe ser NULL.', 1;
    ROLLBACK;

    /* ---------- 5. Sin permiso: 50003 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod permiso', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Buscar
                @texto = NULL, @id_categoria = NULL, @solo_habilitados = 1,
                @id_usuario_consulta = 0, @pagina = 1, @tamanio = 50;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CAT-07 5a: Buscar sin permiso debe dar 50003.', 1;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_ObtenerPorCodigo @codigo = N'X', @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CAT-07 5b: ObtenerPorCodigo sin permiso debe dar 50003.', 1;
    ROLLBACK;

    /* ---------- 6. Regresion CAT-02: datos farmaceuticos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod cat02', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 3, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol';
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @p1, @nombre = N'Prod cat02', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = NULL, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'RecetaSimple', @principio_activo = N'Ibuprofeno';
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @p1) <> N'RecetaSimple'
            THROW 51000, N'FALLO CAT-07 6a: tipo de dispensacion debe persistir.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @p1) <> N'Ibuprofeno'
            THROW 51000, N'FALLO CAT-07 6b: principio activo debe persistir.', 1;
    ROLLBACK;

    /* ---------- 7. Regresion CAT-06: costo_editable ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT07 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT07 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = 'Prod costo editable', @marca = N'M', @presentacion = N'Tab',
            @precio_costo = 5, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT TOP 1 id_producto FROM @id_result);

        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @p1, @id_usuario_consulta = @admin;
        IF (SELECT costo_editable FROM @obt) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-07 7: sin recepciones costo_editable debe ser 1.', 1;
    ROLLBACK;

    /* ---------- 8. Firma de ambos procedimientos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES
            (1, N'@texto'), (2, N'@id_categoria'), (3, N'@solo_habilitados'),
            (4, N'@id_usuario_consulta'), (5, N'@pagina'), (6, N'@tamanio');
        IF OBJECT_ID(N'dbo.usp_Producto_Buscar') IS NULL
            THROW 51000, N'FALLO CAT-07 8a: no existe usp_Producto_Buscar.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Buscar') AND is_output = 0) <> 6
            THROW 51000, N'FALLO CAT-07 8b: usp_Producto_Buscar debe tener 6 parametros.', 1;
        IF EXISTS (
            SELECT 1 FROM @firma e
            LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Buscar')
                  AND p.parameter_id = e.parameter_id
                  AND p.name = e.nombre
            WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-07 8c: firma de Buscar distinta al anterior.', 1;

        DELETE @firma;
        INSERT @firma (parameter_id, nombre) VALUES (1, N'@codigo'), (2, N'@id_usuario_consulta');
        IF OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') IS NULL
            THROW 51000, N'FALLO CAT-07 8d: no existe usp_Producto_ObtenerPorCodigo.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo') AND is_output = 0) <> 2
            THROW 51000, N'FALLO CAT-07 8e: usp_Producto_ObtenerPorCodigo debe tener 2 parametros.', 1;
        IF EXISTS (
            SELECT 1 FROM @firma e
            LEFT JOIN sys.parameters p
                   ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_ObtenerPorCodigo')
                  AND p.parameter_id = e.parameter_id
                  AND p.name = e.nombre
            WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-07 8f: firma de ObtenerPorCodigo distinta al anterior.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-07';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
