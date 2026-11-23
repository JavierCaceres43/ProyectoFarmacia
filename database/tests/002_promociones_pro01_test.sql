/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-01
   El tope DESCUENTO_PROMO_MAX_PORC (50) debe aplicar tambien a Monto:
     - usp_Promocion_AsignarProductos rechaza un Monto cuyo porcentaje
       efectivo por producto supere el maximo.
     - usp_Promocion_ConfigurarDescuento rechaza lo mismo para los
       productos ya asignados.
     - fn_PromocionVigente recorta el descuento unitario al maximo, como
       red de seguridad (incluso con datos creados antes de la migracion).
   Tambien comprueba que una venta con promocion vigente sigue funcionando.

   Estrategia: usp_Promocion_AsignarProductos tiene SET XACT_ABORT ON; si
   falla, revierte la transaccion completa. Por eso cada caso va en su
   propio BEGIN TRAN ... ROLLBACK. Los CATCH internos solo capturan
   ERROR_NUMBER()/ERROR_MESSAGE(); el ROLLBACK se hace fuera del CATCH y
   el CATCH externo revierte y relanza. La prueba NO activa XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
DECLARE @ini DATE = DATEADD(DAY,-1,CAST(SYSDATETIME() AS DATE));
DECLARE @fin DATE = DATEADD(DAY,30,CAST(SYSDATETIME() AS DATE));
DECLARE @cat INT, @p100 INT, @p200 INT, @camp INT, @promo INT, @n INT, @msg NVARCHAR(400);
DECLARE @j NVARCHAR(MAX), @desc DECIMAL(12,2), @vend INT, @caja INT, @ses INT, @venta INT;

BEGIN TRY
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-01: no existe el usuario admin.', 1;

    /* ---------- 1. Registrar Porcentaje 90 sigue rechazándose ---------- */
    PRINT N'PRO-01 1: Registrar Porcentaje 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90pct', @tipo_descuento = N'Porcentaje', @valor = 90, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();

        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-01 1: un porcentaje de 90 debía rechazarse con 50001.', 1;

    /* ---------- 2. Registrar Monto 90 se permite (aún no hay productos) ---------- */
    PRINT N'PRO-01 2: Registrar Monto 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 90monto');
        IF @promo IS NULL THROW 51000, N'FALLÓ PRO-01 2: no se creó la promoción de Monto 90.', 1;
        ROLLBACK;

    /* ---------- 3. Asignar Monto 90 a producto de 100: rechazo (caso clave) ---------- */
    PRINT N'PRO-01 3: Asignar Monto 90 a producto de 100';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 90monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();

        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-01 3: asignar Monto 90 a un producto de 100 debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') NOT LIKE N'%máximo autorizado%' THROW 51000, N'FALLÓ PRO-01 3b: el mensaje no indica el máximo autorizado.', 1;

    /* ---------- 4. Asignar Monto 50 (frontera exacta): funciona ---------- */
    PRINT N'PRO-01 4: Asignar Monto 50 a producto de 100';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 50monto', @tipo_descuento = N'Monto', @valor = 50, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 50monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoPromocion WHERE id_promocion = @promo AND id_producto = @p100 AND excluido = 0)
            THROW 51000, N'FALLÓ PRO-01 4: Monto 50 (50 %%) debía permitirse.', 1;
        ROLLBACK;

    /* ---------- 5. Asignar Monto 51: rechazo ---------- */
    PRINT N'PRO-01 5: Asignar Monto 51 a producto de 100';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 51monto', @tipo_descuento = N'Monto', @valor = 51, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 51monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();

        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-01 5: Monto 51 (51 %%) debía rechazarse con 50001.', 1;

    /* ---------- 6. Asignar Monto 60 a dos productos: rechaza por el de 100 ---------- */
    PRINT N'PRO-01 6: Asignar Monto 60 a productos de 100 y 200';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P200', @marca = N'M', @presentacion = N'U', @precio_costo = 40, @precio_venta = 200,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p200 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P200');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 60monto', @tipo_descuento = N'Monto', @valor = 60, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 60monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false},{"id_producto":', @p200, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();

        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-01 6: Monto 60 debía rechazarse por el producto de 100.', 1;

    /* ---------- 7. Producto excluido: no se valida ni se descuenta ---------- */
    PRINT N'PRO-01 7: Monto 90 sobre producto excluido';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 90monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":true}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoPromocion WHERE id_promocion = @promo AND id_producto = @p100 AND excluido = 1)
            THROW 51000, N'FALLÓ PRO-01 7: el producto excluido debía guardarse sin validar el descuento.', 1;
        ROLLBACK;

    /* ---------- 7b. Monto 90 sobre producto con '%' en el nombre ---------- */
    PRINT N'PRO-01 7b: Monto 90 sobre producto Alcohol 70%';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Alcohol 70%', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Alcohol 70%');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 90monto');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();

        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÃ“ PRO-01 7b: asignar Monto 90 a Alcohol 70%% debÃ­a fallar con 50001.', 1;
        IF ISNULL(@msg, N'') NOT LIKE N'%Alcohol 70[%]%' THROW 51000, N'FALLÃ“ PRO-01 7b: el mensaje no incluye "Alcohol 70%%" completo.', 1;
/* ---------- 8. ConfigurarDescuento a Monto 90: rechazo y valor intacto ---------- */
    PRINT N'PRO-01 8: Configurar Monto 90 con producto de 100';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin, @id_producto_ejemplo = @p100;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-01 8: configurar Monto 90 debía fallar con 50001.', 1;
        IF (SELECT tipo_descuento FROM dbo.Promocion WHERE id_promocion = @promo) <> N'Porcentaje'
           OR (SELECT valor FROM dbo.Promocion WHERE id_promocion = @promo) <> 10
            THROW 51000, N'FALLÓ PRO-01 8b: la promoción no debía cambiar cuando la validación falla.', 1;
        ROLLBACK;

    /* ---------- 9. ConfigurarDescuento a Monto 50 (frontera): funciona y previsualiza ---------- */
    PRINT N'PRO-01 9: Configurar Monto 50';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        CREATE TABLE #preview(id_producto INT, nombre NVARCHAR(150) COLLATE DATABASE_DEFAULT, precio_original DECIMAL(12,2),
                              descuento DECIMAL(12,2), precio_final DECIMAL(12,2));
        INSERT #preview EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 50,
             @id_usuario = @admin, @id_producto_ejemplo = @p100;
        IF (SELECT valor FROM dbo.Promocion WHERE id_promocion = @promo) <> 50
            THROW 51000, N'FALLÓ PRO-01 9a: Monto 50 debía actualizar el valor.', 1;
        IF (SELECT descuento FROM #preview WHERE id_producto = @p100) <> 50.00
           OR (SELECT precio_final FROM #preview WHERE id_producto = @p100) <> 50.00
            THROW 51000, N'FALLÓ PRO-01 9b: el preview debía mostrar descuento 50.00 y precio final 50.00.', 1;
        DROP TABLE #preview;
        ROLLBACK;

    /* ---------- 10. Función: Monto 90 forzado se recorta al 50 % ---------- */
    PRINT N'PRO-01 10: fn_PromocionVigente recorta Monto 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 90monto');
        -- dato forzado: simula una promoción creada antes de la migración
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) VALUES (@promo,@p100,0);
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p100, 100);
        IF @desc IS NULL OR @desc <> 50.00 THROW 51000, N'FALLÓ PRO-01 10: la función debía recortar Monto 90 a 50.00.', 1;
        ROLLBACK;

    /* ---------- 11. Función: Porcentaje 90 forzado también se recorta ---------- */
    PRINT N'PRO-01 11: fn_PromocionVigente recorta Porcentaje 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 10pct');
        -- dato forzado: simula una promoción creada antes de la migración
        UPDATE dbo.Promocion SET valor = 90 WHERE id_promocion = @promo;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) VALUES (@promo,@p100,0);
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p100, 100);
        IF @desc IS NULL OR @desc <> 50.00 THROW 51000, N'FALLÓ PRO-01 11: la función debía recortar Porcentaje 90 a 50.00.', 1;
        ROLLBACK;

    /* ---------- 12. Función: una promoción válida del 10 % no cambia ---------- */
    PRINT N'PRO-01 12: fn_PromocionVigente conserva el 10 %';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p100, 100);
        IF @desc IS NULL OR @desc <> 10.00 THROW 51000, N'FALLÓ PRO-01 12: una promoción del 10 %% debía devolver 10.00.', 1;
        ROLLBACK;

    /* ---------- 13-14. Venta con promoción vigente y venta con dato forzado ---------- */
    PRINT N'PRO-01 13: Venta con 10 % vigente';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO01 P100', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p100 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO01 P100');
        -- atajo de prueba: no se monta compra/recepción; basta un lote disponible
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p100, N'PRO01-L1', 10);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO01 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO01 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO01 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO01 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO01 vendedor', @usuario = N'pro01_vendedor', @contrasena_cifrada = N'HASH_DE_PRUEBA',
             @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro01_vendedor');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO01 caja', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO01 caja');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
        SET @j = CONCAT(N'[{"id_producto":', @p100, N',"cantidad":1}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        IF (SELECT descuento_promo FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p100) <> 10.00
            THROW 51000, N'FALLÓ PRO-01 13a: la venta con 10 %% debía descontar 10.00.', 1;
        IF (SELECT subtotal FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p100) <> 90.00
            THROW 51000, N'FALLÓ PRO-01 13b: el subtotal debía ser 90.00.', 1;
        IF (SELECT total FROM dbo.Venta WHERE id_venta = @venta) <> 90.00
           OR (SELECT descuento_total FROM dbo.Venta WHERE id_venta = @venta) <> 10.00
            THROW 51000, N'FALLÓ PRO-01 13c: total/descuento de la venta incorrectos.', 1;

        PRINT N'PRO-01 14: Venta con Monto 90 forzado se recorta al 50 %';
        -- dato forzado: simula una promoción creada antes de la migración
        UPDATE dbo.Promocion SET tipo_descuento = N'Monto', valor = 90 WHERE id_promocion = @promo;
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        IF (SELECT descuento_promo FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p100) <> 50.00
            THROW 51000, N'FALLÓ PRO-01 14a: la función debía recortar el Monto 90 a 50.00.', 1;
        IF (SELECT subtotal FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p100) <> 50.00
            THROW 51000, N'FALLÓ PRO-01 14b: el subtotal debía ser 50.00.', 1;
        IF (SELECT total FROM dbo.Venta WHERE id_venta = @venta) <> 50.00
           OR (SELECT descuento_total FROM dbo.Venta WHERE id_venta = @venta) <> 50.00
            THROW 51000, N'FALLÓ PRO-01 14c: total/descuento de la venta forzada incorrectos.', 1;
        ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
