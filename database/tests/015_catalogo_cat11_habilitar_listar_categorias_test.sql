/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-11 (parte categorias)
   usp_Categoria_Habilitar (nuevo) y usp_Categoria_Listar con totales.

   Casos:
     1. Habilitar: categoria deshabilitada -> Habilitada + historial con el id.
     2. Habilitar sin permiso -> 50003, sin fila nueva de historial.
     3. Habilitar id inexistente -> 50001, sin fila nueva de historial.
     4. Habilitar ya habilitada -> no falla y deja historial.
     5. Listar: totales correctos (habilitados y deshabilitados) y categoria vacia con 0.
     6. Listar: categoria deshabilitada solo con @solo_habilitadas = 0; sus productos
        deshabilitados suman en total_productos pero no en total_habilitados.
     7. Listar: filtro @solo_habilitadas y orden por nombre conservados.
     8. Listar sin permiso -> 50003 (usuario real sin PRODUCTOS_CONSULTAR).

   Los CATCH internos solo capturan numero y mensaje, sin ROLLBACK.
   El CATCH exterior hace ROLLBACK y THROW. No se usa SET XACT_ABORT ON.
   Cada caso que falla va en su propio BEGIN TRAN con ROLLBACK fuera del CATCH.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @actor_sin_gestionar INT, @actor_sin_consultar INT;
