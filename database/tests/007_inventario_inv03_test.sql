/* =====================================================================
   FARMACIA MAMAN - Prueba INV-03
   usp_Lote_Listar debe mostrar disponible solo para lotes Disponibles y
   vigentes, y agregar stock_no_vendible al final.

   Casos:
     0. Estructura del result set: 10 columnas en el orden esperado.
     1. Lote Disponible vigente, 10 uds con 3 reservadas -> disponible 7,
        stock_no_vendible 0.
     2. Lote Vencido con 50 uds -> disponible 0, stock_no_vendible 50.
     3. Lote Bloqueado -> disponible 0, stock_no_vendible = cantidad.
     4. Lote Disponible con fecha vencida -> disponible 0,
        stock_no_vendible = cantidad.
     5. Lote Disponible con fecha_vencimiento NULL -> disponible =
        cantidad - reservada.
     6. Lote Vencido con cantidad_reservada 5 -> cantidad_reservada sigue
        mostrando 5.
     7. Coherencia con usp_Inventario_ConsultarExistencias.
     8. Usuario inexistente (-1) -> 50003 con su mensaje.

   Todo ocurre dentro de una unica transaccion BEGIN TRAN ... ROLLBACK.
   Los CATCH internos solo capturan ERROR_NUMBER() y ERROR_MESSAGE() sin
   ROLLBACK; el CATCH externo hace ROLLBACK y THROW. No se usa
   SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @cols NVARCHAR(MAX);
DECLARE @sum_disp INT, @sum_novend INT, @exist_disp INT, @exist_novend INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ INV-03: no existe el usuario admin.', 1;

    BEGIN TRAN;

    /* ---------- Caso 0: estructura del result set ---------- */
    SELECT @cols = STRING_AGG(name, N',') WITHIN GROUP (ORDER BY column_ordinal)
    FROM sys.dm_exec_describe_first_result_set_for_object(OBJECT_ID(N'dbo.usp_Lote_Listar'), NULL);
    IF ISNULL(@cols, N'') <> N'id_lote,numero_lote,fecha_ingreso,fecha_vencimiento,cantidad,cantidad_reservada,disponible,estado,dias_para_vencer,stock_no_vendible'
        THROW 51000, N'Falta la columna stock_no_vendible al final de usp_Lote_Listar.', 1;

    /* ---------- Preparacion ---------- */
    EXEC dbo.usp_Categoria_Registrar @nombre = N'INV03 cat', @id_usuario = @admin;
    SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV03 cat');
    EXEC dbo.usp_Producto_Registrar
         @nombre = N'Prod INV03', @marca = N'Marca INV03', @presentacion = N'Pres INV03',
         @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
         @id_categoria = @cat, @id_usuario = @admin;
    SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV03' AND marca = N'Marca INV03');
    IF @prod IS NULL THROW 51000, N'FALLÓ INV-03: no se pudo crear el producto de prueba.', 1;

    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LA', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 10, 3, N'Disponible');
    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LB', DATEADD(DAY, -30, CAST(SYSDATETIME() AS DATE)), 50, 0, N'Vencido');
    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LC', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 20, 0, N'Bloqueado');
    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LD', DATEADD(DAY, -30, CAST(SYSDATETIME() AS DATE)), 15, 2, N'Disponible');
    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LE', NULL, 8, 2, N'Disponible');
    INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
    VALUES (@prod, N'INV03-LF', DATEADD(DAY, -30, CAST(SYSDATETIME() AS DATE)), 5, 5, N'Vencido');

    CREATE TABLE #res (
        id_lote INT,
        numero_lote NVARCHAR(50) COLLATE DATABASE_DEFAULT,
        fecha_ingreso DATE,
        fecha_vencimiento DATE,
        cantidad INT,
        cantidad_reservada INT,
        disponible INT,
        estado NVARCHAR(12) COLLATE DATABASE_DEFAULT,
        dias_para_vencer INT,
        stock_no_vendible INT
    );
    INSERT INTO #res (id_lote, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada, disponible, estado, dias_para_vencer, stock_no_vendible)
    EXEC dbo.usp_Lote_Listar @id_producto = @prod, @incluir_agotados = 1, @id_usuario_consulta = @admin;

    /* ---------- Caso 1 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LA' AND disponible = 7 AND stock_no_vendible = 0)
        THROW 51000, N'FALLÓ INV-03 1: lote Disponible vigente debía tener disponible 7 y stock_no_vendible 0.', 1;

    /* ---------- Caso 2 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LB' AND disponible = 0 AND stock_no_vendible = 50)
        THROW 51000, N'FALLÓ INV-03 2: lote Vencido debía tener disponible 0 y stock_no_vendible 50.', 1;

    /* ---------- Caso 3 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LC' AND disponible = 0 AND stock_no_vendible = 20)
        THROW 51000, N'FALLÓ INV-03 3: lote Bloqueado debía tener disponible 0 y stock_no_vendible igual a cantidad.', 1;

    /* ---------- Caso 4 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LD' AND disponible = 0 AND stock_no_vendible = 15)
        THROW 51000, N'FALLÓ INV-03 4: lote Disponible con fecha vencida debía tener disponible 0 y stock_no_vendible igual a cantidad.', 1;

    /* ---------- Caso 5 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LE' AND disponible = 6 AND stock_no_vendible = 0)
        THROW 51000, N'FALLÓ INV-03 5: lote Disponible con fecha NULL debía tener disponible = cantidad - reservada.', 1;

    /* ---------- Caso 6 ---------- */
    IF NOT EXISTS (SELECT 1 FROM #res WHERE numero_lote = N'INV03-LF' AND cantidad_reservada = 5)
        THROW 51000, N'FALLÓ INV-03 6: cantidad_reservada debía seguir mostrando 5.', 1;

    /* ---------- Caso 7: coherencia ---------- */
    CREATE TABLE #exist (
        id_producto INT,
        nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        marca NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        presentacion NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        categoria NVARCHAR(100) COLLATE DATABASE_DEFAULT,
        stock_minimo INT,
        stock_disponible INT,
        stock_reservado INT,
        stock_no_vendible INT
    );
    INSERT INTO #exist (id_producto, nombre, marca, presentacion, categoria, stock_minimo, stock_disponible, stock_reservado, stock_no_vendible)
    EXEC dbo.usp_Inventario_ConsultarExistencias @id_producto = @prod, @id_usuario_consulta = @admin;

    SET @sum_disp = (SELECT COALESCE(SUM(disponible), 0) FROM #res);
    SET @sum_novend = (SELECT COALESCE(SUM(stock_no_vendible), 0) FROM #res);
    SET @exist_disp = (SELECT stock_disponible FROM #exist WHERE id_producto = @prod);
    SET @exist_novend = (SELECT stock_no_vendible FROM #exist WHERE id_producto = @prod);

    IF @sum_disp <> @exist_disp OR @sum_novend <> @exist_novend
        THROW 51000, N'FALLÓ INV-03 7: la suma de disponible y stock_no_vendible no coincide con usp_Inventario_ConsultarExistencias.', 1;

    /* ---------- Caso 8: usuario inexistente ---------- */
    SET @n = 0; SET @msg = NULL;
    BEGIN TRY
        INSERT INTO #res (id_lote, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada, disponible, estado, dias_para_vencer, stock_no_vendible)
        EXEC dbo.usp_Lote_Listar @id_producto = @prod, @incluir_agotados = 1, @id_usuario_consulta = -1;
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
        SET @msg = ERROR_MESSAGE();
    END CATCH
    IF @n <> 50003
        THROW 51000, N'FALLÓ INV-03 8a: usuario inexistente debía fallar con 50003.', 1;
    IF CHARINDEX(N'No tiene permiso para consultar el inventario.', ISNULL(@msg, N'')) = 0
        THROW 51000, N'FALLÓ INV-03 8b: el mensaje de permiso no es el esperado.', 1;

    ROLLBACK;
    PRINT N'PRUEBAS COMPLETADAS INV-03';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO