/* =====================================================================
   FARMACIA MAMAN - Prueba 033: CAT-01 presentaciones (tanda A, solo DB)
   Casos:
     1. Caja de 30 a Bs 45: unidad 1.50, blister de 10 = 15.00, caja = referencia.
     2. Paso 0.10 con caja de 100 a Bs 33: unidad 0.30.
     3. Precio que redondearia a 0: se aplica un paso minimo (0.10).
     4. Cambiar el parametro de redondeo y recalcular cambia los precios.
     5. Producto no fraccionable: registrar presentacion da 50001.
     6. Factor duplicado, factor < 2 y nombre duplicado: 50001.
     7. La base no se deshabilita ni cambia de factor: 50001.
     8. Deshabilitar la presentacion de mayor factor NO cambia los precios.
     9. Deshabilitar una presentacion con venta pendiente: 50001.
    10. Producto nuevo nace con su presentacion base.
    11. Backfill idempotente de la base.
    12. Permisos: "Personal de atencion" lista, pero registrar da 50003.
    13. Historial con el id de la presentacion.
    14. Regresion usp_Producto_Registrar (CAT-02: datos y valores por defecto).

   Atajo de prueba: productos, lotes, sesiones y ventas se insertan directo
   dentro de la transaccion. CATCH internos sin ROLLBACK; CATCH externo con
   ROLLBACK y THROW. Cada caso que falla va en su propio BEGIN TRAN con el
   ROLLBACK fuera del CATCH (los procedimientos usan XACT_ABORT ON).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @id_pres INT, @base INT, @caja INT, @blister INT;
DECLARE @n INT, @msg NVARCHAR(500), @ref NVARCHAR(200), @id_venta INT, @sesion INT, @lote INT;
DECLARE @rol_personal INT, @id_personal INT;
DECLARE @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @pres TABLE (id_presentacion INT, nombre NVARCHAR(60), factor INT, precio_venta DECIMAL(12,2), estado NVARCHAR(15), es_referencia BIT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO 033: no existe admin.', 1;

    /* ---------- 1. Caja 30 a 45: unidad 1.50, blister 15.00 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod1', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Blister', @factor = 10, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(1.50 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 1a: unidad debe valer 1.50.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 10) <> CAST(15.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 1b: blister debe valer 15.00.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 30) <> CAST(45.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 1c: caja debe valer 45.00.', 1;
        IF (SELECT es_referencia FROM @pres WHERE factor = 30) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 033 1d: la caja (mayor factor) debe ser la referencia.', 1;
        IF (SELECT nombre FROM @pres WHERE factor = 1) <> N'tableta'
            THROW 51000, N'FALLO 033 1e: la base debe llamarse como la unidad base.', 1;
    ROLLBACK;

    /* ---------- 2. Paso 0.10 con caja 100 a 33: unidad 0.30 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod2', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 33,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 100, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(0.30 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 2: unidad debe valer 0.30.', 1;
    ROLLBACK;

    /* ---------- 3. Precio que redondearia a 0: un paso minimo ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod3', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 0.05,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 100, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(0.10 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 3: con redondeo a 0 debe aplicarse un paso (0.10).', 1;
    ROLLBACK;

    /* ---------- 4. Cambiar el parametro y recalcular ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod4', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 33,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 100, @id_usuario = @admin;

        UPDATE dbo.Parametro SET valor = N'0.25' WHERE clave = N'REDONDEO_PRECIO_FRACCION';
        EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @prod;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        -- 0.33 / 0.25 = 1.32 -> 1 paso -> 0.25
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(0.25 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 4: con paso 0.25 la unidad debe valer 0.25.', 1;
    ROLLBACK;

    /* ---------- 5. Producto no fraccionable: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod5', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 5a: no fraccionable debe dar 50001.', 1;
        IF CHARINDEX(N'Este producto no es fraccionable: solo admite su presentación base.', @msg) = 0
            THROW 51000, N'FALLO 033 5b: mensaje de no fraccionable distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 6a. Factor duplicado: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat6a', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat6a');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod6a', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Otra', @factor = 30, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 6a1: factor duplicado debe dar 50001.', 1;
        IF CHARINDEX(N'Ya existe una presentación con ese factor para el producto.', @msg) = 0
            THROW 51000, N'FALLO 033 6a2: mensaje de factor duplicado distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 6b. Factor < 2: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat6b', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat6b');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod6b', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Otra', @factor = 1, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 6b1: factor < 2 debe dar 50001.', 1;
        IF CHARINDEX(N'El factor de una presentación adicional debe ser al menos 2.', @msg) = 0
            THROW 51000, N'FALLO 033 6b2: mensaje de factor mínimo distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 6c. Nombre duplicado: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat6c', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat6c');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod6c', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 20, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 6c1: nombre duplicado debe dar 50001.', 1;
        IF CHARINDEX(N'Ya existe una presentación con ese nombre para el producto.', @msg) = 0
            THROW 51000, N'FALLO 033 6c2: mensaje de nombre duplicado distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 7a. La base no se deshabilita ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod7', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @base = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Deshabilitar @id_presentacion = @base, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 7a1: deshabilitar la base debe dar 50001.', 1;
        IF CHARINDEX(N'La presentación base no se puede deshabilitar.', @msg) = 0
            THROW 51000, N'FALLO 033 7a2: mensaje de base distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 7b. La base no cambia de factor ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat7b', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat7b');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod7b', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @base = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Modificar @id_presentacion = @base, @nombre = N'tableta', @factor = 2, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 7b1: cambiar el factor de la base debe dar 50001.', 1;
        IF CHARINDEX(N'La presentación base no puede cambiar de factor.', @msg) = 0
            THROW 51000, N'FALLO 033 7b2: mensaje de factor de base distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 8. Deshabilitar la de mayor factor NO cambia los precios ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod8', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Blister', @factor = 10, @id_usuario = @admin;
        SET @caja = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 30);

        EXEC dbo.usp_Presentacion_Deshabilitar @id_presentacion = @caja, @id_usuario = @admin;

        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 0, @id_usuario_consulta = @admin;
        IF (SELECT precio_venta FROM @pres WHERE factor = 1) <> CAST(1.50 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 8a: deshabilitar la mayor no debe cambiar la unidad.', 1;
        IF (SELECT precio_venta FROM @pres WHERE factor = 10) <> CAST(15.00 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 8b: deshabilitar la mayor no debe cambiar el blister.', 1;
    ROLLBACK;

    /* ---------- 9. Deshabilitar con venta pendiente: 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod9', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        SET @caja = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 30);

        -- Atajo de prueba: lote, sesion, venta pendiente y detalle con la presentacion.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'033-L9', NULL, 5, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        -- Atajo de prueba: caja propia para no chocar con una sesion abierta que deje otra prueba.
        INSERT dbo.Caja(nombre) VALUES (N'033 caja9');
        DECLARE @caja9 INT = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja, id_usuario, apertura, saldo_inicial, estado)
        VALUES (@caja9, @admin, SYSDATETIME(), 0, N'Abierta');
        SET @sesion = SCOPE_IDENTITY();
        INSERT dbo.Venta(fecha, total, descuento_total, estado, condicion, id_usuario, id_sesion)
        VALUES (@fecha, 10, 0, N'Pendiente', N'Contado', @admin, @sesion);
        SET @id_venta = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual, id_presentacion)
        VALUES (@id_venta, @prod, @lote, 1, 5, 0, 0, @caja);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Deshabilitar @id_presentacion = @caja, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLO 033 9a: con venta pendiente debe dar 50001.', 1;
        IF CHARINDEX(N'No se puede deshabilitar la presentación: tiene ventas pendientes.', @msg) = 0
            THROW 51000, N'FALLO 033 9b: mensaje de ventas pendientes distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 10. Producto nuevo nace con su base ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat10');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod10', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 12,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        IF (SELECT COUNT(*) FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> 1
            THROW 51000, N'FALLO 033 10a: el producto nuevo debe tener una base.', 1;
        IF (SELECT precio_venta FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> CAST(12 AS DECIMAL(12,2))
            THROW 51000, N'FALLO 033 10b: la base debe valer el precio de venta.', 1;
        IF (SELECT nombre FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> N'tableta'
            THROW 51000, N'FALLO 033 10c: la base debe llamarse como la unidad base.', 1;
    ROLLBACK;

    /* ---------- 11. Backfill idempotente ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat11');
        -- Atajo: producto crudo sin presentaciones.
        INSERT dbo.Producto(nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, id_categoria)
        VALUES (N'033 prod11', N'M', N'Caja', 1, 20, 0, 0, @cat);
        SET @prod = SCOPE_IDENTITY();
        EXEC dbo.usp_Presentacion_AsegurarBase @id_producto = @prod;
        IF (SELECT COUNT(*) FROM dbo.PresentacionProducto WHERE id_producto = @prod) <> 1
            THROW 51000, N'FALLO 033 11a: el backfill debe crear la base.', 1;
        EXEC dbo.usp_Presentacion_AsegurarBase @id_producto = @prod;
        IF (SELECT COUNT(*) FROM dbo.PresentacionProducto WHERE id_producto = @prod) <> 1
            THROW 51000, N'FALLO 033 11b: el backfill debe ser idempotente.', 1;
    ROLLBACK;

    /* ---------- 12. Permisos con usuario REAL de Personal de atencion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat12', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat12');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod12', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
        IF @rol_personal IS NULL THROW 51000, N'FALLO 033 12a: falta el rol Personal de atención.', 1;
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Usuario_Registrar
            @nombre = N'033 personal', @usuario = N'033_personal',
            @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @id_personal = (SELECT TOP 1 id_producto FROM @id_result);
        IF @id_personal IS NULL THROW 51000, N'FALLO 033 12b: no se creo el usuario.', 1;

        -- Listar: Personal de atencion SI tiene PRODUCTOS_CONSULTAR.
        DELETE @pres;
        INSERT @pres EXEC dbo.usp_PresentacionCatalogo_Listar @id_producto = @prod, @solo_habilitadas = 1, @id_usuario_consulta = @id_personal;
        IF (SELECT COUNT(*) FROM @pres) <> 1
            THROW 51000, N'FALLO 033 12c: Personal de atencion debe poder listar.', 1;

        -- Registrar: NO tiene PRODUCTOS_GESTIONAR -> 50003.
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Otra', @factor = 5, @id_usuario = @id_personal;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50003 THROW 51000, N'FALLO 033 12d: sin PRODUCTOS_GESTIONAR debe dar 50003.', 1;
        IF CHARINDEX(N'No tiene permiso para gestionar productos.', @msg) = 0
            THROW 51000, N'FALLO 033 12e: mensaje de permiso distinto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- 13. Historial con el id ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat13', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat13');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod13', @marca = N'M', @presentacion = N'Caja', @precio_costo = 1, @precio_venta = 45,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @es_fraccionable = 1, @unidad_base = N'tableta';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Presentacion_Registrar @id_producto = @prod, @nombre = N'Caja', @factor = 30, @id_usuario = @admin;
        SET @id_pres = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 30);

        SET @ref = (SELECT TOP 1 referencia FROM dbo.HistorialActividad
                    WHERE modulo = N'Catálogo' AND accion = N'Presentación registrada'
                    ORDER BY id_historial DESC);
        IF @ref <> CAST(@id_pres AS NVARCHAR(200))
            THROW 51000, N'FALLO 033 13: el historial debe referenciar el id de la presentación.', 1;
    ROLLBACK;

    /* ---------- 14. Regresion usp_Producto_Registrar (CAT-02) ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'033 cat14', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'033 cat14');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod14', @marca = N'M', @presentacion = N'Tab', @precio_costo = 3, @precio_venta = 20,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'RecetaSimple', @principio_activo = N'Ibuprofeno',
            @forma_farmaceutica = N'Tableta', @laboratorio = N'Lab', @cadena_frio = 1, @es_medicamento = 1;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'RecetaSimple'
            THROW 51000, N'FALLO 033 14a: tipo de dispensacion debe persistir.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Ibuprofeno'
            THROW 51000, N'FALLO 033 14b: principio activo debe persistir.', 1;
        IF (SELECT forma_farmaceutica FROM dbo.Producto WHERE id_producto = @prod) <> N'Tableta'
            THROW 51000, N'FALLO 033 14c: forma farmaceutica debe persistir.', 1;
        IF (SELECT laboratorio FROM dbo.Producto WHERE id_producto = @prod) <> N'Lab'
            THROW 51000, N'FALLO 033 14d: laboratorio debe persistir.', 1;
        IF (SELECT cadena_frio FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 033 14e: cadena_frio debe persistir.', 1;
        -- Valores por defecto en un producto no fraccionable.
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'033 prod14b', @marca = N'M', @presentacion = N'Tab', @precio_costo = 1, @precio_venta = 10,
            @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'OTC'
            THROW 51000, N'FALLO 033 14f: tipo por defecto debe ser OTC.', 1;
        IF (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO 033 14g: es_medicamento por defecto debe ser 1.', 1;
        IF (SELECT cadena_frio FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO 033 14h: cadena_frio por defecto debe ser 0.', 1;
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) IS NOT NULL
            THROW 51000, N'FALLO 033 14i: unidad_base por defecto debe ser NULL.', 1;
        IF (SELECT nombre FROM dbo.PresentacionProducto WHERE id_producto = @prod AND factor = 1) <> N'Unidad'
            THROW 51000, N'FALLO 033 14j: la base de un no fraccionable se llama Unidad.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS 033';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
