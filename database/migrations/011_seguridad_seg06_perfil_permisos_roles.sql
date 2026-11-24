USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

/* ============================================================
   Migracion 011: SEG-06 - perfil propio, permisos efectivos,
   roles, parametro de sesion y filtros del historial.
   ============================================================ */

CREATE OR ALTER PROCEDURE dbo.usp_Usuario_ObtenerPerfil @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario_consulta AND estado = N'Habilitado')
        THROW 50001, N'Usuario inexistente o deshabilitado.', 1;

    SELECT u.id_usuario, u.nombre, u.usuario, u.estado, u.id_rol, r.nombre AS rol
    FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol
    WHERE u.id_usuario = @id_usuario_consulta;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Usuario_ActualizarPerfil
    @id_usuario INT, @nombre NVARCHAR(100), @id_usuario_actor INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @id_usuario IS NULL OR @id_usuario_actor IS NULL OR @id_usuario_actor <> @id_usuario
        THROW 50003, N'Solo el propio usuario puede actualizar su perfil.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND estado = N'Habilitado')
        THROW 50001, N'Usuario inexistente o deshabilitado.', 1;
    IF NULLIF(LTRIM(RTRIM(@nombre)), N'') IS NULL OR LEN(@nombre) > 100
        THROW 50001, N'El nombre es obligatorio y no puede superar 100 caracteres.', 1;

    BEGIN TRAN;
        UPDATE dbo.Usuario SET nombre = @nombre
        WHERE id_usuario = @id_usuario AND estado = N'Habilitado';
        IF @@ROWCOUNT = 0 THROW 50001, N'Usuario inexistente o deshabilitado.', 1;
        DECLARE @referencia NVARCHAR(200) = CONCAT(N'Usuario ', CAST(@id_usuario AS NVARCHAR(10)));
        EXEC dbo.usp_Historial_Registrar
            @id_usuario = @id_usuario_actor,
            @modulo = N'Seguridad',
            @accion = N'Perfil actualizado',
            @referencia = @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Usuario_ListarPermisos @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario_consulta AND estado = N'Habilitado')
        THROW 50003, N'Usuario inexistente o deshabilitado.', 1;

    SELECT p.nombre
    FROM dbo.Usuario u
    JOIN dbo.RolPermiso rp ON rp.id_rol = u.id_rol
    JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
    WHERE u.id_usuario = @id_usuario_consulta
    ORDER BY p.nombre;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Rol_Listar @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'ROLES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para ver los roles.', 1;

    SELECT r.id_rol, r.nombre FROM dbo.Rol r ORDER BY r.nombre;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Parametro_ObtenerSesion @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario_consulta AND estado = N'Habilitado')
        THROW 50003, N'Usuario inexistente o deshabilitado.', 1;

    SELECT dbo.fn_ParametroInt(N'MINUTOS_INACTIVIDAD', 15) AS minutos_inactividad;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Historial_ConsultarFiltros @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'HISTORIAL_VER') = 0
        THROW 50003, N'No tiene permiso para ver el historial.', 1;

    SELECT CAST(N'usuario' AS NVARCHAR(20)) AS tipo,
           CONVERT(NVARCHAR(200), CONCAT(CAST(u.id_usuario AS NVARCHAR(10)), N' - ', u.nombre, N' (', u.usuario, N')')) AS valor,
           u.id_usuario,
           CAST(NULL AS NVARCHAR(40)) AS modulo
    FROM dbo.Usuario u
    UNION ALL
    SELECT CAST(N'modulo' AS NVARCHAR(20)), CONVERT(NVARCHAR(200), h.modulo),
           CAST(NULL AS INT), h.modulo
    FROM (SELECT DISTINCT modulo FROM dbo.HistorialActividad) h
    ORDER BY tipo, valor;
END;
GO

-- CU-03: se conservan los tres parametros actuales y su comportamiento;
-- @forzar_cambio permite mantener el cambio obligatorio durante el bootstrap.
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_CambiarContrasena
    @id_usuario INT, @nueva_hash NVARCHAR(255), @id_usuario_actor INT, @forzar_cambio BIT = 0
AS BEGIN
    SET NOCOUNT ON;
    IF @id_usuario_actor <> @id_usuario AND dbo.fn_TienePermiso(@id_usuario_actor, N'USUARIOS_GESTIONAR') = 0
        THROW 50003, N'Solo el propio usuario o quien gestiona usuarios puede cambiar la contraseña.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND estado = N'Habilitado') THROW 50001, N'Usuario inexistente o deshabilitado.', 1;
    IF NULLIF(LTRIM(RTRIM(@nueva_hash)),N'') IS NULL THROW 50001, N'La contraseña no puede estar vacía.', 1;
    UPDATE dbo.Usuario SET contrasena_cifrada = @nueva_hash,
        debe_cambiar_clave = CASE WHEN @id_usuario_actor = @id_usuario
            THEN CASE WHEN @forzar_cambio = 1 THEN 1 ELSE 0 END ELSE 1 END
    WHERE id_usuario = @id_usuario;
    DECLARE @accion NVARCHAR(100) = CASE WHEN @id_usuario_actor = @id_usuario THEN N'Cambio de contraseña' ELSE N'Restablecimiento de contraseña' END;
    EXEC dbo.usp_Historial_Registrar @id_usuario_actor, N'Seguridad', @accion, @id_usuario;
END;
GO
