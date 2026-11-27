/* =====================================================================
   FARMACIA MAMAN - Prueba CAT-10 (parte categorias)
   usp_Categoria_Registrar / Modificar / Deshabilitar dejan historial
   en HistorialActividad (modulo Catalogo) con el id en la referencia.

   Casos:
     1. Registrar: devuelve id_categoria y deja fila con "Categoria <id>: <nombre>".
     2. Registrar con "%": la referencia contiene "Cuidado 100% natural" tal cual.
     3. Registrar duplicado -> 50001, sin fila nueva de historial.
     4. Registrar sin permiso -> 50003, sin fila nueva de historial.
     5. Modificar: deja "Categoria <id>: <anterior> -> <nuevo>".
     6. Modificar duplicado -> 50001, sin fila nueva de historial.
     7. Modificar id inexistente -> 50001, sin fila nueva de historial.
     8. Modificar sin permiso -> 50003, sin fila nueva de historial.
     9. Deshabilitar: deja "Categoria <id>: deshabilitada".
    10. Deshabilitar ya deshabilitada: no falla y deja historial.
    11. Deshabilitar id inexistente -> 50001, sin fila nueva de historial.
    12. Deshabilitar sin permiso -> 50003, sin fila nueva de historial.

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

DECLARE @admin INT, @actor INT, @rol_personal INT;
DECLARE @cat INT, @cat_otra INT, @cat_pct INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400), @id_devuelto INT;
DECLARE @nombre_pct NVARCHAR(80) = N'Cuidado 100% natural';
DECLARE @id_result TABLE(id_categoria INT);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAT-10: no existe el usuario admin.', 1;

    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLO CAT-10: falta el rol Personal de atención.', 1;

    /* ---------- 1. Registrar: result set id_categoria + historial ---------- */
    BEGIN TRAN;
        DELETE @id_result;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada');

        INSERT INTO @id_result(id_categoria)
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 reg', @id_usuario = @admin;

        SET @id_devuelto = (SELECT TOP 1 id_categoria FROM @id_result);
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 reg');

        IF @id_devuelto IS NULL OR @id_devuelto <> @cat
            THROW 51000, N'FALLO CAT-10 1a: el result set debe devolver el id_categoria creado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada') <= @hist_before
            THROW 51000, N'FALLO CAT-10 1b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada'
                         AND CHARINDEX(N'Categoría ' + CAST(@cat AS NVARCHAR(20)) + N': CAT10 reg', referencia) > 0)
            THROW 51000, N'FALLO CAT-10 1c: la referencia debe contener "Categoría <id>: <nombre>".', 1;
    ROLLBACK;

    /* ---------- 2. Registrar con %: sin %% en la referencia ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = @nombre_pct, @id_usuario = @admin;
        SET @cat_pct = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = @nombre_pct);

        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada'
                         AND CHARINDEX(@nombre_pct, referencia) > 0)
            THROW 51000, N'FALLO CAT-10 2: la referencia debe contener el nombre con % tal cual.', 1;
    ROLLBACK;

    /* ---------- 3. Registrar duplicado -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 dup', @id_usuario = @admin;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 dup', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAT-10 3a: duplicado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'Ya existe una categoría con ese nombre.'
            THROW 51000, N'FALLO CAT-10 3b: mensaje de duplicado inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 3c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 4. Registrar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT10 actor reg', @usuario = N'CAT10_actor_reg',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT10_actor_reg');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 sin permiso reg', @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAT-10 4a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-10 4b: mensaje de permiso inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría registrada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 4c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 5. Modificar: anterior -> nuevo + historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 antes', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 antes');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada');

        EXEC dbo.usp_Categoria_Modificar @id_categoria = @cat, @nombre = N'CAT10 despues', @id_usuario = @admin;

        IF (SELECT nombre FROM dbo.Categoria WHERE id_categoria = @cat) <> N'CAT10 despues'
            THROW 51000, N'FALLO CAT-10 5a: el nombre no se modificó.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada') <= @hist_before
            THROW 51000, N'FALLO CAT-10 5b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada'
                         AND CHARINDEX(N'Categoría ' + CAST(@cat AS NVARCHAR(20)) + N': CAT10 antes -> CAT10 despues', referencia) > 0)
            THROW 51000, N'FALLO CAT-10 5c: la referencia debe contener el nombre anterior y el nuevo.', 1;
    ROLLBACK;

    /* ---------- 6. Modificar duplicado -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 original', @id_usuario = @admin;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 otra', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 original');
        SET @cat_otra = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 otra');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Modificar @id_categoria = @cat_otra, @nombre = N'CAT10 original', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAT-10 6a: duplicado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'Ya existe una categoría con ese nombre.'
            THROW 51000, N'FALLO CAT-10 6b: mensaje de duplicado inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 6c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 7. Modificar id inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @cat = 2147483647;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Modificar @id_categoria = @cat, @nombre = N'CAT10 inexistente', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAT-10 7a: id inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La categoría no existe.'
            THROW 51000, N'FALLO CAT-10 7b: mensaje de no existencia inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 7c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 8. Modificar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT10 actor mod', @usuario = N'CAT10_actor_mod',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT10_actor_mod');
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 mod sin permiso', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 mod sin permiso');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Modificar @id_categoria = @cat, @nombre = N'CAT10 modificado por actor', @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAT-10 8a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-10 8b: mensaje de permiso inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría modificada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 8c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 9. Deshabilitar: historial con el id ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 deshab', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 deshab');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada');

        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Categoria WHERE id_categoria = @cat) <> N'Deshabilitada'
            THROW 51000, N'FALLO CAT-10 9a: la categoría debía quedar deshabilitada.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada') <= @hist_before
            THROW 51000, N'FALLO CAT-10 9b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada'
                         AND CHARINDEX(N'Categoría ' + CAST(@cat AS NVARCHAR(20)) + N': deshabilitada', referencia) > 0)
            THROW 51000, N'FALLO CAT-10 9c: la referencia debe contener "Categoría <id>: deshabilitada".', 1;
    ROLLBACK;

    /* ---------- 10. Deshabilitar ya deshabilitada: no falla ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 ya deshab', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 ya deshab');

        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @admin;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada');

        EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @admin;

        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada') <= @hist_before
            THROW 51000, N'FALLO CAT-10 10: deshabilitar de nuevo debía dejar otra fila de historial.', 1;
    ROLLBACK;

    /* ---------- 11. Deshabilitar id inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @cat = 2147483647;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAT-10 11a: id inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La categoría no existe.'
            THROW 51000, N'FALLO CAT-10 11b: mensaje de no existencia inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 11c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- 12. Deshabilitar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAT10 actor des', @usuario = N'CAT10_actor_des',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAT10_actor_des');
        EXEC dbo.usp_Categoria_Registrar @nombre = N'CAT10 des sin permiso', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CAT10 des sin permiso');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Categoria_Deshabilitar @id_categoria = @cat, @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAT-10 12a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para gestionar productos.'
            THROW 51000, N'FALLO CAT-10 12b: mensaje de permiso inesperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Catálogo' AND accion = N'Categoría deshabilitada') <> @hist_before
            THROW 51000, N'FALLO CAT-10 12c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS CAT-10';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
