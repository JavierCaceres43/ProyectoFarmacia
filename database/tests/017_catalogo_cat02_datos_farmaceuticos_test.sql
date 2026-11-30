/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-02 (datos farmaceuticos)
   Casos:
     1. Registrar con todos los campos nuevos los persiste.
     2. Registrar omitidos: OTC, es_medicamento=1, es_fraccionable=0.
     3. Registrar tipo invalido -> 50001 con los 4 valores.
     4. Registrar fraccionable sin unidad_base -> 50001.
     5. Registrar es_medicamento=0 con RecetaSimple -> 50001.
     6. Modificar con NULL conserva todo.
     7. Modificar con valores cambia.
     8. Modificar con cadena en blanco borra un texto.
     9. Modificar es_fraccionable=0 -> unidad_base NULL.
    10. Modificar solo unidad_base='' sobre fraccionable -> 50001.
    11. Modificar solo es_medicamento=0 sobre RecetaSimple -> 50001.
    12. Modificar sin cambio de tipo: referencia sin "dispensacion".
    13. Modificar con cambio de tipo: referencia con "anterior -> nueva".
    14. Buscar por principio_activo devuelve equivalentes y columnas nuevas.
    15. Obtener devuelve detalle y oculta costo sin PRODUCTOS_GESTIONAR.
    16. Obtener 50003 sin PRODUCTOS_CONSULTAR (usuario real).
    17. Obtener 50001 inexistente.
    18. Regresion CAT-03: categoria invalida -> 50001.
    19. Regresion PRO-02: precio_minimo > precio_venta -> 50001.
    20. Registrar con NULL usa defaults.
    21. Modificar no fraccionable + unidad_base='kg' -> unidad_base NULL.
    22. Modificar id inexistente -> 50001 y sin historial.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @personal INT, @contable INT, @rol_personal INT, @rol_contable INT;
