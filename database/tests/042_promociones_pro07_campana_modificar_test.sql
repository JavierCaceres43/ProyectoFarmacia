/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-07 (usp_Campana_Modificar)

   No se podia editar una campana. usp_Campana_Modificar
   (@id_campana, @nombre, @tipo, @fecha_inicio, @fecha_fin, @id_usuario):
     1. Campana Pendiente -> se pueden modificar nombre, tipo, fecha
        de inicio y fecha de fin; queda historial con el valor
        anterior y el nuevo (accion 'Campaña modificada').
     2. Campana Vigente -> se puede ampliar la fecha de fin; queda
        historial con el valor anterior y el nuevo.
     3. Campana Vigente -> NO se puede cambiar el nombre (50001).
     4. Campana Vigente -> NO se puede cambiar el tipo (50001).
     5. Campana Vigente -> NO se puede cambiar la fecha de inicio
        (50001).
     6. Campana Vigente -> NO se puede reducir la fecha de fin (50001).
     7. Campana Finalizada -> 50001, sin cambios ni historial.
     8. Campana Desactivada -> 50001, sin cambios ni historial.
     9. Campana inexistente -> 50001 "La campaña no existe.".
    10. Fechas invalidas (fin anterior a inicio) -> 50001, sin
        cambios ni historial.
    11. Usuario sin PROMOCIONES_GESTIONAR -> 50003.

   Cada caso que falla va en su propio BEGIN TRAN con el ROLLBACK
   fuera del CATCH (el procedimiento tiene SET XACT_ABORT ON).
   Todo ocurre dentro de transacciones que se revierten: no deja datos.
   Los CATCH internos solo capturan numero y mensaje; el CATCH exterior
   revierte y relanza. SET XACT_ABORT OFF. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @camp INT;
