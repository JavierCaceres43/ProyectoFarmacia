USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* Migración 030: Agregar permiso CAJA_GESTIONAR y asignarlo al rol Administradora */

/* Agregar el permiso si no existe */
IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CAJA_GESTIONAR')
BEGIN
    INSERT dbo.Permiso(nombre) VALUES (N'CAJA_GESTIONAR');
END
GO

/* Asignar el permiso al rol Administradora si no está asignado */
IF NOT EXISTS (
    SELECT 1 FROM dbo.RolPermiso rp
    JOIN dbo.Rol r ON r.id_rol = rp.id_rol
    JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
    WHERE r.nombre = N'Administradora' AND p.nombre = N'CAJA_GESTIONAR'
)
BEGIN
    INSERT dbo.RolPermiso(id_rol, id_permiso)
    SELECT r.id_rol, p.id_permiso
    FROM dbo.Rol r
    CROSS JOIN dbo.Permiso p
    WHERE r.nombre = N'Administradora' AND p.nombre = N'CAJA_GESTIONAR';
END
GO

SELECT N'Permiso CAJA_GESTIONAR agregado y asignado a Administradora' AS resultado;
