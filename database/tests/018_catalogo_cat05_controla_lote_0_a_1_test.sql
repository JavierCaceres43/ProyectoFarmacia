/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-05 (controla_lote 0 -> 1)
   Casos:
     1. 0->1 con lote con stock y sin vencimiento -> 50001 (menciona
        usp_Lote_CorregirVencimiento) y el producto queda en controla_lote = 0.
     2. 0->1 con lotes de cantidad 0 y sin vencimiento -> funciona.
     3. 0->1 sin lotes -> funciona.
     4. 0->1 con lote sin vencimiento corregido con
        usp_Lote_CorregirVencimiento -> funciona.
     5. 1->1 (sin cambio) -> funciona.
     6. Regla contraria vigente: 1->0 con lotes con vencimiento y stock -> 50001.
     7. Modificar con id inexistente -> 50001 "El producto no existe." y sin historial.
     8. Regresion CAT-02: Modificar persiste datos farmaceuticos e historial.
     9. Sin permiso (50003) con usuario real de rol Personal de atencion.
    10. Lote con stock y sin vencimiento de OTRO producto no bloquea el 0->1.
    11. Estructura: firma de usp_Producto_Modificar identica a la de la 017.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @personal INT, @rol_personal INT;
DECLARE @cat INT, @prod INT, @prod2 INT, @lote INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);
DECLARE @fecha_correccion DATE = CAST(N'2030-01-01' AS DATE);
DECLARE @id_result TABLE (id_producto INT);
DECLARE @lote_corregido TABLE (id_lote INT, fecha_vencimiento DATE, estado NVARCHAR(12), cantidad INT);
DECLARE @firma_esperada TABLE (parameter_id INT PRIMARY KEY, nombre SYSNAME NOT NULL);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-05: no existe admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLO CAT-05: falta el rol Personal de atención.', 1;

    /* ---------- 1. 0->1 con lote con stock y sin vencimiento -> 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat1');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c1', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: se inserta el lote directamente para armar el escenario.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT05-L1', NULL, 5, N'Disponible');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT05 c1', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-05 1a: se esperaba 50001 al pasar controla_lote de 0 a 1 con lotes con stock y sin vencimiento.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede cambiar a control por lote: hay lotes con stock y sin vencimiento; corríjalos con usp_Lote_CorregirVencimiento.'
            THROW 51000, N'FALLO CAT-05 1b: mensaje distinto al esperado.', 1;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-05 1c: el producto quedo con controla_lote distinto de 0.', 1;
    ROLLBACK;

    /* ---------- 2. 0->1 con lotes de cantidad 0 -> funciona ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote sin stock (cantidad 0) y sin vencimiento.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT05-L2', NULL, 0, N'Agotado');
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c2', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 2: un lote sin stock no debe bloquear el cambio a control por lote.', 1;
    ROLLBACK;

    /* ---------- 3. 0->1 sin lotes -> funciona ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat3');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c3', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 3: sin lotes el cambio a control por lote debe funcionar.', 1;
    ROLLBACK;

    /* ---------- 4. 0->1 con lote sin vencimiento, corregido -> funciona ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat4');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote con stock y sin vencimiento (el escenario que bloquea).
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT05-L4', NULL, 5, N'Disponible');
        SET @lote = SCOPE_IDENTITY();
        DELETE @lote_corregido;
        INSERT INTO @lote_corregido(id_lote, fecha_vencimiento, estado, cantidad)
        EXEC dbo.usp_Lote_CorregirVencimiento @id_lote = @lote, @nueva_fecha = @fecha_correccion,
             @motivo = N'Prueba CAT-05: corregir vencimiento', @id_usuario = @admin;
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c4', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 4: con el vencimiento corregido el cambio debe funcionar.', 1;
    ROLLBACK;

    /* ---------- 5. 1->1 sin cambio -> funciona ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat5');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote con stock y sin vencimiento; no debe bloquear un 1->1.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT05-L5', NULL, 5, N'Disponible');
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c5', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 5: un 1->1 no debe fallar ni cambiar el valor.', 1;
    ROLLBACK;

    /* ---------- 6. Regla contraria vigente: 1->0 con lotes con vencimiento y stock -> 50001 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c6', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote con stock y vencimiento.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'CAT05-L6', CAST(N'2030-01-01' AS DATE), 5, N'Disponible');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT05 c6', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-05 6a: la regla 1->0 con lotes con vencimiento y stock debe seguir fallando.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede dejar de controlar lote mientras existan lotes con vencimiento y stock.'
            THROW 51000, N'FALLO CAT-05 6b: mensaje de la regla 1->0 distinto al esperado.', 1;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 6c: el producto quedo con controla_lote distinto de 1.', 1;
    ROLLBACK;

    /* ---------- 7. Modificar con id inexistente -> 50001 y sin historial ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat7');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto modificado');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = 2147483647, @nombre = N'Prod CAT05 noex', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001
            THROW 51000, N'FALLO CAT-05 7a: un id inexistente debe dar 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CAT-05 7b: mensaje distinto a "El producto no existe.". ', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Producto modificado') <> @hist_before
            THROW 51000, N'FALLO CAT-05 7c: no debe registrarse historial si el producto no existe.', 1;
    ROLLBACK;

    /* ---------- 8. Regresion CAT-02: datos farmaceuticos ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c8', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'OTC', @principio_activo = N'Paracetamol';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c8', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'RecetaSimple', @principio_activo = N'Ibuprofeno';
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'RecetaSimple'
            THROW 51000, N'FALLO CAT-05 8a: Modificar debe persistir el tipo de dispensacion.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Ibuprofeno'
            THROW 51000, N'FALLO CAT-05 8b: Modificar debe persistir el principio activo.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Producto modificado'
                         AND CHARINDEX(N'OTC', referencia) > 0
                         AND CHARINDEX(N'RecetaSimple', referencia) > 0
                         AND CHARINDEX(N'->', referencia) > 0)
            THROW 51000, N'FALLO CAT-05 8c: el historial debe registrar el cambio de dispensacion.', 1;
    ROLLBACK;

    /* ---------- 9. Sin permiso (50003) con usuario real de Personal de atencion ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c9', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT05 personal', @usuario = N'CAT05_personal',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @personal = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT05_personal');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT05 c9', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @personal;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLO CAT-05 9a: Personal de atencion no debe poder modificar productos.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-05 9b: mensaje de permiso distinto al esperado.', 1;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-05 9c: el producto no debe cambiar sin permiso.', 1;
    ROLLBACK;

    /* ---------- 10. Lote problematico de OTRO producto no bloquea el 0->1 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT05 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT05 cat10');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c10 otro', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT TOP 1 id_producto FROM @id_result);
        -- Atajo de prueba: lote problematico en OTRO producto.
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod2, N'CAT05-L10', NULL, 5, N'Disponible');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT05 c10', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT05 c10', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT)
            THROW 51000, N'FALLO CAT-05 10a: el lote de otro producto no debe bloquear este cambio.', 1;
        IF (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @prod2) <> CAST(0 AS BIT)
            THROW 51000, N'FALLO CAT-05 10b: el otro producto no debe cambiar.', 1;
    ROLLBACK;

    /* ---------- 11. Estructura: firma identica a la de la migracion 017 ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        INSERT @firma_esperada (parameter_id, nombre) VALUES
            (1, N'@id_producto'), (2, N'@nombre'), (3, N'@marca'), (4, N'@presentacion'),
            (5, N'@precio_costo'), (6, N'@precio_venta'), (7, N'@controla_lote'), (8, N'@stock_minimo'),
            (9, N'@id_categoria'), (10, N'@id_usuario'), (11, N'@precio_minimo_venta'),
            (12, N'@es_fraccionable'), (13, N'@unidad_base'), (14, N'@tipo_dispensacion'),
            (15, N'@principio_activo'), (16, N'@concentracion'), (17, N'@forma_farmaceutica'),
            (18, N'@laboratorio'), (19, N'@registro_sanitario'), (20, N'@cadena_frio'),
            (21, N'@es_medicamento');
        IF OBJECT_ID(N'dbo.usp_Producto_Modificar') IS NULL
            THROW 51000, N'FALLO CAT-05 11a: no existe usp_Producto_Modificar.', 1;
        IF (SELECT COUNT(*) FROM sys.parameters
            WHERE object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar') AND is_output = 0) <> 21
            THROW 51000, N'FALLO CAT-05 11b: usp_Producto_Modificar debe tener 21 parametros.', 1;
        IF EXISTS (SELECT 1
                   FROM @firma_esperada e
                   LEFT JOIN sys.parameters p
                          ON p.object_id = OBJECT_ID(N'dbo.usp_Producto_Modificar')
                         AND p.parameter_id = e.parameter_id
                         AND p.name = e.nombre
                   WHERE p.parameter_id IS NULL)
            THROW 51000, N'FALLO CAT-05 11c: nombre u orden de parametros distinto al de la migracion 017.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-05';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
