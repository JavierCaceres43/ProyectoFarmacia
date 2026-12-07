/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-11b (usp_Promocion_Simular)

   Simulacion read-only por promoción: cobertura producto + categoría +
   marca menos exclusiones; precio, descuento real, final, costo,
   margen y advertencia. Mismas reglas que fn_PromocionVigente.
   No cambia datos.

   Casos:
     1. Cobertura por producto; precio/descuento/final/margen; read-only.
     2. Cobertura por categoría.
     3. Cobertura por marca.
     4. Exclusión por producto.
     5. Promoción sin cobertura -> 0.
     6. Fuerza valor 90 en Monto; salida con tope maxpct; resultado 50
        sobre precio 100; no sobrepasa cap_eff.
     7. Advertencia 'Queda en el piso'.
     8. @id_promocion inexistente -> 50001.
     9. Sin permiso -> 50003.

   Cada caso en BEGIN TRAN ... ROLLBACK. No deja datos.
   CATCH internos solo numero/mensaje; CATCH externo revierte y
   relanza. SET XACT_ABORT OFF. CHARINDEX. Sin LIKE. Sin %.
   Temp tables con COLLATE DATABASE_DEFAULT. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-11b: no existe el usuario admin.', 1;

DECLARE @hoy DATE, @ini DATE, @fin DATE;
DECLARE @cat INT, @p1 INT, @camp INT, @promo INT;
DECLARE @j NVARCHAR(MAX), @n INT, @msg NVARCHAR(400);
DECLARE @hist_before INT;

CREATE TABLE #s(
    id_producto INT NULL,
    nombre NVARCHAR(300) COLLATE DATABASE_DEFAULT NULL,
    marca NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    presentacion NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    precio_venta DECIMAL(12,2) NULL,
    descuento DECIMAL(12,2) NULL,
    precio_final DECIMAL(12,2) NULL,
    precio_costo DECIMAL(12,2) NULL,
    margen DECIMAL(12,2) NULL,
    margen_pct DECIMAL(9,2) NULL,
    advertencia NVARCHAR(50) COLLATE DATABASE_DEFAULT NULL
);

SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @ini = DATEADD(DAY,-1,@hoy);
SET @fin = DATEADD(DAY,30,@hoy);

