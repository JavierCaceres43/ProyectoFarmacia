/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-04
   Historial completo en Promociones.

   Casos:
     1. Campana_Registrar deja historial y conserva id_campana.
     2. Promocion_Registrar deja historial y conserva id_promocion.
     3. Modificar en campana Pendiente deja historial con anterior y nuevo.
     4. ConfigurarDescuento en campana Pendiente deja historial.
     5. AsignarProductos en campana Pendiente deja historial con conteos e ids.
     6. Campana_Finalizar normal sin motivo: referencia "Campana <id>: Finalizada", nunca NULL.
     7. Campana_Finalizar normal con motivo: referencia incluye el motivo.
     8. Campana_Finalizar desactivada: referencia "Campana <id>: Desactivada. Motivo: <motivo>".
     9. Promocion_Desactivar: referencia "Promocion <id>: desactivada. Motivo: <motivo>".
    10. Campana_Registrar sin permiso -> 50003, sin campana ni historial nuevo.
    11. Campana_Finalizar sobre campana ya terminada -> 50001, sin historial nuevo.

   Todo en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos solo
   capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH externo
   con ROLLBACK y THROW. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @actor INT, @rol_personal INT, @json NVARCHAR(MAX);
DECLARE @cat INT, @prod INT;
DECLARE @camp INT, @promo INT;
DECLARE @hist_before INT, @hist_after INT, @hist_id INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hoy DATE;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-04: no existe el usuario admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLÓ PRO-04: falta el rol Personal de atención.', 1;
    SET @hoy = CAST(SYSDATETIME() AS DATE);

    /* ---------- Caso 1: Campana_Registrar deja historial ---------- */
    BEGIN TRAN;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        CREATE TABLE #camp_res (id_campana INT);
        INSERT INTO #camp_res (id_campana)
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 1', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM #camp_res);
        IF @camp IS NULL THROW 51000, N'FALLÓ PRO-04 1a: no se conservó id_campana.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 1b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Campaña registrada'
                       AND CHARINDEX(CAST(@camp AS NVARCHAR(20)), referencia) > 0
                       AND CHARINDEX(N'Camp HIST 1', referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 1c: la referencia no contiene el id ni los datos esperados.', 1;
    ROLLBACK;

    /* ---------- Caso 2: Promocion_Registrar deja historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 2', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 2');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        CREATE TABLE #promo_res (id_promocion INT);
        INSERT INTO #promo_res (id_promocion)
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo HIST 2', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM #promo_res);
        IF @promo IS NULL THROW 51000, N'FALLÓ PRO-04 2a: no se conservó id_promocion.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 2b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Promoción registrada'
                       AND CHARINDEX(CAST(@promo AS NVARCHAR(20)), referencia) > 0
                       AND CHARINDEX(CAST(@camp AS NVARCHAR(20)), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 2c: la referencia no contiene el id ni los datos esperados.', 1;
    ROLLBACK;

    /* ---------- Caso 3: Modificar en Pendiente deja historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 3', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 3');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo HIST 3', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo HIST 3');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'Promo HIST 3 mod', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND nombre = N'Promo HIST 3 mod')
            THROW 51000, N'FALLÓ PRO-04 3a: la modificación debía funcionar.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 3b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Promoción modificada'
                       AND CHARINDEX(N'Promo HIST 3', referencia) > 0
                       AND CHARINDEX(N'Promo HIST 3 mod', referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 3c: la referencia no contiene valor anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 4: ConfigurarDescuento en Pendiente deja historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 4', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 4');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo HIST 4', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo HIST 4');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 5, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND tipo_descuento = N'Monto' AND valor = 5)
            THROW 51000, N'FALLÓ PRO-04 4a: la configuración debía funcionar.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 4b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Descuento de promoción configurado'
                       AND CHARINDEX(N'Porcentaje', referencia) > 0
                       AND CHARINDEX(N'Monto', referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 4c: la referencia no contiene valor anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 5: AsignarProductos en Pendiente deja historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 5', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 5');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo HIST 5', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo HIST 5');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'Cat HIST 5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cat HIST 5');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod HIST 5', @marca = N'Marca', @presentacion = N'Pres', @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod HIST 5');

        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        SET @json = CONCAT(N'[{"id_producto":', @prod, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @json, @id_usuario = @admin;

        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 5b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Productos de promoción asignados'
                       AND CHARINDEX(N'0 productos -> 1 productos', referencia) > 0
                       AND CHARINDEX(CAST(@prod AS NVARCHAR(20)), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 5c: la referencia no contiene conteos e ids.', 1;
    ROLLBACK;

    /* ---------- Caso 6: Finalizar normal sin motivo ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 6', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 6');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Campana_Finalizar @id_campana = @camp, @desactivar = 0, @motivo = NULL, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @camp AND estado = N'Finalizada')
            THROW 51000, N'FALLÓ PRO-04 6a: la campaña debía quedar Finalizada.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 6b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Campaña finalizada o desactivada'
                       AND CHARINDEX(CONCAT(N'Campaña ', @camp, N': Finalizada'), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 6c: la referencia debe ser "Campana <id>: Finalizada".', 1;
    ROLLBACK;

    /* ---------- Caso 7: Finalizar normal con motivo ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 7', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 7');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Campana_Finalizar @id_campana = @camp, @desactivar = 0, @motivo = N'Motivo final', @id_usuario = @admin;

        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 7a: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Campaña finalizada o desactivada'
                       AND CHARINDEX(CONCAT(N'Campaña ', @camp, N': Finalizada. Motivo: Motivo final'), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 7b: la referencia debe incluir el motivo.', 1;
    ROLLBACK;

    /* ---------- Caso 8: Finalizar desactivada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 8', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 8');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Campana_Finalizar @id_campana = @camp, @desactivar = 1, @motivo = N'Motivo des', @id_usuario = @admin;

        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 8a: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Campaña finalizada o desactivada'
                       AND CHARINDEX(CONCAT(N'Campaña ', @camp, N': Desactivada. Motivo: Motivo des'), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 8b: la referencia de desactivación no es la esperada.', 1;
    ROLLBACK;

    /* ---------- Caso 9: Promocion_Desactivar ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 9', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 9');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo HIST 9', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo HIST 9');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        EXEC dbo.usp_Promocion_Desactivar @id_promocion = @promo, @motivo = N'Motivo des promo', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND estado = N'Inactiva')
            THROW 51000, N'FALLÓ PRO-04 9a: la promoción debía quedar inactiva.', 1;
        SET @hist_after = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        IF @hist_after <= @hist_before THROW 51000, N'FALLÓ PRO-04 9b: no se registró historial.', 1;
        SET @hist_id = @hist_after;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial = @hist_id AND modulo = N'Promociones' AND accion = N'Promoción desactivada'
                       AND CHARINDEX(CONCAT(N'Promoción ', @promo, N': desactivada. Motivo: Motivo des promo'), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-04 9c: la referencia no es la esperada.', 1;
    ROLLBACK;

    /* ---------- Caso 10: Campana_Registrar sin permiso ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'Actor PRO04', @usuario = N'actor_pro04', @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'actor_pro04');
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);
        DECLARE @camp_before INT = (SELECT COUNT(*) FROM dbo.Campana);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Registrar @nombre = N'Camp sin permiso', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-04 10a: usuario sin permiso debía fallar con 50003.', 1;
        IF CHARINDEX(N'No tiene permiso para gestionar promociones.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-04 10b: el mensaje de permiso no es el esperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.Campana) <> @camp_before THROW 51000, N'FALLÓ PRO-04 10c: no debía crearse la campaña.', 1;
        IF ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0) <> @hist_before THROW 51000, N'FALLÓ PRO-04 10d: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 11: Campana_Finalizar sobre campana ya terminada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp HIST 11', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp HIST 11');
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @hist_before = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Finalizar @id_campana = @camp, @desactivar = 0, @motivo = NULL, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-04 11a: campana ya terminada debía fallar con 50001.', 1;
        IF CHARINDEX(N'La campaña no existe o ya está finalizada.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-04 11b: el mensaje no es el esperado.', 1;
        IF ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad WHERE id_usuario = @admin), 0) <> @hist_before THROW 51000, N'FALLÓ PRO-04 11c: no debía registrarse historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-04';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO