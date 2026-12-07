/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-08 (tipo de campaña)

   Campana.tipo no puede contener texto arbitrario. Se agrega
   CK_Campana_tipo con valores permitidos:
     Descuento, General, 2x1, Combo.

   Casos:
     1. usp_Campana_Registrar acepta los 4 valores.
     2. usp_Campana_Registrar con tipo invalido -> 547
        (CK_Campana_tipo; mensaje contiene el nombre del CHECK).
     3. UPDATE directo con tipo invalido -> 547 (CK_Campana_tipo).
     4. usp_Campana_Modificar con tipo invalido -> 547
        (CK_Campana_tipo); una campaña Pendiente no cambia.
     5. Contrato: existe CK_Campana_tipo y su definicion incluye
        los valores permitidos.

   Cada caso en su propio BEGIN TRAN ... ROLLBACK. No deja datos.
   CATCH internos solo capturan numero y mensaje; CATCH externo
   revierte y relanza. SET XACT_ABORT OFF. Sin %. Sin LIKE.
   No se crean tablas temporales. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-08: no existe el usuario admin.', 1;

DECLARE @hoy DATE, @fin DATE, @camp INT, @n INT, @msg NVARCHAR(400), @def NVARCHAR(400);
SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @fin = DATEADD(DAY,10,@hoy);

BEGIN TRY
    /* ---------- Caso 1: valores permitidos ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 Descuento', @tipo = N'Descuento', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 General',   @tipo = N'General',   @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 2x1',       @tipo = N'2x1',       @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 Combo',     @tipo = N'Combo',     @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;

        SET @n = (SELECT COUNT(*) FROM dbo.Campana WHERE nombre IN (N'PRO08 Descuento',N'PRO08 General',N'PRO08 2x1',N'PRO08 Combo'));
        IF @n <> 4 THROW 51000, N'FALLÓ PRO-08 1a: no se crearon los 4 tipos permitidos.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE nombre=N'PRO08 Descuento' AND tipo=N'Descuento') THROW 51000, N'FALLÓ PRO-08 1b: Descuento.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE nombre=N'PRO08 General'   AND tipo=N'General')   THROW 51000, N'FALLÓ PRO-08 1c: General.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE nombre=N'PRO08 2x1'       AND tipo=N'2x1')       THROW 51000, N'FALLÓ PRO-08 1d: 2x1.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE nombre=N'PRO08 Combo'     AND tipo=N'Combo')     THROW 51000, N'FALLÓ PRO-08 1e: Combo.', 1;
    ROLLBACK;

    /* ---------- Caso 2: Registrar con tipo invalido ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 invalido', @tipo = N'Otro tipo',
                 @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 547 THROW 51000, N'FALLÓ PRO-08 2a: tipo invalido en Registrar debía fallar con 547.', 1;
        IF CHARINDEX(N'CK_Campana_tipo', @msg) = 0 THROW 51000, N'FALLÓ PRO-08 2b: mensaje no menciona CK_Campana_tipo.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 3: UPDATE directo con tipo invalido ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 update', @tipo = N'Descuento',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO08 update');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            UPDATE dbo.Campana SET tipo = N'X' WHERE id_campana = @camp;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 547 THROW 51000, N'FALLÓ PRO-08 3a: UPDATE invalido debía fallar con 547.', 1;
        IF CHARINDEX(N'CK_Campana_tipo', @msg) = 0 THROW 51000, N'FALLÓ PRO-08 3b: mensaje no menciona CK_Campana_tipo.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana=@camp AND tipo=N'Descuento')
            THROW 51000, N'FALLÓ PRO-08 3c: la campaña cambió pese al error.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 4: Modificar con tipo invalido ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO08 modificar', @tipo = N'Descuento',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO08 modificar');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Modificar @id_campana = @camp, @nombre = N'PRO08 modificar',
                 @tipo = N'X', @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 547 THROW 51000, N'FALLÓ PRO-08 4a: Modificar invalido debía fallar con 547.', 1;
        IF CHARINDEX(N'CK_Campana_tipo', @msg) = 0 THROW 51000, N'FALLÓ PRO-08 4b: mensaje no menciona CK_Campana_tipo.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana=@camp AND nombre=N'PRO08 modificar' AND tipo=N'Descuento')
            THROW 51000, N'FALLÓ PRO-08 4c: la campaña cambió pese al error.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 5: contrato ---------- */
    BEGIN TRAN;
        SELECT @def = definition FROM sys.check_constraints
        WHERE name = N'CK_Campana_tipo' AND parent_object_id = OBJECT_ID(N'dbo.Campana');
        IF @def IS NULL THROW 51000, N'FALLÓ PRO-08 5a: no existe CK_Campana_tipo.', 1;
        IF CHARINDEX(N'Descuento', @def) = 0 THROW 51000, N'FALLÓ PRO-08 5b: falta Descuento.', 1;
        IF CHARINDEX(N'General', @def) = 0   THROW 51000, N'FALLÓ PRO-08 5c: falta General.', 1;
        IF CHARINDEX(N'2x1', @def) = 0       THROW 51000, N'FALLÓ PRO-08 5d: falta 2x1.', 1;
        IF CHARINDEX(N'Combo', @def) = 0     THROW 51000, N'FALLÓ PRO-08 5e: falta Combo.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-08';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
