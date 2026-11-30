USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   FARMACIA MAMAN - Prueba INV-05
   usp_Lote_MarcarVencidos:
     1) marca Vencido, libera reservas, anula venta pendiente sin cobros
        y deja historial por lote, por venta y resumen;
     2) venta pendiente CON cobros queda Pendiente y solo se avisa;
     3) lote vigente no se toca.
   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   ===================================================================== */

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @caja INT = (SELECT TOP 1 id_caja FROM dbo.Caja WHERE estado = N'Activa' ORDER BY id_caja);
DECLARE @medio INT = (SELECT TOP 1 id_medio FROM dbo.MedioPago ORDER BY id_medio);
DECLARE @cat INT, @p INT, @sesion INT;
DECLARE @lote1 INT, @lote2 INT, @lote3 INT, @lote4 INT;
DECLARE @venta1 INT, @venta2 INT;
DECLARE @res TABLE(lotes_marcados INT, ventas_anuladas INT, ventas_con_cobros INT);

BEGIN TRY
    IF @admin IS NULL THROW 51000, N'FALLÓ INV-05: no existe el usuario admin.', 1;
    IF @caja IS NULL THROW 51000, N'FALLÓ INV-05: no hay una caja activa.', 1;
    IF @medio IS NULL THROW 51000, N'FALLÓ INV-05: no hay medios de pago.', 1;

    /* ---------- Caso 1: reservas liberadas + venta sin cobros anulada ---------- */
    PRINT N'INV-05 1: lote vencido con reservas y venta sin cobros';
    BEGIN TRAN;
        INSERT dbo.SesionCaja(id_caja, id_usuario, saldo_inicial)
        VALUES (@caja, @admin, 0);
        SET @sesion = SCOPE_IDENTITY();

        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV05 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV05 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV05 P', @marca = N'M', @presentacion = N'U',
             @precio_costo = 5, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV05 P');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
        VALUES (@p, N'INV05-L1', DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE)), 10, 5, N'Disponible');
        SET @lote1 = SCOPE_IDENTITY();
        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
        VALUES (@p, N'INV05-L2', DATEADD(DAY, -2, CAST(SYSDATETIME() AS DATE)), 20, 0, N'Bloqueado');
        SET @lote2 = SCOPE_IDENTITY();

        INSERT dbo.Venta(total, estado, id_usuario, id_sesion)
        VALUES (10, N'Pendiente', @admin, @sesion);
        SET @venta1 = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original)
        VALUES (@venta1, @p, @lote1, 5, 10);

        DELETE FROM @res;
        INSERT @res EXEC dbo.usp_Lote_MarcarVencidos @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote1) <> N'Vencido'
            THROW 51000, N'FALLÓ INV-05 1a: el lote 1 debía quedar Vencido.', 1;
        IF (SELECT cantidad_reservada FROM dbo.Lote WHERE id_lote = @lote1) <> 0
            THROW 51000, N'FALLÓ INV-05 1b: el lote 1 debía quedar sin reservas.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote2) <> N'Vencido'
            THROW 51000, N'FALLÓ INV-05 1c: el lote 2 debía quedar Vencido.', 1;
        IF (SELECT estado FROM dbo.Venta WHERE id_venta = @venta1) <> N'Anulada'
            THROW 51000, N'FALLÓ INV-05 1d: la venta sin cobros debía anularse.', 1;
        IF (SELECT motivo_anulacion FROM dbo.Venta WHERE id_venta = @venta1) IS NULL
            THROW 51000, N'FALLÓ INV-05 1e: la venta anulada debía tener motivo.', 1;
        IF (SELECT lotes_marcados FROM @res) < 2 OR (SELECT ventas_anuladas FROM @res) < 1
            THROW 51000, N'FALLÓ INV-05 1f: el resumen no coincide con los cambios.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Lote marcado vencido'
                         AND CHARINDEX(N'Lote ' + CAST(@lote1 AS NVARCHAR(20)), referencia) > 0
                         AND CHARINDEX(N'reservas liberadas 5', referencia) > 0)
            THROW 51000, N'FALLÓ INV-05 1g: faltó el historial del lote con sus reservas liberadas.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Ventas' AND accion = N'Venta anulada por lote vencido'
                         AND referencia = CAST(@venta1 AS NVARCHAR(20)))
            THROW 51000, N'FALLÓ INV-05 1h: faltó el historial de la venta anulada.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Proceso lotes vencidos')
            THROW 51000, N'FALLÓ INV-05 1i: faltó la fila resumen del proceso.', 1;
    ROLLBACK;

    /* ---------- Caso 2: venta con cobros solo se avisa ---------- */
    PRINT N'INV-05 2: venta pendiente con cobros';
    BEGIN TRAN;
        INSERT dbo.SesionCaja(id_caja, id_usuario, saldo_inicial)
        VALUES (@caja, @admin, 0);
        SET @sesion = SCOPE_IDENTITY();

        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV05 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV05 cat2');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV05 P2', @marca = N'M2', @presentacion = N'U',
             @precio_costo = 5, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV05 P2');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
        VALUES (@p, N'INV05-L3', DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE)), 8, 3, N'Disponible');
        SET @lote3 = SCOPE_IDENTITY();

        INSERT dbo.Venta(total, estado, id_usuario, id_sesion)
        VALUES (10, N'Pendiente', @admin, @sesion);
        SET @venta2 = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta, id_producto, id_lote, cantidad, precio_original)
        VALUES (@venta2, @p, @lote3, 3, 10);
        INSERT dbo.Cobro(id_venta, id_medio, id_sesion, monto)
        VALUES (@venta2, @medio, @sesion, 10);

        DELETE FROM @res;
        INSERT @res EXEC dbo.usp_Lote_MarcarVencidos @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote3) <> N'Vencido'
            THROW 51000, N'FALLÓ INV-05 2a: el lote debía quedar Vencido.', 1;
        IF (SELECT cantidad_reservada FROM dbo.Lote WHERE id_lote = @lote3) <> 0
            THROW 51000, N'FALLÓ INV-05 2b: las reservas debían liberarse.', 1;
        IF (SELECT estado FROM dbo.Venta WHERE id_venta = @venta2) <> N'Pendiente'
            THROW 51000, N'FALLÓ INV-05 2c: la venta con cobros no debía anularse.', 1;
        IF (SELECT ventas_con_cobros FROM @res) < 1
            THROW 51000, N'FALLÓ INV-05 2d: el resumen debía contar la venta con cobros.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Venta pendiente con cobros sobre lote vencido'
                         AND referencia = CAST(@venta2 AS NVARCHAR(20)))
            THROW 51000, N'FALLÓ INV-05 2e: faltó el aviso en historial.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad
                   WHERE modulo = N'Ventas' AND accion = N'Venta anulada por lote vencido'
                     AND referencia = CAST(@venta2 AS NVARCHAR(20)))
            THROW 51000, N'FALLÓ INV-05 2f: la venta con cobros no debía aparecer como anulada.', 1;
    ROLLBACK;

    /* ---------- Caso 3: lote vigente no se toca ---------- */
    PRINT N'INV-05 3: lote vigente';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV05 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV05 cat3');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV05 P3', @marca = N'M3', @presentacion = N'U',
             @precio_costo = 5, @precio_venta = 10, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV05 P3');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, cantidad_reservada, estado)
        VALUES (@p, N'INV05-L4', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), 5, 2, N'Disponible');
        SET @lote4 = SCOPE_IDENTITY();

        DELETE FROM @res;
        INSERT @res EXEC dbo.usp_Lote_MarcarVencidos @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote4) <> N'Disponible'
            THROW 51000, N'FALLÓ INV-05 3a: un lote vigente no debía marcarse.', 1;
        IF (SELECT cantidad_reservada FROM dbo.Lote WHERE id_lote = @lote4) <> 2
            THROW 51000, N'FALLÓ INV-05 3b: un lote vigente debía conservar sus reservas.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad
                   WHERE modulo = N'Inventario' AND accion = N'Lote marcado vencido'
                     AND CHARINDEX(N'Lote ' + CAST(@lote4 AS NVARCHAR(20)), referencia) > 0)
            THROW 51000, N'FALLÓ INV-05 3c: un lote vigente no debía generar historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS INV-05';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
