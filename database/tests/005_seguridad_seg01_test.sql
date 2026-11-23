/* =====================================================================
   FARMACIA MAMAN - Prueba SEG-01
   usp_Usuario_Modificar no debe dejar al sistema sin ningun usuario
   Habilitado con USUARIOS_GESTIONAR. Mismo patron que
   usp_Rol_AsignarPermisos: SET XACT_ABORT ON en el procedimiento,
   BEGIN TRAN, UPDATE, comprobar, COMMIT.

   Casos:
     1. Con dos administradoras habilitadas, cambiar el rol de una: funciona.
     2. Cambiar solo el nombre de la unica administradora (mismo rol): funciona.
     3. Cambiar el rol de un usuario que no es administrador: funciona.
     4. Con una sola administradora, cambiarle el rol a "Personal de atencion":
        falla con 50001 y ni el rol ni el nombre cambian.
     5. Con una administradora habilitada y otra deshabilitada, cambiarle el
        rol a la habilitada: falla con 50001 y ni el rol ni el nombre cambian.
     6. Usuario inexistente: 50001 "El usuario no existe."
     7. Actor sin USUARIOS_GESTIONAR: 50003.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   Los CATCH internos solo capturan el error; el CATCH exterior revierte
   y relanza. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @admin2 INT, @normal INT, @id_inexistente INT;
DECLARE @rol_admin INT, @rol_personal INT, @actor_sin_permiso INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @admin_nombre NVARCHAR(100), @admin_rol INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ SEG-01: no existe el usuario admin.', 1;

    SET @rol_admin = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_admin IS NULL OR @rol_personal IS NULL THROW 51000, N'FALLÓ SEG-01: faltan roles sembrados.', 1;

    /* ---------- Caso 1: dos administradoras habilitadas, cambiar rol de una ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'SEG01 admin2', @usuario = N'SEG01_admin2',
             @contrasena_cifrada = N'hash', @id_rol = @rol_admin, @id_usuario_admin = @admin;
        SET @admin2 = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'SEG01_admin2');
        IF @admin2 IS NULL THROW 51000, N'FALLÓ SEG-01 1a: no se pudo crear la segunda administradora.', 1;

        -- precondicion: dos administradoras habilitadas
        IF (SELECT COUNT(*) FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1) <> 2
            THROW 51000, N'FALLÓ SEG-01 1b: precondicion de dos administradoras habilitadas no se cumple.', 1;

        EXEC dbo.usp_Usuario_Modificar @id_usuario = @admin2, @nombre = N'SEG01 admin2 mod', @id_rol = @rol_personal, @id_usuario_admin = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin2 AND id_rol = @rol_personal AND nombre = N'SEG01 admin2 mod')
            THROW 51000, N'FALLÓ SEG-01 1c: con dos administradoras, el cambio de rol debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 2: cambiar solo el nombre de la unica administradora (mismo rol) ---------- */
    BEGIN TRAN;
        SET @admin_nombre = (SELECT nombre FROM dbo.Usuario WHERE id_usuario = @admin);
        SET @admin_rol = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario = @admin);

        EXEC dbo.usp_Usuario_Modificar @id_usuario = @admin, @nombre = N'Admin SEG01 solo nombre', @id_rol = @admin_rol, @id_usuario_admin = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin AND nombre = N'Admin SEG01 solo nombre' AND id_rol = @admin_rol)
            THROW 51000, N'FALLÓ SEG-01 2: cambiar solo el nombre de la unica administradora debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 3: cambiar el rol de un usuario que no es administrador ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'SEG01 normal', @usuario = N'SEG01_normal',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @normal = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'SEG01_normal');
        IF @normal IS NULL THROW 51000, N'FALLÓ SEG-01 3a: no se pudo crear el usuario no administrador.', 1;

        EXEC dbo.usp_Usuario_Modificar @id_usuario = @normal, @nombre = N'SEG01 normal mod', @id_rol = @rol_admin, @id_usuario_admin = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @normal AND id_rol = @rol_admin AND nombre = N'SEG01 normal mod')
            THROW 51000, N'FALLÓ SEG-01 3b: cambiar el rol de un usuario no administrador debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 4: una sola administradora, cambiarle el rol -> 50001 ---------- */
    BEGIN TRAN;
        IF (SELECT COUNT(*) FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1) <> 1
            THROW 51000, N'FALLÓ SEG-01 4a: precondicion de una sola administradora habilitada no se cumple.', 1;

        SET @admin_nombre = (SELECT nombre FROM dbo.Usuario WHERE id_usuario = @admin);
        SET @admin_rol = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario = @admin);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_Modificar @id_usuario = @admin, @nombre = N'Nombre que no debe quedar', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ SEG-01 4b: con una sola administradora debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.'
            THROW 51000, N'FALLÓ SEG-01 4c: el mensaje de error no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin AND id_rol = @admin_rol AND nombre = @admin_nombre)
            THROW 51000, N'FALLÓ SEG-01 4d: el rol o el nombre cambiaron pese al error.', 1;

    /* ---------- Caso 5: una habilitada y otra deshabilitada, cambiar la habilitada -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'SEG01 admin3', @usuario = N'SEG01_admin3',
             @contrasena_cifrada = N'hash', @id_rol = @rol_admin, @id_usuario_admin = @admin;
        SET @admin2 = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'SEG01_admin3');
        IF @admin2 IS NULL THROW 51000, N'FALLÓ SEG-01 5a: no se pudo crear la segunda administradora.', 1;

        EXEC dbo.usp_Usuario_Deshabilitar @id_usuario = @admin2, @id_usuario_admin = @admin;

        -- precondicion: una habilitada y otra deshabilitada con USUARIOS_GESTIONAR
        IF (SELECT COUNT(*) FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1) <> 1
            THROW 51000, N'FALLÓ SEG-01 5b: precondicion de una administradora habilitada no se cumple.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.id_usuario = @admin2 AND u.estado = N'Deshabilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 0)
            THROW 51000, N'FALLÓ SEG-01 5c: la segunda administradora no quedó deshabilitada.', 1;

        SET @admin_nombre = (SELECT nombre FROM dbo.Usuario WHERE id_usuario = @admin);
        SET @admin_rol = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario = @admin);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_Modificar @id_usuario = @admin, @nombre = N'Nombre que no debe quedar', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ SEG-01 5d: con una administradora habilitada y otra deshabilitada debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.'
            THROW 51000, N'FALLÓ SEG-01 5e: el mensaje de error no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin AND id_rol = @admin_rol AND nombre = @admin_nombre)
            THROW 51000, N'FALLÓ SEG-01 5f: el rol o el nombre cambiaron pese al error.', 1;

    /* ---------- Caso 6: usuario inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @id_inexistente = (SELECT MAX(id_usuario) + 1000 FROM dbo.Usuario);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_Modificar @id_usuario = @id_inexistente, @nombre = N'x', @id_rol = @rol_admin, @id_usuario_admin = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ SEG-01 6a: usuario inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El usuario no existe.'
            THROW 51000, N'FALLÓ SEG-01 6b: el mensaje de usuario inexistente no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 7: actor sin USUARIOS_GESTIONAR -> 50003 ---------- */
    BEGIN TRAN;
        -- crear un usuario sin permiso para gestionar usuarios (Personal de atencion)
        EXEC dbo.usp_Usuario_Registrar @nombre = N'SEG01 actor', @usuario = N'SEG01_actor',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor_sin_permiso = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'SEG01_actor');
        IF @actor_sin_permiso IS NULL THROW 51000, N'FALLÓ SEG-01 7a: no se pudo crear el actor sin permiso.', 1;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_Modificar @id_usuario = @admin, @nombre = N'x', @id_rol = @rol_admin, @id_usuario_admin = @actor_sin_permiso;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ SEG-01 7b: actor sin permiso debía fallar con 50003.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS SEG-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO