/* =====================================================================
   FARMACIA MAMAN - Prueba REP-11
   usp_Reporte_UltimosMovimientos devuelve el último movimiento de cada
   módulo y la lista de movimientos recientes; filtra por fechas
   opcionales y valida el rango.

   Casos:
     1. Admin, sin fechas -> el procedimiento corre sin error (imprime el
        último movimiento por módulo y los recientes).
     2. Admin, con rango de fechas válido -> corre sin error.
     3. Rango invertido (desde > hasta) -> 50001 "La fecha inicial no
        puede ser posterior a la fecha final.".
     4. Usuario sin REPORTES_VER -> 50003 "No tiene permiso para ver
        reportes.".

   Nota: no se usa INSERT EXEC porque el procedimiento devuelve dos
   conjuntos de resultados.
   Los CATCH internos solo capturan el error; el CATCH exterior revierte
   y relanza. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @actor_sin_permiso INT, @rol_personal INT;
DECLARE @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ REP-11: no existe el usuario admin.', 1;

    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLÓ REP-11: falta el rol Personal de atención.', 1;

    /* ---------- Caso 1: admin sin fechas (debe correr sin error) ---------- */
    EXEC dbo.usp_Reporte_UltimosMovimientos @id_usuario = @admin;

    /* ---------- Caso 2: admin con rango válido ---------- */
    EXEC dbo.usp_Reporte_UltimosMovimientos @id_usuario = @admin,
         @desde = '2026-01-01', @hasta = '2026-12-31';

    /* ---------- Caso 3: rango invertido -> 50001 ---------- */
    SET @n = 0; SET @msg = NULL;
    BEGIN TRY
        EXEC dbo.usp_Reporte_UltimosMovimientos @id_usuario = @admin, @desde = '2026-12-31', @hasta = '2026-01-01';
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
        SET @msg = ERROR_MESSAGE();
    END CATCH
    IF @n <> 50001 THROW 51000, N'FALLÓ REP-11 3a: el rango invertido debía fallar con 50001.', 1;
    IF ISNULL(@msg, N'') <> N'La fecha inicial no puede ser posterior a la fecha final.'
        THROW 51000, N'FALLÓ REP-11 3b: el mensaje del rango invertido no es el esperado.', 1;

    /* ---------- Caso 4: usuario sin REPORTES_VER -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'REP11 actor', @usuario = N'REP11_actor',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor_sin_permiso = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'REP11_actor');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Reporte_UltimosMovimientos @id_usuario = @actor_sin_permiso;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ REP-11 4a: usuario sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para ver reportes.'
            THROW 51000, N'FALLÓ REP-11 4b: el mensaje de permiso no es el esperado.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS REP-11';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