DECLARE @cat INT, @prod INT, @prod2 INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);
DECLARE @id_result TABLE (id_producto INT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-02: no existe admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    SET @rol_contable = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
    IF @rol_personal IS NULL OR @rol_contable IS NULL THROW 51000, N'FALLO CAT-02: faltan roles.', 1;

    /* ---------- 1. Registrar con todos los campos ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat');

        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 full', @marca = N'Marca', @presentacion = N'Pres',
            @precio_costo = 2, @precio_venta = 5, @controla_lote = 0, @stock_minimo = 1,
            @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 3,
            @es_fraccionable = 1, @unidad_base = N'tableta', @tipo_dispensacion = N'RecetaSimple',
            @principio_activo = N'Paracetamol', @concentracion = N'500 mg', @forma_farmaceutica = N'Tableta',
            @laboratorio = N'Lab', @registro_sanitario = N'RS-1', @cadena_frio = 1, @es_medicamento = 1;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 1a.', 1;
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) <> N'tableta' THROW 51000, N'FALLO CAT-02 1b.', 1;
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'RecetaSimple' THROW 51000, N'FALLO CAT-02 1c.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Paracetamol' THROW 51000, N'FALLO CAT-02 1d.', 1;
        IF (SELECT concentracion FROM dbo.Producto WHERE id_producto = @prod) <> N'500 mg' THROW 51000, N'FALLO CAT-02 1e.', 1;
        IF (SELECT forma_farmaceutica FROM dbo.Producto WHERE id_producto = @prod) <> N'Tableta' THROW 51000, N'FALLO CAT-02 1f.', 1;
        IF (SELECT laboratorio FROM dbo.Producto WHERE id_producto = @prod) <> N'Lab' THROW 51000, N'FALLO CAT-02 1g.', 1;
        IF (SELECT registro_sanitario FROM dbo.Producto WHERE id_producto = @prod) <> N'RS-1' THROW 51000, N'FALLO CAT-02 1h.', 1;
        IF (SELECT cadena_frio FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 1i.', 1;
        IF (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 1j.', 1;
    ROLLBACK;

    /* ---------- 2. Registrar omitidos -> defaults ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat2');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 def', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'OTC' THROW 51000, N'FALLO CAT-02 2a.', 1;
        IF (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 2b.', 1;
        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT) THROW 51000, N'FALLO CAT-02 2c.', 1;
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) IS NOT NULL THROW 51000, N'FALLO CAT-02 2d.', 1;
    ROLLBACK;

    /* ---------- 3. Registrar tipo invalido -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat3');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            DELETE @id_result;
            INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
                @nombre = N'Prod CAT02 tipo', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @tipo_dispensacion = N'X';
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 3a.', 1;
        IF CHARINDEX(N'OTC, RecetaSimple, Psicotropico o Estupefaciente', ISNULL(@msg, N'')) = 0
            THROW 51000, N'FALLO CAT-02 3b: mensaje debe listar los 4 valores.', 1;
    ROLLBACK;

    /* ---------- 4. Registrar fraccionable sin unidad -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat4');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            DELETE @id_result;
            INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
                @nombre = N'Prod CAT02 frac', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 1;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 4.', 1;
    ROLLBACK;

    /* ---------- 5. Registrar es_medicamento=0 con RecetaSimple -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat5');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            DELETE @id_result;
            INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
                @nombre = N'Prod CAT02 nomed', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @tipo_dispensacion = N'RecetaSimple', @es_medicamento = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 5.', 1;
    ROLLBACK;

    /* ---------- 6. Modificar con NULL conserva ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat6');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 keep', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @principio_activo = N'Activo', @laboratorio = N'LabKeep';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 keep', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Activo' THROW 51000, N'FALLO CAT-02 6a.', 1;
        IF (SELECT laboratorio FROM dbo.Producto WHERE id_producto = @prod) <> N'LabKeep' THROW 51000, N'FALLO CAT-02 6b.', 1;
    ROLLBACK;

    /* ---------- 7. Modificar con valores cambia ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat7');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 chg', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 chg', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = N'Psicotropico', @principio_activo = N'Nuevo activo',
            @cadena_frio = 1, @es_medicamento = 1, @es_fraccionable = 1, @unidad_base = N'capsula';
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'Psicotropico' THROW 51000, N'FALLO CAT-02 7a.', 1;
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) <> N'Nuevo activo' THROW 51000, N'FALLO CAT-02 7b.', 1;
        IF (SELECT cadena_frio FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 7c.', 1;
        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 7d.', 1;
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) <> N'capsula' THROW 51000, N'FALLO CAT-02 7e.', 1;
    ROLLBACK;

    /* ---------- 8. Modificar con cadena en blanco borra texto ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat8');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 blank', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @principio_activo = N'Borrar';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 blank', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @principio_activo = N'   ';
        IF (SELECT principio_activo FROM dbo.Producto WHERE id_producto = @prod) IS NOT NULL
            THROW 51000, N'FALLO CAT-02 8.', 1;
    ROLLBACK;

    /* ---------- 9. Modificar es_fraccionable=0 -> unidad_base NULL ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat9', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat9');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 frac0', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 1, @unidad_base = N'tab';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 frac0', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 0;
        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT) THROW 51000, N'FALLO CAT-02 9a.', 1;
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) IS NOT NULL THROW 51000, N'FALLO CAT-02 9b.', 1;
    ROLLBACK;

    /* ---------- 10. Modificar solo unidad_base='' sobre fraccionable -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat10');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 uempty', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @es_fraccionable = 1, @unidad_base = N'tab';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT02 uempty', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @unidad_base = N'';
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 10.', 1;
    ROLLBACK;

    /* ---------- 11. Modificar solo es_medicamento=0 sobre RecetaSimple -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat11');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 nomedmod', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @tipo_dispensacion = N'RecetaSimple';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = @prod, @nombre = N'Prod CAT02 nomedmod', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @es_medicamento = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 11.', 1;
    ROLLBACK;

    /* ---------- 12. Sin cambio de tipo: referencia sin "dispensacion" ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat12', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat12');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 nodisp', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Producto modificado');
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 nodisp', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 3, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Producto modificado'
                         AND referencia LIKE N'%' + CAST(@prod AS NVARCHAR(20)) + N'%'
                         AND CHARINDEX(N'dispensacion', referencia) = 0)
            THROW 51000, N'FALLO CAT-02 12.', 1;
    ROLLBACK;

    /* ---------- 13. Con cambio de tipo: referencia con "anterior -> nueva" ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat13', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat13');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 disp', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @tipo_dispensacion = N'OTC';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 disp', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @tipo_dispensacion = N'RecetaSimple';
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Producto modificado'
                         AND CHARINDEX(N'OTC', referencia) > 0
                         AND CHARINDEX(N'RecetaSimple', referencia) > 0
                         AND CHARINDEX(N'->', referencia) > 0)
            THROW 51000, N'FALLO CAT-02 13.', 1;
    ROLLBACK;

    /* ---------- 14. Buscar por principio_activo ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat14', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat14');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 equiv', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @principio_activo = N'Ibuprofeno';
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        DECLARE @busq TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), categoria NVARCHAR(80), precio_venta DECIMAL(12,2), stock_minimo INT, estado NVARCHAR(12), stock_disponible INT, stock_reservado INT, id_categoria INT, tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), es_fraccionable BIT, cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4));
        DELETE @busq;
        INSERT INTO @busq
        EXEC dbo.usp_Producto_Buscar @texto = N'Ibuprofeno', @id_categoria = NULL, @solo_habilitados = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @prod)
            THROW 51000, N'FALLO CAT-02 14a: Buscar por principio_activo debe encontrar el producto.', 1;
        DELETE @busq;
        INSERT INTO @busq
        EXEC dbo.usp_Producto_Buscar @texto = NULL, @id_categoria = NULL, @solo_habilitados = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @busq WHERE id_producto = @prod AND tipo_dispensacion IS NOT NULL AND es_medicamento IS NOT NULL)
            THROW 51000, N'FALLO CAT-02 14b: Buscar debe traer las columnas nuevas.', 1;
    ROLLBACK;

    /* ---------- 15. Obtener detalle y ocultar costo sin gestionar ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat15', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat15');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 obt', @marca = N'M', @presentacion = N'P',
            @precio_costo = 7, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 8;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);

        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT02 personal', @usuario = N'CAT02_personal',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @personal = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT02_personal');

        DECLARE @obt TABLE (id_producto INT, nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(100), precio_venta DECIMAL(12,2), controla_lote BIT, stock_minimo INT, estado NVARCHAR(12), id_categoria INT, categoria NVARCHAR(80), es_fraccionable BIT, unidad_base NVARCHAR(30), tipo_dispensacion NVARCHAR(20), principio_activo NVARCHAR(120), concentracion NVARCHAR(60), forma_farmaceutica NVARCHAR(60), laboratorio NVARCHAR(100), registro_sanitario NVARCHAR(40), cadena_frio BIT, es_medicamento BIT, precio_costo DECIMAL(12,4), precio_minimo_venta DECIMAL(12,2), costo_editable BIT);
        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @prod, @id_usuario_consulta = @admin;
        IF (SELECT precio_costo FROM @obt) IS NULL
            THROW 51000, N'FALLO CAT-02 15a: admin debe ver el costo.', 1;
        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @prod, @id_usuario_consulta = @personal;
        IF (SELECT precio_costo FROM @obt) IS NOT NULL
            THROW 51000, N'FALLO CAT-02 15b: personal no debe ver el costo.', 1;
        DELETE @obt;
        INSERT INTO @obt EXEC dbo.usp_Producto_Obtener @id_producto = @prod, @id_usuario_consulta = @admin;
        IF (SELECT categoria FROM @obt) <> N'CAT02 cat15'
            THROW 51000, N'FALLO CAT-02 15c: Obtener debe incluir la categoria.', 1;
    ROLLBACK;

    /* ---------- 16. Obtener 50003 sin PRODUCTOS_CONSULTAR (usuario real) ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT02 contable', @usuario = N'CAT02_contable',
             @contrasena_cifrada = N'hash', @id_rol = @rol_contable, @id_usuario_admin = @admin;
        SET @contable = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT02_contable');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Obtener @id_producto = 1, @id_usuario_consulta = @contable;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLO CAT-02 16a.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar productos.'
            THROW 51000, N'FALLO CAT-02 16b.', 1;
    ROLLBACK;

    /* ---------- 17. Obtener 50001 inexistente ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Obtener @id_producto = 2147483647, @id_usuario_consulta = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 17a.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CAT-02 17b.', 1;
    ROLLBACK;

    /* ---------- 18. Regresion CAT-03: categoria invalida -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            DELETE @id_result;
            INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
                @nombre = N'Prod CAT02 catinv', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = 2147483647, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 18.', 1;
    ROLLBACK;

    /* ---------- 19. Regresion PRO-02: precio_minimo > precio_venta -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat19', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat19');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            DELETE @id_result;
            INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
                @nombre = N'Prod CAT02 pmin', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 5;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 19.', 1;
    ROLLBACK;
    /* ---------- 20. Registrar con NULL usa defaults ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat20', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat20');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 nulldef', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin,
            @tipo_dispensacion = NULL, @es_fraccionable = NULL, @cadena_frio = NULL, @es_medicamento = NULL;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'OTC' THROW 51000, N'FALLO CAT-02 20a.', 1;
        IF (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @prod) <> CAST(1 AS BIT) THROW 51000, N'FALLO CAT-02 20b.', 1;
        IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT) THROW 51000, N'FALLO CAT-02 20c.', 1;
        IF (SELECT cadena_frio FROM dbo.Producto WHERE id_producto = @prod) <> CAST(0 AS BIT) THROW 51000, N'FALLO CAT-02 20d.', 1;
    Rollback;

    /* ---------- 21. Modificar no fraccionable -> unidad_base NULL ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT02 cat21', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT02 cat21');
        DELETE @id_result;
        INSERT INTO @id_result(id_producto) EXEC dbo.usp_Producto_Registrar
            @nombre = N'Prod CAT02 nfrac', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @id_result);
        EXEC dbo.usp_Producto_Modificar
            @id_producto = @prod, @nombre = N'Prod CAT02 nfrac', @marca = N'M', @presentacion = N'P',
            @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin, @unidad_base = N'kg';
        IF (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @prod) IS NOT NULL
            THROW 51000, N'FALLO CAT-02 21.', 1;
    ROLLBACK;

    /* ---------- 22. Modificar id inexistente -> 50001 y sin historial ---------- */
    BEGIN TRAN;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catalogo' AND accion = N'Producto modificado');
        SET @cat = (SELECT TOP 1 id_categoria FROM dbo.Categoria WHERE estado = N'Habilitada');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar
                @id_producto = 2147483647, @nombre = N'Prod CAT02 inexist', @marca = N'M', @presentacion = N'P',
                @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
                @id_categoria = @cat,
                @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLO CAT-02 22a.', 1;
        IF ISNULL(@msg, N'') <> N'El producto no existe.'
            THROW 51000, N'FALLO CAT-02 22b.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catalogo' AND accion = N'Producto modificado') <> @hist_before
            THROW 51000, N'FALLO CAT-02 22c.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO