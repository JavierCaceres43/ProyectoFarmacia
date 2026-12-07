/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-09 (fn_PromocionVigente desempate)

   Cuando el ORDER BY queda empatado en el descuento,
   TOP (1) devuelve una fila arbitraria. Se agrega pr.id_promocion
   como desempate determinista. Misma firma y salida.

   Casos:
     1. Empate exacto en descuento unitario: devuelve una sola fila
        y elige el id_promocion menor.
     2. Sin empate: sigue eligiendo la promocion de mayor descuento.
     3. Se conservan los topes heredados (PRO-01/PRO-02): promocion
        forzada al 60 % con tope 50 entrega como maximo el 50 %
        (sin que el piso reduzca por debajo del costo).
     4. Contrato: OBJECT_DEFINITION contiene
        'ORDER BY b.bruto DESC, pr.id_promocion'.

   Cada caso en su propio BEGIN TRAN ... ROLLBACK. No deja datos.
   Los CATCH internos solo capturan numero y mensaje; el CATCH
   exterior revierte y relanza. SET XACT_ABORT OFF. Sin % en los
   mensajes. Sin tablas temporales. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-09: no existe el usuario admin.', 1;

DECLARE @hoy DATE, @ini DATE, @fin DATE;
DECLARE @cat INT, @p1 INT, @camp INT, @promo INT, @promo2 INT, @promo1_id INT, @promo2_id INT;
DECLARE @j NVARCHAR(MAX);
DECLARE @n INT, @def NVARCHAR(MAX);
DECLARE @id_esperado INT;

SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @ini = DATEADD(DAY,-1,@hoy);
SET @fin = DATEADD(DAY,30,@hoy);

BEGIN TRY
    /* ---------- Caso 1: empate -> id_promocion menor ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO09 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO09 cat1');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO09 P1', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO09 P1');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO09 ca1', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO09 ca1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO09 promo1',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo1_id = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO09 promo1');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo1_id, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO09 ca2', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO09 ca2');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO09 promo2',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2_id = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO09 promo2');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2_id, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        SET @n = (SELECT COUNT(*) FROM dbo.fn_PromocionVigente(@p1, 100));
        IF @n <> 1 THROW 51000, N'FALLÓ PRO-09 1a: con empate debía devolver 1 fila.', 1;

        SET @n = (SELECT id_promocion FROM dbo.fn_PromocionVigente(@p1, 100));
        SET @id_esperado = CASE WHEN @promo1_id < @promo2_id THEN @promo1_id ELSE @promo2_id END;
        IF @n <> @id_esperado THROW 51000, N'FALLÓ PRO-09 1b: no eligió el id_promocion menor.', 1;
    ROLLBACK;

    /* ---------- Caso 2: sin empate -> mayor descuento ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO09 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO09 cat3');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO09 P3', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO09 P3');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO09 ca3', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO09 ca3');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO09 promo3',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo1_id = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO09 promo3');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo1_id, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO09 ca4', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO09 ca4');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO09 promo4',
             @tipo_descuento = N'Porcentaje', @valor = 20, @id_usuario = @admin;
        SET @promo2_id = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO09 promo4');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2_id, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        SET @n = (SELECT id_promocion FROM dbo.fn_PromocionVigente(@p1, 100));
        IF @n <> @promo2_id THROW 51000, N'FALLÓ PRO-09 2a: no eligió la promoción de mayor descuento.', 1;
        IF @n = @promo1_id THROW 51000, N'FALLÓ PRO-09 2b: eligió la promoción con menor descuento.', 1;
    ROLLBACK;

    /* ---------- Caso 3: topes heredados (forzado 60 %, tope 50) ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO09 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO09 cat5');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO09 P5', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO09 P5');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO09 ca5', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO09 ca5');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO09 promo5',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO09 promo5');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        UPDATE dbo.Promocion SET valor = 60 WHERE id_promocion = @promo;   -- dato forzado

        IF (SELECT descuento_unitario FROM dbo.fn_PromocionVigente(@p1, 100)) <> 50.00
            THROW 51000, N'FALLÓ PRO-09 3a: el descuento no fue recortado al máximo autorizado.', 1;
    ROLLBACK;

    /* ---------- Caso 4: contrato del ORDER BY ---------- */
    BEGIN TRAN;
        SET @def = OBJECT_DEFINITION(OBJECT_ID(N'dbo.fn_PromocionVigente'));
        IF @def IS NULL THROW 51000, N'FALLÓ PRO-09 4a: la función no existe.', 1;
        IF CHARINDEX(N'ORDER BY b.bruto DESC, pr.id_promocion', @def) = 0
            THROW 51000, N'FALLÓ PRO-09 4b: el ORDER BY no tiene el desempate por id_promocion.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-09';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
