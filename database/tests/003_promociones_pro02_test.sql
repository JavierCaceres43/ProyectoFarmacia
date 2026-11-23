/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-02
   Precio mínimo de venta por producto: el piso (mínimo o, si no hay,
   el costo) no puede ser superado por ninguna promoción.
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
DECLARE @cat INT, @p INT, @p2 INT, @camp INT, @promo INT, @n INT, @msg NVARCHAR(400);
DECLARE @j NVARCHAR(MAX), @desc DECIMAL(12,2), @vend INT, @caja INT, @ses INT, @venta INT;
DECLARE @costo DECIMAL(12,4);

BEGIN TRY
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-02: no existe el usuario admin.', 1;

    /* ---------- 1. Columna precio_minimo_venta ---------- */
    PRINT N'PRO-02 1: columna existe';
    IF COL_LENGTH('dbo.Producto','precio_minimo_venta') IS NULL
        THROW 51000, N'FALLÓ PRO-02 1: la columna no existe.', 1;

    /* ---------- 2. Registrar con mínimo < costo: rechazo ---------- */
    PRINT N'PRO-02 2: Registrar mínimo < costo';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
                 @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 40;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 2: mínimo < costo debía rechazarse.', 1;

    /* ---------- 3. Registrar con mínimo = costo (frontera): ok ---------- */
    PRINT N'PRO-02 3: Registrar mínimo = costo';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        IF (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @p) <> 50
            THROW 51000, N'FALLÓ PRO-02 3a: no se guardó el mínimo.', 1;
        ROLLBACK;

    /* ---------- 4. Registrar con mínimo NULL: ok ---------- */
    PRINT N'PRO-02 4: Registrar mínimo NULL';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        IF (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @p) IS NOT NULL
            THROW 51000, N'FALLÓ PRO-02 4: mínimo debía ser NULL.', 1;
        ROLLBACK;

    /* ---------- 5. Registrar con mínimo > precio_venta: rechazo ---------- */
    PRINT N'PRO-02 5: Registrar mínimo > precio_venta';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
                 @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 120;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 5: mínimo > precio_venta debía rechazarse.', 1;

    /* ---------- 6. Modificar con mínimo < costo: rechazo ---------- */
    PRINT N'PRO-02 6: Modificar mínimo < costo';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar @id_producto = @p, @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 60, @precio_venta = 100,
                 @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 6: mínimo < costo nuevo debía rechazarse.', 1;

    /* ---------- 7. Modificar con mínimo = costo (frontera): ok ---------- */
    PRINT N'PRO-02 7: Modificar mínimo = costo';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Producto_Modificar @id_producto = @p, @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 60, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 60;
        IF (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @p) <> 60
            THROW 51000, N'FALLÓ PRO-02 7a: no se actualizó el mínimo.', 1;
        ROLLBACK;

    /* ---------- 8. Modificar con NULL conserva el mínimo ---------- */
    PRINT N'PRO-02 8: Modificar con NULL conserva mínimo';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Producto_Modificar @id_producto = @p, @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        IF (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @p) <> 50
            THROW 51000, N'FALLÓ PRO-02 8: NULL debía conservar el mínimo (50).', 1;
        ROLLBACK;

    /* ---------- 9. Modificar con categoría deshabilitada: rechazo (CAT-03) ---------- */
    PRINT N'PRO-02 9: Modificar categoría deshabilitada';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        UPDATE dbo.Categoria SET estado = N'Deshabilitada' WHERE id_categoria = @cat;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Producto_Modificar @id_producto = @p, @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 50, @precio_venta = 100,
                 @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 50;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 9: categoría deshabilitada debía rechazarse.', 1;

    /* ---------- 10. Asignar Monto 50 a producto con piso 90: rechazo ---------- */
    PRINT N'PRO-02 10: Asignar Monto 50, piso 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 50monto', @tipo_descuento = N'Monto', @valor = 50, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 50monto');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 10: Monto 50 con piso 90 debía rechazarse.', 1;

    /* ---------- 11. Asignar Monto 50 sin mínimo, costo 60: rechazo (piso=costo) ---------- */
    PRINT N'PRO-02 11: Asignar Monto 50, piso=costo 60';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 60, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 50monto', @tipo_descuento = N'Monto', @valor = 50, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 50monto');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 11: Monto 50 con piso=costo 60 debía rechazarse.', 1;

    /* ---------- 12. Asignar Monto 50 con excluido=true: ok ---------- */
    PRINT N'PRO-02 12: excluido=true';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 50monto', @tipo_descuento = N'Monto', @valor = 50, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 50monto');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":true}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoPromocion WHERE id_promocion = @promo AND id_producto = @p AND excluido = 1)
            THROW 51000, N'FALLÓ PRO-02 12: excluido debía guardarse.', 1;
        ROLLBACK;

    /* ---------- 13. Asignar 10% a producto piso 90, precio 100: ok (final=piso) ---------- */
    PRINT N'PRO-02 13: Asignar 10%, piso 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        ROLLBACK;

    /* ---------- 14. Configurar descuento Monto 20 con piso 90: rechazo, valor intacto ---------- */
    PRINT N'PRO-02 14: Configurar Monto 20, piso 90';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 20, @id_usuario = @admin, @id_producto_ejemplo = @p;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 14: configurar Monto 20 debía fallar.', 1;
        IF (SELECT tipo_descuento FROM dbo.Promocion WHERE id_promocion = @promo) <> N'Porcentaje'
           OR (SELECT valor FROM dbo.Promocion WHERE id_promocion = @promo) <> 10
            THROW 51000, N'FALLÓ PRO-02 14b: la promoción no debía cambiar.', 1;
        ROLLBACK;

    /* ---------- 15. Configurar descuento Monto 10 (final=piso): ok + preview ---------- */
    PRINT N'PRO-02 15: Configurar Monto 10';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 10pct', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 10pct');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        CREATE TABLE #preview(id_producto INT, nombre NVARCHAR(150) COLLATE DATABASE_DEFAULT, precio_original DECIMAL(12,2),
                              descuento DECIMAL(12,2), precio_final DECIMAL(12,2));
        INSERT #preview EXEC dbo.usp_Promocion_ConfigurarDescuento @id_promocion = @promo, @tipo_descuento = N'Monto', @valor = 10,
             @id_usuario = @admin, @id_producto_ejemplo = @p;
        IF (SELECT valor FROM dbo.Promocion WHERE id_promocion = @promo) <> 10
            THROW 51000, N'FALLÓ PRO-02 15a: Monto 10 debía actualizar el valor.', 1;
        IF (SELECT descuento FROM #preview WHERE id_producto = @p) <> 10.00
           OR (SELECT precio_final FROM #preview WHERE id_producto = @p) <> 90.00
            THROW 51000, N'FALLÓ PRO-02 15b: preview incorrecto.', 1;
        DROP TABLE #preview;
        ROLLBACK;

    /* ---------- 16. fn_PromocionVigente piso 95, precio 100: descuento <= 5 ---------- */
    PRINT N'PRO-02 16: función piso 95';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 95;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 90monto');
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) VALUES (@promo,@p,0);
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p, 100);
        IF @desc IS NULL OR @desc > 5.00 THROW 51000, N'FALLÓ PRO-02 16: descuento debía ser <= 5.00.', 1;
        ROLLBACK;

    /* ---------- 17. fn_PromocionVigente piso 100, precio 100: sin fila ---------- */
    PRINT N'PRO-02 17: función piso 100';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 100;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 90monto');
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) VALUES (@promo,@p,0);
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p, 100);
        IF @desc IS NOT NULL THROW 51000, N'FALLÓ PRO-02 17: con piso=precio no debía aplicar promoción.', 1;
        ROLLBACK;

    /* ---------- 18. fn_PromocionVigente FLOOR: costo 100.005, precio 150 ---------- */
    PRINT N'PRO-02 18: función FLOOR';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 100.005, @precio_venta = 150,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 90monto', @tipo_descuento = N'Monto', @valor = 90, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 90monto');
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) VALUES (@promo,@p,0);
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        SET @desc = NULL;
        SELECT @desc = descuento_unitario FROM dbo.fn_PromocionVigente(@p, 150);
        IF @desc IS NULL OR @desc <> 49.99 THROW 51000, N'FALLÓ PRO-02 18: descuento debía ser 49.99 (FLOOR).', 1;
        ROLLBACK;

    /* ---------- 19. Venta con promoción vigente (caso feliz) ---------- */
    PRINT N'PRO-02 19: Venta con promo vigente';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO02 P', @marca = N'M', @presentacion = N'U', @precio_costo = 100, @precio_venta = 150,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 140;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO02 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'PRO02-L1', 10);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 5pct', @tipo_descuento = N'Porcentaje', @valor = 5, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 5pct');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO02 vendedor', @usuario = N'pro02_vendedor', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro02_vendedor');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO02 caja', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO02 caja');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"cantidad":2}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        IF (SELECT descuento_promo FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p) <> 15.00
            THROW 51000, N'FALLÓ PRO-02 19a: descuento_promo debía ser 15.00.', 1;
        IF (SELECT subtotal FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p) <> 285.00
            THROW 51000, N'FALLÓ PRO-02 19b: subtotal debía ser 285.00.', 1;
        IF (SELECT total FROM dbo.Venta WHERE id_venta = @venta) <> 285.00
           OR (SELECT descuento_total FROM dbo.Venta WHERE id_venta = @venta) <> 15.00
            THROW 51000, N'FALLÓ PRO-02 19c: total/descuento incorrectos.', 1;

    /* ---------- 20. Venta con piso subido a 148 (red de seguridad) ---------- */
    PRINT N'PRO-02 20: Venta con piso subido';
    UPDATE dbo.Producto SET precio_minimo_venta = 148 WHERE id_producto = @p;
    SET @j = CONCAT(N'[{"id_producto":', @p, N',"cantidad":2}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
    SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
    IF (SELECT descuento_promo FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p) <> 4.00
        THROW 51000, N'FALLÓ PRO-02 20a: descuento debía ser 4.00 (recorte).', 1;
    IF (SELECT subtotal FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p) <> 296.00
        THROW 51000, N'FALLÓ PRO-02 20b: subtotal debía ser 296.00.', 1;

    /* ---------- 21. Venta con piso 150 (=precio): sin promo ---------- */
    PRINT N'PRO-02 21: Venta con piso=precio';
    UPDATE dbo.Producto SET precio_minimo_venta = 150 WHERE id_producto = @p;
    SET @j = CONCAT(N'[{"id_producto":', @p, N',"cantidad":2}]');
    EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
    SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
    IF (SELECT descuento_promo FROM dbo.DetalleVenta WHERE id_venta = @venta AND id_producto = @p) <> 0.00
        THROW 51000, N'FALLÓ PRO-02 21a: no debía aplicar promoción.', 1;
    IF (SELECT total FROM dbo.Venta WHERE id_venta = @venta) <> 300.00
        THROW 51000, N'FALLÓ PRO-02 21b: total debía ser 300.00.', 1;
    ROLLBACK;

    /* ---------- 22. Rechazo por piso con nombre "Alcohol 70%" ---------- */
    PRINT N'PRO-02 22: Alcohol 70%';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'Alcohol 70%', @marca = N'M', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin, @precio_minimo_venta = 90;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Alcohol 70%');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO02 camp', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO02 camp');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO02 50monto', @tipo_descuento = N'Monto', @valor = 50, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO02 50monto');
        SET @j = CONCAT(N'[{"id_producto":', @p, N',"excluido":false}]');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-02 22: debía rechazarse.', 1;
        IF ISNULL(@msg, N'') NOT LIKE N'%Alcohol 70[%]%' THROW 51000, N'FALLÓ PRO-02 22: el mensaje no incluye "Alcohol 70%".', 1;

    PRINT N'PRUEBAS COMPLETADAS PRO-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
