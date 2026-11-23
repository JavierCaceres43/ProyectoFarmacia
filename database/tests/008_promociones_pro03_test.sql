/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-03
   Las promociones solo se pueden modificar si su campana esta Pendiente
   o Vigente.

   Casos:
     1. Modificar, campana Finalizada -> 50001, sin cambios ni historial.
     2. Modificar, campana Desactivada -> 50001, sin cambios ni historial.
     3. Modificar, campana Pendiente -> funciona.
     4. Modificar, campana Vigente -> funciona y deja historial con valor
        anterior y nuevo.
     5. Modificar, promocion inexistente -> 50001 "La promoción no existe.".
     6. Modificar, usuario sin PROMOCIONES_GESTIONAR -> 50003.
     7. ConfigurarDescuento, campana Finalizada -> 50001.
     8. ConfigurarDescuento, campana Pendiente -> funciona.
     9. ConfigurarDescuento, campana Vigente -> funciona y deja historial.
    10. AsignarProductos, campana Finalizada -> 50001.
    11. AsignarProductos, campana Pendiente -> funciona.
    12. AsignarProductos, campana Vigente -> funciona y deja historial con
        conteos e ids.
    13. Desactivar, campana Finalizada -> 50001.
    14. Desactivar, campana Pendiente -> funciona.
    15. Desactivar, campana Vigente -> funciona.

   Todo ocurre en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos
   solo capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH
   externo con ROLLBACK y THROW. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @actor INT, @rol_personal INT, @hoy DATE, @json NVARCHAR(MAX);