BEGIN TRY
    /* ---------- Caso 1: cobertura por producto + read-only ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11S cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11S cat1');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11S P1', @marca = N'Marca X', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11S P1');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11S ca1', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO11S ca1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO11S promo1', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO11S promo1');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad);
        DELETE FROM #s;
        INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion = @promo, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #s) <> 1 THROW 51000, N'FALLÓ PRO-11b 1a: se esperaba 1 fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #s WHERE id_producto=@p1 AND precio_venta=100.00 AND descuento=10.00
                       AND precio_final=90.00 AND precio_costo=20.00 AND margen=70.00 AND margen_pct IS NOT NULL)
            THROW 51000, N'FALLÓ PRO-11b 1b: precio, descuento, final o margen incorrectos.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad) <> @hist_before
            THROW 51000, N'FALLÓ PRO-11b 1c: la simulación no es read-only.', 1;
    ROLLBACK;

    /* ---------- Caso 2: cobertura por categoría ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11S cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO11S cat2');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO11S P2', @marca = N'Marca', @presentacion = N'U', @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO11S P2');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO11S ca2', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca2');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo2',@tipo_descuento=N'Porcentaje',@valor=10,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo2');
        SET @j = CONCAT(N'[{"tipo":"Categoria","id_categoria":',@cat,N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion=@promo,@alcances=@j,@id_usuario=@admin;
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF (SELECT COUNT(*) FROM #s WHERE id_producto=@p1) <> 1 THROW 51000, N'FALLÓ PRO-11b 2: no incluyó categoría.', 1;
    ROLLBACK;

    /* ---------- Caso 3: cobertura por marca ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO11S cat3', @id_usuario = @admin; SET @cat=(SELECT id_categoria FROM dbo.Categoria WHERE nombre=N'PRO11S cat3');
        EXEC dbo.usp_Producto_Registrar @nombre=N'PRO11S P3',@marca=N'PRO11S marca',@presentacion=N'U',@precio_costo=20,@precio_venta=100,@controla_lote=0,@stock_minimo=0,@id_categoria=@cat,@id_usuario=@admin; SET @p1=(SELECT id_producto FROM dbo.Producto WHERE nombre=N'PRO11S P3');
        EXEC dbo.usp_Campana_Registrar @nombre=N'PRO11S ca3',@tipo=N'Descuento',@fecha_inicio=@ini,@fecha_fin=@fin,@id_usuario=@admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca3');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo3',@tipo_descuento=N'Porcentaje',@valor=10,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo3');
        SET @j=N'[{"tipo":"Marca","marca":"PRO11S marca","excluido":false}]'; EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion=@promo,@alcances=@j,@id_usuario=@admin;
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF (SELECT COUNT(*) FROM #s WHERE id_producto=@p1) <> 1 THROW 51000, N'FALLÓ PRO-11b 3: no incluyó marca.', 1;
    ROLLBACK;

    /* ---------- Caso 4: exclusión por producto ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre=N'PRO11S cat4',@id_usuario=@admin; SET @cat=(SELECT id_categoria FROM dbo.Categoria WHERE nombre=N'PRO11S cat4');
        EXEC dbo.usp_Producto_Registrar @nombre=N'PRO11S P4',@marca=N'Marca',@presentacion=N'U',@precio_costo=20,@precio_venta=100,@controla_lote=0,@stock_minimo=0,@id_categoria=@cat,@id_usuario=@admin; SET @p1=(SELECT id_producto FROM dbo.Producto WHERE nombre=N'PRO11S P4');
        EXEC dbo.usp_Campana_Registrar @nombre=N'PRO11S ca4',@tipo=N'Descuento',@fecha_inicio=@ini,@fecha_fin=@fin,@id_usuario=@admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca4');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo4',@tipo_descuento=N'Porcentaje',@valor=10,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo4');
        SET @j=CONCAT(N'[{"tipo":"Categoria","id_categoria":',@cat,N',"excluido":false}]'); EXEC dbo.usp_Promocion_AsignarAlcance @id_promocion=@promo,@alcances=@j,@id_usuario=@admin;
        SET @j=CONCAT(N'[{"id_producto":',@p1,N',"excluido":true}]'); EXEC dbo.usp_Promocion_AsignarProductos @id_promocion=@promo,@productos=@j,@id_usuario=@admin;
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF EXISTS (SELECT 1 FROM #s WHERE id_producto=@p1) THROW 51000, N'FALLÓ PRO-11b 4: exclusión no tuvo prioridad.', 1;
    ROLLBACK;

    /* ---------- Caso 5: promoción sin cobertura ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Campana_Registrar @nombre=N'PRO11S ca5',@tipo=N'Descuento',@fecha_inicio=@ini,@fecha_fin=@fin,@id_usuario=@admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca5');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo5',@tipo_descuento=N'Porcentaje',@valor=10,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo5');
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF (SELECT COUNT(*) FROM #s) <> 0 THROW 51000, N'FALLÓ PRO-11b 5: sin cobertura no debe dar filas.', 1;
    ROLLBACK;

    /* ---------- Caso 6: topes PRO-01 + cap_eff ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre=N'PRO11S cat6',@id_usuario=@admin; SET @cat=(SELECT id_categoria FROM dbo.Categoria WHERE nombre=N'PRO11S cat6');
        EXEC dbo.usp_Producto_Registrar @nombre=N'PRO11S P6',@marca=N'Marca',@presentacion=N'U',@precio_costo=20,@precio_venta=100,@controla_lote=0,@stock_minimo=0,@id_categoria=@cat,@id_usuario=@admin; SET @p1=(SELECT id_producto FROM dbo.Producto WHERE nombre=N'PRO11S P6');
        EXEC dbo.usp_Campana_Registrar @nombre=N'PRO11S ca6',@tipo=N'Descuento',@fecha_inicio=@ini,@fecha_fin=@fin,@id_usuario=@admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca6');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo6',@tipo_descuento=N'Monto',@valor=5,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo6');
        SET @j=CONCAT(N'[{"id_producto":',@p1,N',"excluido":false}]'); EXEC dbo.usp_Promocion_AsignarProductos @id_promocion=@promo,@productos=@j,@id_usuario=@admin;
        UPDATE dbo.Promocion SET valor=90 WHERE id_promocion=@promo;   -- dato forzado
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF NOT EXISTS (SELECT 1 FROM #s WHERE id_producto=@p1 AND descuento=50.00 AND precio_final=50.00)
            THROW 51000, N'FALLÓ PRO-11b 6a: no respetó cap_eff / maxpct.', 1;
        IF EXISTS (SELECT 1 FROM #s WHERE id_producto=@p1 AND descuento > 50.00) THROW 51000, N'FALLÓ PRO-11b 6b: descuento sobre cap.', 1;
    ROLLBACK;

    /* ---------- Caso 7: advertencia piso ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre=N'PRO11S cat7',@id_usuario=@admin; SET @cat=(SELECT id_categoria FROM dbo.Categoria WHERE nombre=N'PRO11S cat7');
        EXEC dbo.usp_Producto_Registrar @nombre=N'PRO11S P7',@marca=N'Marca',@presentacion=N'U',@precio_costo=80,@precio_venta=100,@controla_lote=0,@stock_minimo=0,@id_categoria=@cat,@id_usuario=@admin; SET @p1=(SELECT id_producto FROM dbo.Producto WHERE nombre=N'PRO11S P7');
        UPDATE dbo.Producto SET precio_minimo_venta=90 WHERE id_producto=@p1;
        EXEC dbo.usp_Campana_Registrar @nombre=N'PRO11S ca7',@tipo=N'Descuento',@fecha_inicio=@ini,@fecha_fin=@fin,@id_usuario=@admin; SET @camp=(SELECT id_campana FROM dbo.Campana WHERE nombre=N'PRO11S ca7');
        EXEC dbo.usp_Promocion_Registrar @id_campana=@camp,@nombre=N'PRO11S promo7',@tipo_descuento=N'Porcentaje',@valor=10,@id_usuario=@admin; SET @promo=(SELECT id_promocion FROM dbo.Promocion WHERE nombre=N'PRO11S promo7');
        SET @j=CONCAT(N'[{"id_producto":',@p1,N',"excluido":false}]'); EXEC dbo.usp_Promocion_AsignarProductos @id_promocion=@promo,@productos=@j,@id_usuario=@admin;
        DELETE FROM #s; INSERT INTO #s EXEC dbo.usp_Promocion_Simular @id_promocion=@promo,@id_usuario_consulta=@admin;
        IF NOT EXISTS (SELECT 1 FROM #s WHERE id_producto=@p1 AND precio_final=90.00 AND advertencia=N'Queda en el piso')
            THROW 51000, N'FALLÓ PRO-11b 7: advertencia piso incorrecta.', 1;
    ROLLBACK;

    /* ---------- Caso 8: promoción inexistente ---------- */
    BEGIN TRAN;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Promocion_Simular @id_promocion=-1,@id_usuario_consulta=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-11b 8a: inexistente debía dar 50001.', 1;
        IF @msg <> N'La promoción no existe.' THROW 51000, N'FALLÓ PRO-11b 8b: mensaje incorrecto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 9: sin permiso ---------- */
    BEGIN TRAN;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Promocion_Simular @id_promocion=1,@id_usuario_consulta=0; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-11b 9a: sin permiso debía dar 50003.', 1;
        IF @msg <> N'No tiene permiso para gestionar promociones.' THROW 51000, N'FALLÓ PRO-11b 9b: mensaje incorrecto.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-11';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
