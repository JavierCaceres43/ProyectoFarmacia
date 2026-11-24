/* =====================================================================
   FARMACIA MAMAN - Prueba SEG-06
   Perfil propio, permisos efectivos, roles, sesion y filtros de historial;
   cambio propio normal/forzado y restablecimiento por administradora.

   Cada caso usa BEGIN TRAN ... ROLLBACK. Los CATCH internos solamente
   capturan ERROR_NUMBER/ERROR_MESSAGE; el rollback siempre esta fuera del
   CATCH y el CATCH exterior revierte y relanza. SET XACT_ABORT OFF.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

CREATE TABLE #Perfil(
    id_usuario INT NOT NULL,
    nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL,
    usuario NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    estado NVARCHAR(15) COLLATE DATABASE_DEFAULT NOT NULL,
    id_rol INT NOT NULL,
    rol NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL
);
CREATE TABLE #Permisos(nombre NVARCHAR(60) COLLATE DATABASE_DEFAULT NOT NULL);
CREATE TABLE #Roles(
    orden INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    id_rol INT NOT NULL,
    nombre NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL
);
CREATE TABLE #Sesion(minutos_inactividad INT NOT NULL);
CREATE TABLE #Filtros(
    tipo NVARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL,
    valor NVARCHAR(200) COLLATE DATABASE_DEFAULT NOT NULL,
    id_usuario INT NULL,
    modulo NVARCHAR(40) COLLATE DATABASE_DEFAULT NULL
);

DECLARE @admin INT, @rol_admin INT, @rol_personal INT, @rol_contable INT;
DECLARE @usuario INT, @actor INT, @contable INT;
DECLARE @login NVARCHAR(50), @esperado NVARCHAR(200), @minutos INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist_before INT;
DECLARE @nombre_original NVARCHAR(100), @hash_original NVARCHAR(255), @bit_original BIT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin' AND estado = N'Habilitado');
    SET @rol_admin = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    SET @rol_contable = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
    IF @admin IS NULL OR @rol_admin IS NULL OR @rol_personal IS NULL OR @rol_contable IS NULL
        THROW 51000, N'FALLÓ SEG-06: faltan el usuario admin o los roles sembrados.', 1;
    IF dbo.fn_TienePermiso(@admin, N'ROLES_GESTIONAR') <> 1 OR dbo.fn_TienePermiso(@admin, N'USUARIOS_GESTIONAR') <> 1
        THROW 51000, N'FALLÓ SEG-06: admin no tiene los permisos administrativos requeridos.', 1;

    /* ---------- Caso 1: perfil propio sin permiso administrativo ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_perfil';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 perfil', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        IF dbo.fn_TienePermiso(@usuario, N'USUARIOS_GESTIONAR') <> 0
            THROW 51000, N'FALLÓ SEG-06 1a: el usuario de prueba no debe gestionar usuarios.', 1;

        DELETE #Perfil;
        INSERT #Perfil(id_usuario, nombre, usuario, estado, id_rol, rol)
        EXEC dbo.usp_Usuario_ObtenerPerfil @id_usuario_consulta = @usuario;
        IF (SELECT COUNT(*) FROM #Perfil) <> 1
            THROW 51000, N'FALLÓ SEG-06 1b: el perfil propio debía devolver una fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #Perfil
                       WHERE id_usuario = @usuario AND nombre = N'SEG06 perfil' AND usuario = @login
                         AND estado = N'Habilitado' AND id_rol = @rol_personal
                         AND rol = N'Personal de atención')
            THROW 51000, N'FALLÓ SEG-06 1c: los datos del perfil propio no son los esperados.', 1;
    ROLLBACK;

    /* ---------- Caso 2: actualizar perfil propio y registrar historial ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_actualizar';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 nombre anterior', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Seguridad' AND accion = N'Perfil actualizado' AND id_usuario = @usuario);

        EXEC dbo.usp_Usuario_ActualizarPerfil
            @id_usuario = @usuario, @nombre = N'SEG06 nombre actualizado', @id_usuario_actor = @usuario;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @usuario AND nombre = N'SEG06 nombre actualizado')
            THROW 51000, N'FALLÓ SEG-06 2a: no se actualizó el nombre propio.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Seguridad' AND accion = N'Perfil actualizado' AND id_usuario = @usuario) <> @hist_before + 1
            THROW 51000, N'FALLÓ SEG-06 2b: no se registró una única actualización de perfil.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Seguridad' AND accion = N'Perfil actualizado'
                         AND referencia = CONCAT(N'Usuario ', CAST(@usuario AS NVARCHAR(10))))
            THROW 51000, N'FALLÓ SEG-06 2c: la referencia del historial no es Usuario <id>.', 1;
    ROLLBACK;

    /* ---------- Caso 3: impedir actualizar el perfil de otro (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_actor_ajeno';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 actor ajeno', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @actor = SCOPE_IDENTITY();
        SET @nombre_original = (SELECT nombre FROM dbo.Usuario WHERE id_usuario = @admin);
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Seguridad' AND accion = N'Perfil actualizado'
                              AND referencia = CONCAT(N'Usuario ', CAST(@admin AS NVARCHAR(10))));

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_ActualizarPerfil
                @id_usuario = @admin, @nombre = N'Nombre ajeno prohibido', @id_usuario_actor = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 3a: actualizar a otro debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'Solo el propio usuario puede actualizar su perfil.'
            THROW 51000, N'FALLÓ SEG-06 3b: el mensaje de actualización ajena no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin AND nombre = @nombre_original)
            THROW 51000, N'FALLÓ SEG-06 3c: se modificó el nombre de otro usuario.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Seguridad' AND accion = N'Perfil actualizado'
              AND referencia = CONCAT(N'Usuario ', CAST(@admin AS NVARCHAR(10)))) <> @hist_before
            THROW 51000, N'FALLÓ SEG-06 3d: se registró historial de una actualización rechazada.', 1;

    /* ---------- Caso 4: nombre vacío (50001) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_nombre_vacio';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 nombre válido', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_ActualizarPerfil @id_usuario = @usuario, @nombre = N'   ', @id_usuario_actor = @usuario;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001
            THROW 51000, N'FALLÓ SEG-06 4a: nombre vacío debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El nombre es obligatorio y no puede superar 100 caracteres.'
            THROW 51000, N'FALLÓ SEG-06 4b: el mensaje de nombre vacío no es el esperado.', 1;

    /* ---------- Caso 5: perfil de usuario deshabilitado (50001) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_perfil_disabled';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 deshabilitado', @login, N'HASH_SEG06', N'Deshabilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_ActualizarPerfil
                @id_usuario = @usuario, @nombre = N'No debe cambiar', @id_usuario_actor = @usuario;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001
            THROW 51000, N'FALLÓ SEG-06 5a: usuario deshabilitado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'Usuario inexistente o deshabilitado.'
            THROW 51000, N'FALLÓ SEG-06 5b: el mensaje de usuario deshabilitado no es el esperado.', 1;

    /* ---------- Caso 6: permisos efectivos propios sin USUARIOS_GESTIONAR ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_permisos';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 permisos', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        DELETE #Permisos;
        INSERT #Permisos(nombre) EXEC dbo.usp_Usuario_ListarPermisos @id_usuario_consulta = @usuario;

        IF EXISTS (SELECT nombre FROM #Permisos
                   EXCEPT SELECT p.nombre FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
                   WHERE rp.id_rol = @rol_personal)
            THROW 51000, N'FALLÓ SEG-06 6a: se devolvió un permiso ajeno al rol.', 1;
        IF EXISTS (SELECT p.nombre FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
                   WHERE rp.id_rol = @rol_personal
                   EXCEPT SELECT nombre FROM #Permisos)
            THROW 51000, N'FALLÓ SEG-06 6b: faltan permisos efectivos del rol.', 1;
        IF EXISTS (SELECT 1 FROM #Permisos WHERE nombre = N'USUARIOS_GESTIONAR')
            THROW 51000, N'FALLÓ SEG-06 6c: el usuario sin permiso administrativo recibió USUARIOS_GESTIONAR.', 1;
    ROLLBACK;

    /* ---------- Caso 7: usuario deshabilitado no lista permisos (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_permisos_disabled';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 permisos deshabilitado', @login, N'HASH_SEG06', N'Deshabilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_ListarPermisos @id_usuario_consulta = @usuario;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        ROLLBACK;
        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 7a: usuario deshabilitado debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'Usuario inexistente o deshabilitado.'
            THROW 51000, N'FALLÓ SEG-06 7b: el mensaje de permisos deshabilitados no es el esperado.', 1;

    /* ---------- Caso 8: roles con permiso, columnas reales y orden ---------- */
    BEGIN TRAN;
        DELETE #Roles;
        INSERT #Roles(id_rol, nombre) EXEC dbo.usp_Rol_Listar @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #Roles) <> (SELECT COUNT(*) FROM dbo.Rol)
            THROW 51000, N'FALLÓ SEG-06 8a: no se listaron todos los roles.', 1;
        IF EXISTS (SELECT id_rol, nombre FROM #Roles EXCEPT SELECT id_rol, nombre FROM dbo.Rol)
            THROW 51000, N'FALLÓ SEG-06 8b: se devolvió un rol ajeno o una columna inventada.', 1;
        IF EXISTS (SELECT id_rol, nombre FROM dbo.Rol EXCEPT SELECT id_rol, nombre FROM #Roles)
            THROW 51000, N'FALLÓ SEG-06 8c: falta un rol en el listado.', 1;
        IF EXISTS (SELECT 1 FROM (SELECT nombre, LAG(nombre) OVER (ORDER BY orden) AS anterior FROM #Roles) x
                   WHERE anterior IS NOT NULL AND nombre < anterior)
            THROW 51000, N'FALLÓ SEG-06 8d: los roles no están ordenados por nombre.', 1;
    ROLLBACK;

    /* ---------- Caso 9: roles sin ROLES_GESTIONAR (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_roles_sin_permiso';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 roles sin permiso', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @actor = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Rol_Listar @id_usuario_consulta = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        ROLLBACK;
        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 9a: usuario sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para ver los roles.'
            THROW 51000, N'FALLÓ SEG-06 9b: el mensaje de roles sin permiso no es el esperado.', 1;

    /* ---------- Caso 10: parámetro de sesión sin PARAMETROS_GESTIONAR ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_sesion';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 sesion', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        IF dbo.fn_TienePermiso(@usuario, N'PARAMETROS_GESTIONAR') <> 0
            THROW 51000, N'FALLÓ SEG-06 10a: el usuario de prueba no debe gestionar parámetros.', 1;
        SET @minutos = dbo.fn_ParametroInt(N'MINUTOS_INACTIVIDAD', 15);
        DELETE #Sesion;
        INSERT #Sesion(minutos_inactividad) EXEC dbo.usp_Parametro_ObtenerSesion @id_usuario_consulta = @usuario;
        IF (SELECT COUNT(*) FROM #Sesion) <> 1 OR (SELECT minutos_inactividad FROM #Sesion) <> @minutos
            THROW 51000, N'FALLÓ SEG-06 10b: MINUTOS_INACTIVIDAD no coincide con fn_ParametroInt.', 1;
    ROLLBACK;

    /* ---------- Caso 11: sesión sin usuario habilitado (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_sesion_disabled';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 sesion deshabilitada', @login, N'HASH_SEG06', N'Deshabilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Parametro_ObtenerSesion @id_usuario_consulta = @usuario;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        ROLLBACK;
        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 11a: usuario deshabilitado debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'Usuario inexistente o deshabilitado.'
            THROW 51000, N'FALLÓ SEG-06 11b: el mensaje de sesión deshabilitada no es el esperado.', 1;

    /* ---------- Caso 12: filtros con HISTORIAL_VER, sin USUARIOS_GESTIONAR ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_filtro_usuario';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 filtro usuario', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 contable', N'SEG06_contable', N'HASH_SEG06', N'Habilitado', 1, @rol_contable);
        SET @contable = SCOPE_IDENTITY();
        IF dbo.fn_TienePermiso(@contable, N'HISTORIAL_VER') <> 1 OR dbo.fn_TienePermiso(@contable, N'USUARIOS_GESTIONAR') <> 0
            THROW 51000, N'FALLÓ SEG-06 12a: permisos del actor de historial incorrectos.', 1;

        EXEC dbo.usp_Historial_Registrar @id_usuario = @usuario, @modulo = N'Seguridad', @accion = N'SEG06 filtro A', @referencia = NULL;
        EXEC dbo.usp_Historial_Registrar @id_usuario = @usuario, @modulo = N'Ventas', @accion = N'SEG06 filtro B', @referencia = NULL;
        EXEC dbo.usp_Historial_Registrar @id_usuario = @contable, @modulo = N'Ventas', @accion = N'SEG06 filtro C', @referencia = NULL;

        DELETE #Filtros;
        INSERT #Filtros(tipo, valor, id_usuario, modulo)
        EXEC dbo.usp_Historial_ConsultarFiltros @id_usuario_consulta = @contable;
        SET @esperado = CONCAT(CAST(@usuario AS NVARCHAR(10)), N' - ', N'SEG06 filtro usuario', N' (', @login, N')');
        IF NOT EXISTS (SELECT 1 FROM #Filtros WHERE tipo = N'usuario' AND valor = @esperado AND id_usuario = @usuario AND modulo IS NULL)
            THROW 51000, N'FALLÓ SEG-06 12b: falta el filtro de usuario concatenado de forma segura.', 1;
        IF NOT EXISTS (SELECT 1 FROM #Filtros f JOIN dbo.Usuario u ON u.id_usuario = @admin
                       WHERE f.tipo = N'usuario'
                         AND f.valor = CONVERT(NVARCHAR(200), CONCAT(CAST(u.id_usuario AS NVARCHAR(10)), N' - ', u.nombre, N' (', u.usuario, N')')))
            THROW 51000, N'FALLÓ SEG-06 12c: falta el filtro del usuario admin.', 1;
        IF (SELECT COUNT(*) FROM #Filtros WHERE tipo = N'modulo' AND valor = N'Seguridad') <> 1
            THROW 51000, N'FALLÓ SEG-06 12d: falta o está duplicado el módulo Seguridad.', 1;
        IF (SELECT COUNT(*) FROM #Filtros WHERE tipo = N'modulo' AND valor = N'Ventas') <> 1
            THROW 51000, N'FALLÓ SEG-06 12e: el módulo Ventas debe aparecer una sola vez.', 1;
        IF EXISTS (SELECT tipo, valor FROM #Filtros GROUP BY tipo, valor HAVING COUNT(*) > 1)
            THROW 51000, N'FALLÓ SEG-06 12f: el recordset de filtros contiene duplicados.', 1;
    ROLLBACK;

    /* ---------- Caso 13: filtros sin HISTORIAL_VER (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_filtro_sin_permiso';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 filtro sin permiso', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @actor = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Historial_ConsultarFiltros @id_usuario_consulta = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        ROLLBACK;
        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 13a: usuario sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para ver el historial.'
            THROW 51000, N'FALLÓ SEG-06 13b: el mensaje de filtros sin permiso no es el esperado.', 1;

    /* ---------- Caso 14: cambio propio normal deja debe_cambiar_clave = 0 ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_clave_propia';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 clave propia', @login, N'HASH_SEG06_ORIGINAL', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE id_usuario = @usuario AND accion = N'Cambio de contraseña'
                              AND referencia = CAST(@usuario AS NVARCHAR(10)));

        EXEC dbo.usp_Usuario_CambiarContrasena
            @id_usuario = @usuario, @nueva_hash = N'HASH_SEG06_PROPIO', @id_usuario_actor = @usuario;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @usuario
                       AND contrasena_cifrada = N'HASH_SEG06_PROPIO' AND debe_cambiar_clave = 0)
            THROW 51000, N'FALLÓ SEG-06 14a: el cambio propio normal no dejó debe_cambiar_clave en 0.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE id_usuario = @usuario AND accion = N'Cambio de contraseña'
              AND referencia = CAST(@usuario AS NVARCHAR(10))) <> @hist_before + 1
            THROW 51000, N'FALLÓ SEG-06 14b: falta el historial del cambio propio.', 1;
    ROLLBACK;

    /* ---------- Caso 15: cambio propio forzado deja debe_cambiar_clave = 1 ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_clave_forzada';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 clave forzada', @login, N'HASH_SEG06_ORIGINAL', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE id_usuario = @usuario AND accion = N'Cambio de contraseña'
                              AND referencia = CAST(@usuario AS NVARCHAR(10)));

        EXEC dbo.usp_Usuario_CambiarContrasena
            @id_usuario = @usuario, @nueva_hash = N'HASH_SEG06_FORZADO', @id_usuario_actor = @usuario, @forzar_cambio = 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @usuario
                       AND contrasena_cifrada = N'HASH_SEG06_FORZADO' AND debe_cambiar_clave = 1)
            THROW 51000, N'FALLÓ SEG-06 15a: el cambio propio forzado no dejó debe_cambiar_clave en 1.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE id_usuario = @usuario AND accion = N'Cambio de contraseña'
              AND referencia = CAST(@usuario AS NVARCHAR(10))) <> @hist_before + 1
            THROW 51000, N'FALLÓ SEG-06 15b: falta el historial del cambio propio forzado.', 1;
    ROLLBACK;

    /* ---------- Caso 16: restablecimiento por admin deja debe_cambiar_clave = 1 ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_clave_admin';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 clave admin', @login, N'HASH_SEG06_ORIGINAL', N'Habilitado', 0, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE id_usuario = @admin AND accion = N'Restablecimiento de contraseña'
                              AND referencia = CAST(@usuario AS NVARCHAR(10)));

        EXEC dbo.usp_Usuario_CambiarContrasena
            @id_usuario = @usuario, @nueva_hash = N'HASH_SEG06_ADMIN', @id_usuario_actor = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @usuario
                       AND contrasena_cifrada = N'HASH_SEG06_ADMIN' AND debe_cambiar_clave = 1)
            THROW 51000, N'FALLÓ SEG-06 16a: el restablecimiento por admin no dejó debe_cambiar_clave en 1.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE id_usuario = @admin AND accion = N'Restablecimiento de contraseña'
              AND referencia = CAST(@usuario AS NVARCHAR(10))) <> @hist_before + 1
            THROW 51000, N'FALLÓ SEG-06 16b: falta el historial del restablecimiento.', 1;
    ROLLBACK;

    /* ---------- Caso 17: hash vacío (50001), sin cambio ni historial ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_hash_vacio';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 hash vacío', @login, N'HASH_SEG06_ORIGINAL', N'Habilitado', 1, @rol_personal);
        SET @usuario = SCOPE_IDENTITY();
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE id_usuario = @usuario);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_CambiarContrasena
                @id_usuario = @usuario, @nueva_hash = N'   ', @id_usuario_actor = @usuario;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @n <> 50001
            THROW 51000, N'FALLÓ SEG-06 17a: hash vacío debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La contraseña no puede estar vacía.'
            THROW 51000, N'FALLÓ SEG-06 17b: el mensaje de hash vacío no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @usuario
                       AND contrasena_cifrada = N'HASH_SEG06_ORIGINAL' AND debe_cambiar_clave = 1)
            THROW 51000, N'FALLÓ SEG-06 17c: el hash vacío modificó la contraseña o el indicador.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE id_usuario = @usuario) <> @hist_before
            THROW 51000, N'FALLÓ SEG-06 17d: el hash vacío registró historial.', 1;
        ROLLBACK;

    /* ---------- Caso 18: cambio de otra persona sin permiso (50003) ---------- */
    BEGIN TRAN;
        SET @login = N'SEG06_clave_sin_permiso';
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, debe_cambiar_clave, id_rol)
        VALUES (N'SEG06 clave sin permiso', @login, N'HASH_SEG06', N'Habilitado', 1, @rol_personal);
        SET @actor = SCOPE_IDENTITY();
        SELECT @hash_original = contrasena_cifrada, @bit_original = debe_cambiar_clave FROM dbo.Usuario WHERE id_usuario = @admin;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE id_usuario = @admin);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Usuario_CambiarContrasena
                @id_usuario = @admin, @nueva_hash = N'HASH_NO_AUTORIZADO', @id_usuario_actor = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @n <> 50003
            THROW 51000, N'FALLÓ SEG-06 18a: cambio ajeno sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'Solo el propio usuario o quien gestiona usuarios puede cambiar la contraseña.'
            THROW 51000, N'FALLÓ SEG-06 18b: el mensaje de cambio ajeno no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin
                       AND contrasena_cifrada = @hash_original AND debe_cambiar_clave = @bit_original)
            THROW 51000, N'FALLÓ SEG-06 18c: un actor sin permiso modificó la clave de admin.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE id_usuario = @admin) <> @hist_before
            THROW 51000, N'FALLÓ SEG-06 18d: un cambio rechazado registró historial.', 1;
        ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS SEG-06';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