DECLARE @hoy DATE, @inicio2 DATE, @fin DATE, @fin2 DATE;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-07: no existe el usuario admin.', 1;

    /* ---------- Caso 1: Pendiente, se puede editar todo y deja historial ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE);
        SET @inicio2 = DATEADD(DAY, 1, @hoy);
        SET @fin = DATEADD(DAY, 10, @hoy);
        SET @fin2 = DATEADD(DAY, 20, @hoy);

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 campaña', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 campaña');
        IF @camp IS NULL THROW 51000, N'FALLÓ PRO-07 1a: no se creó la campaña.', 1;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 campaña editada',
             @tipo = N'Descuento', @fecha_inicio = @inicio2, @fecha_fin = @fin2, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Campana
                       WHERE id_campana = @camp AND nombre = N'PRO07 campaña editada' AND tipo = N'Descuento'
                         AND fecha_inicio = @inicio2 AND fecha_fin = @fin2 AND estado = N'Pendiente')
            THROW 51000, N'FALLÓ PRO-07 1b: la campaña pendiente no quedó modificada.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before + 1
            THROW 51000, N'FALLÓ PRO-07 1c: no se registró exactamente un evento de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Promociones' AND accion = N'Campaña modificada'
                         AND CHARINDEX(N'PRO07 campaña', referencia) > 0
                         AND CHARINDEX(N'PRO07 campaña editada', referencia) > 0
                         AND CHARINDEX(N'General', referencia) > 0 AND CHARINDEX(N'Descuento', referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @hoy, 23), referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @inicio2, 23), referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @fin, 23), referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @fin2, 23), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-07 1d: el historial no guardó el valor anterior y el nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 2: Vigente, ampliar fecha de fin ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE);
        SET @fin = DATEADD(DAY, 10, @hoy);
        SET @fin2 = DATEADD(DAY, 30, @hoy);

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 campaña vigente', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 campaña vigente');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 campaña vigente',
             @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin2, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Campana
                       WHERE id_campana = @camp AND nombre = N'PRO07 campaña vigente' AND tipo = N'General'
                         AND fecha_inicio = @hoy AND fecha_fin = @fin2 AND estado = N'Vigente')
            THROW 51000, N'FALLÓ PRO-07 2a: una campaña vigente debía poder ampliar la fecha de fin.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Promociones' AND accion = N'Campaña modificada'
                         AND CHARINDEX(N'PRO07 campaña vigente', referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @fin, 23), referencia) > 0
                         AND CHARINDEX(CONVERT(NVARCHAR(10), @fin2, 23), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-07 2b: debía registrarse historial con valor anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 3: Vigente, no se puede cambiar el nombre ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy); SET @fin2 = DATEADD(DAY, 30, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 vigente nombre', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 vigente nombre');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'Nombre que no debe quedar',
                 @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin2, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 3a: en vigente cambiar el nombre debía fallar con 50001.', 1;
        IF @msg <> N'A una campaña vigente solo se le puede ampliar la fecha de fin.'
            THROW 51000, N'FALLÓ PRO-07 3b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND nombre = N'PRO07 vigente nombre' AND fecha_fin = @fin)
            THROW 51000, N'FALLÓ PRO-07 3c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 3d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 4: Vigente, no se puede cambiar el tipo ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 vigente tipo', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 vigente tipo');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 vigente tipo',
                 @tipo = N'Otro tipo', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 4a: en vigente cambiar el tipo debía fallar con 50001.', 1;
        IF @msg <> N'A una campaña vigente solo se le puede ampliar la fecha de fin.'
            THROW 51000, N'FALLÓ PRO-07 4b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND tipo = N'General')
            THROW 51000, N'FALLÓ PRO-07 4c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 4d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 5: Vigente, no se puede cambiar la fecha de inicio ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy); SET @inicio2 = DATEADD(DAY, 1, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 vigente inicio', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 vigente inicio');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 vigente inicio',
                 @tipo = N'General', @fecha_inicio = @inicio2, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 5a: en vigente cambiar la fecha de inicio debía fallar con 50001.', 1;
        IF @msg <> N'A una campaña vigente solo se le puede ampliar la fecha de fin.'
            THROW 51000, N'FALLÓ PRO-07 5b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND fecha_inicio = @hoy AND fecha_fin = @fin)
            THROW 51000, N'FALLÓ PRO-07 5c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 5d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 6: Vigente, no se puede reducir la fecha de fin ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy); SET @fin2 = DATEADD(DAY, 5, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 vigente acorta', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 vigente acorta');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 vigente acorta',
                 @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin2, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 6a: en vigente reducir la fecha de fin debía fallar con 50001.', 1;
        IF @msg <> N'La fecha de fin de una campaña vigente no se puede reducir.'
            THROW 51000, N'FALLÓ PRO-07 6b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND fecha_fin = @fin)
            THROW 51000, N'FALLÓ PRO-07 6c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 6d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 7: Finalizada -> 50001 ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 finalizada', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 finalizada');
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 finalizada editada',
                 @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 7a: campaña finalizada debía fallar con 50001.', 1;
        IF @msg <> N'La campaña ya terminó o fue desactivada; no se puede modificar.'
            THROW 51000, N'FALLÓ PRO-07 7b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND nombre = N'PRO07 finalizada' AND estado = N'Finalizada')
            THROW 51000, N'FALLÓ PRO-07 7c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 7d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 8: Desactivada -> 50001 ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 desactivada', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 desactivada');
        UPDATE dbo.Campana SET estado = N'Desactivada' WHERE id_campana = @camp;
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 desactivada editada',
                 @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 8a: campaña desactivada debía fallar con 50001.', 1;
        IF @msg <> N'La campaña ya terminó o fue desactivada; no se puede modificar.'
            THROW 51000, N'FALLÓ PRO-07 8b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND nombre = N'PRO07 desactivada' AND estado = N'Desactivada')
            THROW 51000, N'FALLÓ PRO-07 8c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 8d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 9: campaña inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 1, @hoy);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = -999, @nombre = N'x', @tipo = N'General',
                 @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 9a: campaña inexistente debía fallar con 50001.', 1;
        IF @msg <> N'La campaña no existe.' THROW 51000, N'FALLÓ PRO-07 9b: el mensaje no es el esperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 10: fechas invalidas -> 50001, sin cambios ni historial ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 fechas', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 fechas');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 fechas', @tipo = N'General',
                 @fecha_inicio = @fin, @fecha_fin = @hoy, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-07 10a: fechas invalidas debían fallar con 50001.', 1;
        IF @msg <> N'La fecha de fin no puede ser anterior a la de inicio.'
            THROW 51000, N'FALLÓ PRO-07 10b: el mensaje no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND fecha_inicio = @hoy AND fecha_fin = @fin)
            THROW 51000, N'FALLÓ PRO-07 10c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 10d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 11: usuario sin PROMOCIONES_GESTIONAR -> 50003 ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE); SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO07 sin permiso', @tipo = N'General',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO07 sin permiso');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO07 sin permiso editada',
                 @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = 0;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-07 11a: usuario sin permiso debía fallar con 50003.', 1;
        IF @msg <> N'No tiene permiso para gestionar promociones.'
            THROW 51000, N'FALLÓ PRO-07 11b: el mensaje de permiso no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND nombre = N'PRO07 sin permiso')
            THROW 51000, N'FALLÓ PRO-07 11c: la campaña cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-07 11d: no debía registrarse historial.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-07';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
