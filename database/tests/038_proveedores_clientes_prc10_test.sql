/* =====================================================================
   FARMACIA MAMAN - Prueba PRC-10
   Reactivar clientes y precios por proveedor.

   Casos:
     a) Cliente: deshabilitar y luego habilitar con
        usp_Cliente_Habilitar; estado 'Habilitado' e historial
        'Cliente habilitado'.
     b) usp_Cliente_Habilitar: cliente inexistente (999999) -> 50001
        "El cliente no existe."; usuario sin permiso (-1) -> 50003.
     c) Estructura: existe dbo.ProductoProveedor, con PK de dos
        columnas, dos FKs y CHECK sobre ultimo_costo.
     d) Registrar precio -> una fila e historial 'Precio de proveedor
        registrado'; repetir el mismo par -> sigue habiendo una sola
        fila, costo actualizado e historial 'Precio de proveedor
        actualizado'.
     e) Errores: costo negativo, producto inexistente, proveedor
        inexistente -> 50001 con su mensaje; sin permiso -> 50003.
     f) Listar: filtro por producto con es_mejor en el costo minimo,
        total_filas, busqueda parcial por nombre y paginacion.

   Todo en transacciones BEGIN TRAN ... ROLLBACK. CATCH internos solo
   capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; CATCH externo
   con ROLLBACK y THROW. No se usa SET XACT_ABORT ON (los procedimientos
   si lo tienen, por eso cada caso que falla va en su propio BEGIN TRAN
   con el ROLLBACK fuera del CATCH).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT;
DECLARE @cli INT, @cat INT, @prod INT, @prod_otro INT, @provA INT, @provB INT;
DECLARE @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRC-10: no existe el usuario admin.', 1;

    /* ---------- Caso a: deshabilitar y habilitar cliente ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_cli (id_cliente INT);
        INSERT INTO #res_cli (id_cliente)
        EXEC dbo.usp_Cliente_Registrar
             @nombre = N'PRC10 Cliente', @documento = N'DOC-PRC10-C', @id_usuario = @admin;
        SET @cli = (SELECT id_cliente FROM #res_cli);
        DROP TABLE #res_cli;
        IF @cli IS NULL THROW 51000, N'FALLÓ PRC-10 a1: no se obtuvo id_cliente.', 1;

        EXEC dbo.usp_Cliente_Deshabilitar @id_cliente = @cli, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND estado = N'Deshabilitado')
            THROW 51000, N'FALLÓ PRC-10 a2: el cliente debía quedar deshabilitado.', 1;

        EXEC dbo.usp_Cliente_Habilitar @id_cliente = @cli, @id_usuario = @admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @cli AND estado = N'Habilitado')
            THROW 51000, N'FALLÓ PRC-10 a3: el cliente debía quedar habilitado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Clientes' AND accion = N'Cliente habilitado'
                         AND CHARINDEX(CONCAT(N'Cliente ', @cli), referencia) > 0)
            THROW 51000, N'FALLÓ PRC-10 a4: falta el historial "Cliente habilitado".', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b1: habilitar cliente inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Habilitar @id_cliente = 999999, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-10 b1: cliente inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El cliente no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-10 b2: mensaje de cliente inexistente no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso b3: habilitar cliente sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_Cliente_Habilitar @id_cliente = 999999, @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-10 b3: sin permiso debía fallar con 50003 (cliente).', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso c: estructura de ProductoProveedor ---------- */
    IF OBJECT_ID(N'dbo.ProductoProveedor', N'U') IS NULL
        THROW 51000, N'FALLÓ PRC-10 c1: no existe la tabla ProductoProveedor.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.ProductoProveedor') AND is_primary_key = 1)
        THROW 51000, N'FALLÓ PRC-10 c2: falta la llave primaria.', 1;
    IF (SELECT COUNT(*) FROM sys.index_columns ic
        JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
        WHERE i.object_id = OBJECT_ID(N'dbo.ProductoProveedor') AND i.is_primary_key = 1
          AND ic.key_ordinal > 0) <> 2
        THROW 51000, N'FALLÓ PRC-10 c3: la llave primaria no es de dos columnas.', 1;
    IF (SELECT COUNT(*) FROM sys.foreign_keys
        WHERE parent_object_id = OBJECT_ID(N'dbo.ProductoProveedor')) <> 2
        THROW 51000, N'FALLÓ PRC-10 c4: faltan las dos llaves foráneas.', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
                   WHERE parent_object_id = OBJECT_ID(N'dbo.ProductoProveedor')
                     AND CHARINDEX(N'ultimo_costo', definition) > 0)
        THROW 51000, N'FALLÓ PRC-10 c5: falta el CHECK sobre ultimo_costo.', 1;

    /* ---------- Base para d y f: categoria, productos y proveedores ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_cat (id_categoria INT);
        INSERT INTO #res_cat (id_categoria)
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRC10 Categoria', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM #res_cat);
        DROP TABLE #res_cat;

        CREATE TABLE #res_prod (id_producto INT);
        INSERT INTO #res_prod (id_producto)
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'PRC10 Producto', @marca = N'PRC10 Marca', @presentacion = N'Caja',
             @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM #res_prod);
        DELETE FROM #res_prod;
        INSERT INTO #res_prod (id_producto)
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'PRC10 Otro', @marca = N'PRC10 Marca', @presentacion = N'Frasco',
             @precio_costo = 5, @precio_venta = 15, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod_otro = (SELECT id_producto FROM #res_prod);
        DROP TABLE #res_prod;

        CREATE TABLE #res_prov (id_proveedor INT);
        INSERT INTO #res_prov (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'PRC10 Proveedor A', @nit = N'NIT-PRC10-A', @id_usuario = @admin;
        SET @provA = (SELECT id_proveedor FROM #res_prov);
        DELETE FROM #res_prov;
        INSERT INTO #res_prov (id_proveedor)
        EXEC dbo.usp_Proveedor_Registrar
             @nombre = N'PRC10 Proveedor B', @nit = N'NIT-PRC10-B', @id_usuario = @admin;
        SET @provB = (SELECT id_proveedor FROM #res_prov);
        DROP TABLE #res_prov;

        IF @cat IS NULL OR @prod IS NULL OR @prod_otro IS NULL OR @provA IS NULL OR @provB IS NULL
            THROW 51000, N'FALLÓ PRC-10 d0: no se prepararon los datos de prueba.', 1;

        /* ---------- Caso d: registrar y actualizar precio ---------- */
        EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = @prod, @id_proveedor = @provA, @ultimo_costo = 12.5, @id_usuario = @admin;
        IF (SELECT COUNT(*) FROM dbo.ProductoProveedor
            WHERE id_producto = @prod AND id_proveedor = @provA) <> 1
            THROW 51000, N'FALLÓ PRC-10 d1: el precio no se registró.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Proveedores' AND accion = N'Precio de proveedor registrado'
                         AND CHARINDEX(CONCAT(N'Producto ', @prod), referencia) > 0)
            THROW 51000, N'FALLÓ PRC-10 d2: falta el historial de registro.', 1;

        EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = @prod, @id_proveedor = @provA, @ultimo_costo = 11.0, @id_usuario = @admin;
        IF (SELECT COUNT(*) FROM dbo.ProductoProveedor
            WHERE id_producto = @prod AND id_proveedor = @provA) <> 1
            THROW 51000, N'FALLÓ PRC-10 d3: el upsert duplicó la fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.ProductoProveedor
                       WHERE id_producto = @prod AND id_proveedor = @provA AND ultimo_costo = 11.0)
            THROW 51000, N'FALLÓ PRC-10 d4: el costo no se actualizó.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Proveedores' AND accion = N'Precio de proveedor actualizado'
                         AND CHARINDEX(CONCAT(N'Producto ', @prod), referencia) > 0)
            THROW 51000, N'FALLÓ PRC-10 d5: falta el historial de actualización.', 1;

        /* ---------- Caso f: listar, es_mejor, busqueda y paginacion ---------- */
        EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = @prod, @id_proveedor = @provB, @ultimo_costo = 9.0, @id_usuario = @admin;
        EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = @prod_otro, @id_proveedor = @provA, @ultimo_costo = 5.0, @id_usuario = @admin;

        CREATE TABLE #tmp_lista (
            id_producto INT,
            producto NVARCHAR(150) COLLATE DATABASE_DEFAULT,
            marca NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            presentacion NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            id_proveedor INT,
            proveedor NVARCHAR(120) COLLATE DATABASE_DEFAULT,
            ultimo_costo DECIMAL(12,4),
            fecha DATETIME2(0),
            mejor_costo DECIMAL(12,4),
            es_mejor BIT,
            total_filas INT);

        INSERT INTO #tmp_lista
        EXEC dbo.usp_ProductoProveedor_Listar @id_producto = @prod, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #tmp_lista) <> 2
            THROW 51000, N'FALLÓ PRC-10 f1: el filtro por producto debía devolver dos proveedores.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_lista WHERE total_filas = 2)
            THROW 51000, N'FALLÓ PRC-10 f2: total_filas no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_lista
                       WHERE id_proveedor = @provB AND es_mejor = 1 AND mejor_costo = 9.0)
            THROW 51000, N'FALLÓ PRC-10 f3: el costo mínimo debía marcarse como mejor.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_lista
                       WHERE id_proveedor = @provA AND es_mejor = 0 AND mejor_costo = 9.0)
            THROW 51000, N'FALLÓ PRC-10 f4: el costo mayor no debía marcarse como mejor.', 1;

        DELETE FROM #tmp_lista;
        INSERT INTO #tmp_lista
        EXEC dbo.usp_ProductoProveedor_Listar @texto = N'PRC10 Prod', @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #tmp_lista WHERE id_producto = @prod) <> 2
            THROW 51000, N'FALLÓ PRC-10 f5: la búsqueda parcial no encontró el producto.', 1;
        IF EXISTS (SELECT 1 FROM #tmp_lista WHERE id_producto = @prod_otro)
            THROW 51000, N'FALLÓ PRC-10 f6: la búsqueda incluyó un producto que no corresponde.', 1;

        DELETE FROM #tmp_lista;
        INSERT INTO #tmp_lista
        EXEC dbo.usp_ProductoProveedor_Listar
             @id_producto = @prod, @id_usuario_consulta = @admin, @pagina = 1, @tamano = 1;
        IF (SELECT COUNT(*) FROM #tmp_lista) <> 1
            THROW 51000, N'FALLÓ PRC-10 f7: la paginación debía devolver una fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #tmp_lista WHERE total_filas = 2)
            THROW 51000, N'FALLÓ PRC-10 f8: total_filas con paginación no es el esperado.', 1;
        DROP TABLE #tmp_lista;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e1: costo negativo -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = 999999, @id_proveedor = 999999, @ultimo_costo = -1, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-10 e1: costo negativo debía fallar con 50001.', 1;
        IF CHARINDEX(N'El costo debe ser mayor o igual a cero.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-10 e2: mensaje de costo inválido no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e3: producto inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = 999999, @id_proveedor = 999999, @ultimo_costo = 1, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-10 e3: producto inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El producto no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-10 e4: mensaje de producto inexistente no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e5: proveedor inexistente -> 50001 ---------- */
    BEGIN TRAN;
        CREATE TABLE #res_e (id_categoria INT);
        INSERT INTO #res_e (id_categoria)
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRC10 Categoria E', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM #res_e);
        DROP TABLE #res_e;
        CREATE TABLE #res_e2 (id_producto INT);
        INSERT INTO #res_e2 (id_producto)
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'PRC10 Producto E', @marca = N'PRC10 Marca', @presentacion = N'Caja',
             @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM #res_e2);
        DROP TABLE #res_e2;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = @prod, @id_proveedor = 999999, @ultimo_costo = 1, @id_usuario = @admin; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLÓ PRC-10 e5: proveedor inexistente debía fallar con 50001.', 1;
        IF CHARINDEX(N'El proveedor no existe.', ISNULL(@msg,N'')) = 0
            THROW 51000, N'FALLÓ PRC-10 e6: mensaje de proveedor inexistente no es el esperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- Caso e7: registrar y listar sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_ProductoProveedor_Registrar
             @id_producto = 999999, @id_proveedor = 999999, @ultimo_costo = 1, @id_usuario = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-10 e7: registrar sin permiso debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY EXEC dbo.usp_ProductoProveedor_Listar @id_usuario_consulta = -1; END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLÓ PRC-10 e8: listar sin permiso debía fallar con 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS PRC-10 (HABILITAR CLIENTE Y PRECIOS POR PROVEEDOR)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
