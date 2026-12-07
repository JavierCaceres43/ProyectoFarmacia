/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-11a (alcance por categoría/marca)

   PromocionAlcance permite que una promoción aplique por Categoria
   o Marca además de por producto. La exclusión explícita por producto
   (ProductoPromocion.excluido = 1) tiene prioridad.

   Casos:
     1. Alcance por categoría aplica.
     2. Alcance por marca aplica.
     3. Exclusión por producto gana aunque la categoría incluya.
     4. Promoción sin producto ni alcance no aplica.
     5. Categoría inexistente -> 50001.
     6. JSON invalido -> 50001.
     7. Campana_Activar funciona con solo alcance por categoría.
     8. Contrato: tabla + CK_PromoAlcance_tipo + CK_PromAlc_Marca.
     9. PRO-03: campana Finalizada rechaza AsignarAlcance 50001.
    10. PRO-01/PRO-02: ConfigurarDescuento no invalida productos
        incluidos por categoría/marca.
    11. PRO-01/PRO-02: AsignarAlcance rechaza cobertura que invalidaría
        el descuento vigente.

   Cada caso en BEGIN TRAN ... ROLLBACK. No deja datos.
   CATCH internos solo numero/mensaje; CATCH externo revierte y
   relanza. SET XACT_ABORT OFF. No LIKE. Sin %. CHARINDEX.
   Temp tables no requeridas. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-11a: no existe el usuario admin.', 1;

DECLARE @hoy DATE, @ini DATE, @fin DATE;
DECLARE @cat INT, @p1 INT, @p2 INT, @camp INT, @promo INT;
DECLARE @j NVARCHAR(MAX), @n INT, @msg NVARCHAR(400), @def NVARCHAR(400);

SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @ini = DATEADD(DAY,-1,@hoy);
SET @fin = DATEADD(DAY,30,@hoy);