DECLARE @rol_personal INT, @rol_contable INT;
DECLARE @cat INT, @cat_vacia INT, @cat_deshab INT;
DECLARE @prod_ok INT, @prod_off INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);
DECLARE @listado TABLE (id_categoria INT, nombre NVARCHAR(80), estado NVARCHAR(15), total_productos INT, total_habilitados INT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-11: no existe el usuario admin.', 1;

    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLO CAT-11: falta el rol Personal de atención.', 1;

    SET @rol_contable = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
    IF @rol_contable IS NULL THROW 51000, N'FALLO CAT-11: falta el rol Responsable contable.', 1;

    /* ---------- 1. Habilitar: deshabilitada -> Habilitada + historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 hab', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 hab');
        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @admin;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada');

        EXEC dbo.usp_Categoria_Habilitar @id_categoria = @cat, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Categoria WHERE id_categoria = @cat) <> N'Habilitada'
            THROW 51000, N'FALLO CAT-11 1a: la categoría debía quedar habilitada.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada') <= @hist_before
            THROW 51000, N'FALLO CAT-11 1b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada'
                         AND CHARINDEX(N'Categoría ' + CAST(@cat AS NVARCHAR(20)) + N': habilitada', referencia) > 0)
            THROW 51000, N'FALLO CAT-11 1c: la referencia debe contener "Categoría <id>: habilitada".', 1;
    ROLLBACK;

    /* ---------- 2. Habilitar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT11 actor hab', @usuario = N'CAT11_actor_hab',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor_sin_gestionar = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT11_actor_hab');
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 hab sin permiso', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 hab sin permiso');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Habilitar @id_categoria = @cat, @id_usuario = @actor_sin_gestionar;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAT-11 2a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-11 2b: mensaje de permiso inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada') <> @hist_before
            THROW 51000, N'FALLO CAT-11 2c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 3. Habilitar id inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @cat = 2147483647;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Habilitar @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAT-11 3a: id inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La categoría no existe.'
            THROW 51000, N'FALLO CAT-11 3b: mensaje de no existencia inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada') <> @hist_before
            THROW 51000, N'FALLO CAT-11 3c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 4. Habilitar ya habilitada -> no falla + historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 ya hab', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 ya hab');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada');

        EXEC dbo.usp_Categoria_Habilitar @id_categoria = @cat, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Categoria WHERE id_categoria = @cat) <> N'Habilitada'
            THROW 51000, N'FALLO CAT-11 4a: la categoría debía seguir habilitada.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría habilitada') <= @hist_before
            THROW 51000, N'FALLO CAT-11 4b: debía registrarse otra fila de historial.', 1;
    ROLLBACK;

    /* ---------- 5. Listar: totales correctos ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 lista A', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 lista A');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod CAT11 hab', @marca = N'M', @presentacion = N'P',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod_ok = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod CAT11 hab' AND id_categoria = @cat);
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod CAT11 off', @marca = N'M', @presentacion = N'P',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod_off = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod CAT11 off' AND id_categoria = @cat);
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod_off, @id_usuario = @admin;

        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 lista B', @id_usuario = @admin;
        SET @cat_vacia = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 lista B');

        DELETE @listado;
        INSERT INTO @listado (id_categoria, nombre, estado, total_productos, total_habilitados)
        EXEC dbo.usp_Categoria_Listar @solo_habilitadas = 0, @id_usuario_consulta = @admin;

        IF (SELECT total_productos FROM @listado WHERE id_categoria = @cat) <> 2
            THROW 51000, N'FALLO CAT-11 5a: total_productos debe ser 2.', 1;
        IF (SELECT total_habilitados FROM @listado WHERE id_categoria = @cat) <> 1
            THROW 51000, N'FALLO CAT-11 5b: total_habilitados debe ser 1.', 1;
        IF (SELECT total_productos FROM @listado WHERE id_categoria = @cat_vacia) <> 0
            THROW 51000, N'FALLO CAT-11 5c: categoría vacía debe tener total_productos 0.', 1;
        IF (SELECT total_habilitados FROM @listado WHERE id_categoria = @cat_vacia) <> 0
            THROW 51000, N'FALLO CAT-11 5d: categoría vacía debe tener total_habilitados 0.', 1;
        IF NOT ( (SELECT nombre FROM @listado WHERE id_categoria = @cat) <
                 (SELECT nombre FROM @listado WHERE id_categoria = @cat_vacia) )
            THROW 51000, N'FALLO CAT-11 5e: el orden por nombre no se conserva.', 1;
    ROLLBACK;

    /* ---------- 6. Listar: categoria deshabilitada solo con solo_habilitadas=0 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT11 deshab', @id_usuario = @admin;
        SET @cat_deshab = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT11 deshab');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod CAT11 deshab hab', @marca = N'M', @presentacion = N'P',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat_deshab, @id_usuario = @admin;
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod CAT11 deshab off', @marca = N'M', @presentacion = N'P',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat_deshab, @id_usuario = @admin;
        SET @prod_off = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod CAT11 deshab off' AND id_categoria = @cat_deshab);
        EXEC dbo.usp_Producto_Deshabilitar @id_producto = @prod_off, @id_usuario = @admin;
        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat_deshab, @id_usuario = @admin;

        DELETE @listado;
        INSERT INTO @listado (id_categoria, nombre, estado, total_productos, total_habilitados)
        EXEC dbo.usp_Categoria_Listar @solo_habilitadas = 1, @id_usuario_consulta = @admin;
        IF EXISTS (SELECT 1 FROM @listado WHERE id_categoria = @cat_deshab)
            THROW 51000, N'FALLO CAT-11 6a: la categoría deshabilitada no debe aparecer con solo_habilitadas=1.', 1;

        DELETE @listado;
        INSERT INTO @listado (id_categoria, nombre, estado, total_productos, total_habilitados)
        EXEC dbo.usp_Categoria_Listar @solo_habilitadas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @listado WHERE id_categoria = @cat_deshab)
            THROW 51000, N'FALLO CAT-11 6b: la categoría deshabilitada debe aparecer con solo_habilitadas=0.', 1;
        IF (SELECT total_productos FROM @listado WHERE id_categoria = @cat_deshab) <> 2
            THROW 51000, N'FALLO CAT-11 6c: total_productos debe incluir los deshabilitados.', 1;
        IF (SELECT total_habilitados FROM @listado WHERE id_categoria = @cat_deshab) <> 1
            THROW 51000, N'FALLO CAT-11 6d: total_habilitados no debe contar los deshabilitados.', 1;
    ROLLBACK;

    /* ---------- 7. Listar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT11 actor listar', @usuario = N'CAT11_actor_listar',
             @contrasena_cifrada = N'hash', @id_rol = @rol_contable, @id_usuario_admin = @admin;
        SET @actor_sin_consultar = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT11_actor_listar');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Listar @solo_habilitadas = 0, @id_usuario_consulta = @actor_sin_consultar;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAT-11 7a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar productos.'
            THROW 51000, N'FALLO CAT-11 7b: mensaje de permiso inesperado.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-11';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