DECLARE @cat INT, @prod INT;
DECLARE @camp INT, @promo INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);
DECLARE @camp_msg NVARCHAR(200) = N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.';

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-03: no existe el usuario admin.', 1;
    SET @hoy = CAST(SYSDATETIME() AS DATE);
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLÓ PRO-03: falta el rol Personal de atención.', 1;

    /* ---------- Caso 1: Modificar, campana Finalizada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 1', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 1', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 1');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'Nombre que no debe quedar', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 1a: campana Finalizada debía fallar con 50001.', 1;
        IF CHARINDEX(@camp_msg, ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 1b: el mensaje de campana terminada no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND nombre = N'Promo PRO03 1') THROW 51000, N'FALLÓ PRO-03 1c: el nombre cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before THROW 51000, N'FALLÓ PRO-03 1d: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 2: Modificar, campana Desactivada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 2', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 2');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 2', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Desactivada' WHERE id_campana = @camp;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 2');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'Nombre que no debe quedar', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 2a: campana Desactivada debía fallar con 50001.', 1;
        IF CHARINDEX(@camp_msg, ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 2b: el mensaje de campana terminada no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND nombre = N'Promo PRO03 2') THROW 51000, N'FALLÓ PRO-03 2c: el nombre cambió pese al error.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before THROW 51000, N'FALLÓ PRO-03 2d: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 3: Modificar, campana Pendiente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 3', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 3');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 3', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 3');

        EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'Promo PRO03 3 mod', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND nombre = N'Promo PRO03 3 mod')
            THROW 51000, N'FALLÓ PRO-03 3: en campana Pendiente la modificación debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 4: Modificar, campana Vigente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 4', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 4');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 4', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 4');
        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);

        EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'Promo PRO03 4 mod', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND nombre = N'Promo PRO03 4 mod')
            THROW 51000, N'FALLÓ PRO-03 4a: en campana Vigente la modificación debía funcionar.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Promociones' AND accion = N'Promoción modificada'
                         AND CHARINDEX(N'Promo PRO03 4', referencia) > 0
                         AND CHARINDEX(N'Promo PRO03 4 mod', referencia) > 0)
            THROW 51000, N'FALLÓ PRO-03 4b: debía registrarse historial con valor anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 5: Modificar, promocion inexistente ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Modificar @id_promocion = -999, @nombre = N'x', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 5a: promoción inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'La promoción no existe.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 5b: el mensaje de promoción inexistente no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 6: Modificar, usuario sin PROMOCIONES_GESTIONAR ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 6', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 6');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 6', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 6');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'Actor PRO03', @usuario = N'actor_pro03', @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'actor_pro03');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Modificar @id_promocion = @promo, @nombre = N'x', @id_usuario = @actor;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-03 6a: usuario sin permiso debía fallar con 50003.', 1;
        IF CHARINDEX(N'No tiene permiso para gestionar promociones.', ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 6b: el mensaje de permiso no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 7: ConfigurarDescuento, campana Finalizada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 7', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 7');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 7', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 7');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Porcentaje', @valor = 20, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 7a: campana Finalizada debía fallar con 50001.', 1;
        IF CHARINDEX(@camp_msg, ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 7b: el mensaje de campana terminada no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 8: ConfigurarDescuento, campana Pendiente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 8', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 8');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 8', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 8');

        EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Porcentaje', @valor = 20, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND tipo_descuento = N'Porcentaje' AND valor = 20)
            THROW 51000, N'FALLÓ PRO-03 8: en campana Pendiente la configuración debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 9: ConfigurarDescuento, campana Vigente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 9', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 9');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 9', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 9');

        EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 5, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND tipo_descuento = N'Monto' AND valor = 5)
            THROW 51000, N'FALLÓ PRO-03 9a: en campana Vigente la configuración debía funcionar.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Promociones' AND accion = N'Descuento de promoción configurado'
                         AND CHARINDEX(N'Porcentaje', referencia) > 0
                         AND CHARINDEX(N'Monto', referencia) > 0)
            THROW 51000, N'FALLÓ PRO-03 9b: debía registrarse historial con valor anterior y nuevo.', 1;
    ROLLBACK;

    /* ---------- Caso 10: AsignarProductos, campana Finalizada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 10', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 10');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 10', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 10');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'Cat PRO03 10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cat PRO03 10');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod PRO03 10', @marca = N'Marca', @presentacion = N'Pres', @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod PRO03 10');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            SET @json = CONCAT(N'[{"id_producto":', @prod, N',"excluido":false}]');
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @json, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 10a: campana Finalizada debía fallar con 50001.', 1;
        IF CHARINDEX(@camp_msg, ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 10b: el mensaje de campana terminada no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 11: AsignarProductos, campana Pendiente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 11', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 11');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 11', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 11');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'Cat PRO03 11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cat PRO03 11');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod PRO03 11', @marca = N'Marca', @presentacion = N'Pres', @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod PRO03 11');

        SET @json = CONCAT(N'[{"id_producto":', @prod, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @json, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoPromocion WHERE id_promocion = @promo AND id_producto = @prod)
            THROW 51000, N'FALLÓ PRO-03 11: en campana Pendiente la asignación debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 12: AsignarProductos, campana Vigente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 12', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 12');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 12', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 12');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'Cat PRO03 12', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cat PRO03 12');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Prod PRO03 12', @marca = N'Marca', @presentacion = N'Pres', @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod PRO03 12');

        SET @json = CONCAT(N'[{"id_producto":', @prod, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @json, @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoPromocion WHERE id_promocion = @promo AND id_producto = @prod)
            THROW 51000, N'FALLÓ PRO-03 12a: en campana Vigente la asignación debía funcionar.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Promociones' AND accion = N'Productos de promoción asignados'
                         AND CHARINDEX(N'0 productos -> 1 productos', referencia) > 0
                         AND CHARINDEX(CAST(@prod AS NVARCHAR(20)), referencia) > 0)
            THROW 51000, N'FALLÓ PRO-03 12b: debía registrarse historial con conteos e ids.', 1;
    ROLLBACK;

    /* ---------- Caso 13: Desactivar, campana Finalizada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 13', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 13');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 13', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 13');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Desactivar @id_promocion = @promo, @motivo = N'Motivo PRO03', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-03 13a: campana Finalizada debía fallar con 50001.', 1;
        IF CHARINDEX(@camp_msg, ISNULL(@msg, N'')) = 0 THROW 51000, N'FALLÓ PRO-03 13b: el mensaje de campana terminada no es el esperado.', 1;
    ROLLBACK;

    /* ---------- Caso 14: Desactivar, campana Pendiente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 14', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 14');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 14', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 14');

        EXEC dbo.usp_Promocion_Desactivar @id_promocion = @promo, @motivo = N'Motivo PRO03', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND estado = N'Inactiva')
            THROW 51000, N'FALLÓ PRO-03 14: en campana Pendiente la desactivación debía funcionar.', 1;
    ROLLBACK;

    /* ---------- Caso 15: Desactivar, campana Vigente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'Camp PRO03 15', @tipo = N'General', @fecha_inicio = @hoy, @fecha_fin = @hoy, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'Camp PRO03 15');
        UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @camp;
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'Promo PRO03 15', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'Promo PRO03 15');

        EXEC dbo.usp_Promocion_Desactivar @id_promocion = @promo, @motivo = N'Motivo PRO03', @id_usuario = @admin;

        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @promo AND estado = N'Inactiva')
            THROW 51000, N'FALLÓ PRO-03 15: en campana Vigente la desactivación debía funcionar.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-03';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