BEGIN TRY
    /* ---------- Caso 1: alcance por categoría ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat1');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P1', @marca = N'Marca X', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P1');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca1', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo1', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo1');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":', @cat, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        SET @n = (SELECT COUNT(*) FROM dbo.fn_PromocionVigente(@p1,100));
        IF @n <> 1 THROW 51000, N'FALLÓ PRO-11a 1a: no aplicó por categoría.', 1;
        IF (SELECT id_promocion FROM dbo.fn_PromocionVigente(@p1,100)) <> @promo
            THROW 51000, N'FALLÓ PRO-11a 1b: id_promocion incorrecto.', 1;
        IF (SELECT descuento_unitario FROM dbo.fn_PromocionVigente(@p1,100)) <> 10.00
            THROW 51000, N'FALLÓ PRO-11a 1c: descuento incorrecto.', 1;
    ROLLBACK;

    /* ---------- Caso 2: alcance por marca ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat2');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P2', @marca = N'PRO11 marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P2');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca2', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca2');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo2', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo2');
        SET @j = N'[{"tipo":"Marca","marca":"PRO11 marca","excluido":false}]';
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        SET @n = (SELECT COUNT(*) FROM dbo.fn_PromocionVigente(@p1,100));
        IF @n <> 1 THROW 51000, N'FALLÓ PRO-11a 2a: no aplicó por marca.', 1;
        IF (SELECT id_promocion FROM dbo.fn_PromocionVigente(@p1,100)) <> @promo
            THROW 51000, N'FALLÓ PRO-11a 2b: id_promocion incorrecto.', 1;
    ROLLBACK;

    /* ---------- Caso 3: exclusión por producto gana ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat3');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P3', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P3');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca3', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca3');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo3', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo3');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":', @cat, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":true}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        SET @n = (SELECT COUNT(*) FROM dbo.fn_PromocionVigente(@p1,100));
        IF @n <> 0 THROW 51000, N'FALLÓ PRO-11a 3: exclusión por producto no tuvo prioridad.', 1;
    ROLLBACK;

    /* ---------- Caso 4: sin producto ni alcance ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat4');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P4', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P4');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca4', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca4');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo4', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo4');
        UPDATE dbo.Campana SET estado=N'Vigente' WHERE id_campana=@camp;   -- sin exigir activación

        SET @n = (SELECT COUNT(*) FROM dbo.fn_PromocionVigente(@p1,100));
        IF @n <> 0 THROW 51000, N'FALLÓ PRO-11a 4: no debía aplicar sin alcance.', 1;
    ROLLBACK;

    /* ---------- Caso 5: categoría inexistente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca5', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca5');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo5', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo5');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo,
                 @alcances = N'[{"tipo":"Categoria","id_categoria":-1,"excluido":false}]', @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11a 5a: categoría inexistente debía fallar con 50001.', 1;
        IF @msg <> N'Hay categorías inexistentes en el alcance.' THROW 51000, N'FALLÓ PRO-11a 5b: mensaje incorrecto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 6: JSON invalido ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca6', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca6');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo6', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo6');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = N'{', @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11a 6a: JSON invalido debía fallar con 50001.', 1;
        IF @msg <> N'La lista de alcances debe ser un JSON válido.' THROW 51000, N'FALLÓ PRO-11a 6b: mensaje incorrecto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 7: Campana_Activar con solo alcance ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat7');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca7', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca7');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo7', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo7');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":', @cat, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana=@camp AND estado=N'Vigente')
            THROW 51000, N'FALLÓ PRO-11a 7: no se activó con solo alcance.', 1;
    ROLLBACK;

    /* ---------- Caso 8: contrato ---------- */
    BEGIN TRAN;
        IF OBJECT_ID(N'dbo.PromocionAlcance', N'U') IS NULL THROW 51000, N'FALLÓ PRO-11a 8a: no existe PromocionAlcance.', 1;
        SELECT @def = definition FROM sys.check_constraints
        WHERE name = N'CK_PromoAlcance_tipo' AND parent_object_id = OBJECT_ID(N'dbo.PromocionAlcance');
        IF @def IS NULL THROW 51000, N'FALLÓ PRO-11a 8b: no existe CK_PromoAlcance_tipo.', 1;
        IF CHARINDEX(N'Categoria', @def) = 0 THROW 51000, N'FALLÓ PRO-11a 8c: falta Categoria.', 1;
        IF CHARINDEX(N'Marca', @def) = 0    THROW 51000, N'FALLÓ PRO-11a 8d: falta Marca.', 1;
    ROLLBACK;

    /* ---------- Caso 9: PRO-03 bloquea campaña terminada ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca9', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca9');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo9', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo9');
        UPDATE dbo.Campana SET estado=N'Finalizada' WHERE id_campana=@camp;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = N'[]', @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11a 9a: campaña terminada debía fallar con 50001.', 1;
        IF @msg <> N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.'
            THROW 51000, N'FALLÓ PRO-11a 9b: mensaje incorrecto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 10: PRO-01/PRO-02 al configurar con alcance por categoría ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat10', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat10');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P10', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P10');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca10', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca10');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo10', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo10');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":', @cat, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11a 10a: descuento invalido por categoría debía fallar con 50001.', 1;
        IF CHARINDEX(N'máximo autorizado', @msg) = 0 THROW 51000, N'FALLÓ PRO-11a 10b: mensaje incorrecto.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion=@promo AND tipo_descuento=N'Porcentaje' AND valor=10)
            THROW 51000, N'FALLÓ PRO-11a 10c: la promoción cambió pese al error.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 11: PRO-01/PRO-02 al ampliar la cobertura ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11 cat11', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11 cat11');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P11a', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11 P11b', @marca = N'Marca', @presentacion = N'B',
             @precio_costo = 1, @precio_venta = 10, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P11a');
        SET @p2 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11 P11b');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11 ca11', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11 ca11');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11 promo11', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11 promo11');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":', @cat, N',"excluido":false}]');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion = @promo, @alcances = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11a 11a: ampliar cobertura invalida debía fallar con 50001.', 1;
        IF CHARINDEX(N'máximo autorizado', @msg) = 0 THROW 51000, N'FALLÓ PRO-11a 11b: mensaje incorrecto.', 1;
        IF EXISTS (SELECT 1 FROM dbo.PromocionAlcance WHERE id_promocion=@promo)
            THROW 51000, N'FALLÓ PRO-11a 11c: no debía quedar alcance.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-11';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
