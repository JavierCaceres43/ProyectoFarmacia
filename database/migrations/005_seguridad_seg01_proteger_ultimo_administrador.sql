USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 005: SEG-01 - Proteger al ultimo administrador al
-- cambiar el rol en usp_Usuario_Modificar.
-- Misma firma. No deja al sistema sin ningun usuario Habilitado
-- con USUARIOS_GESTIONAR. Sigue el patron de
-- usp_Rol_AsignarPermisos: SET XACT_ABORT ON, BEGIN TRAN, UPDATE,
-- comprobar, COMMIT.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Modificar @id_usuario INT, @nombre NVARCHAR(100), @id_rol INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol indicado no existe.', 1;
    BEGIN TRAN;
        UPDATE dbo.Usuario SET nombre = @nombre, id_rol = @id_rol WHERE id_usuario = @id_usuario;
        IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
            THROW 50001, N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario modificado', @id_usuario;
    COMMIT;
END;
GO