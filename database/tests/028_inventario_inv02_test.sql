USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

/* =====================================================================
   FARMACIA MAMAN - Prueba INV-02
   usp_Inventario_Ajustar: un mismo usuario ejecuta y aprueba solo si
   INVENTARIO_PERMITE_AUTOAPROBACION = 1, es Administradora y el monto
   (cantidad * precio_costo) no supera MONTO_MAX_AUTOAPROBACION_INV.
   El historial debe marcar "[autoaprobado]".

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   ===================================================================== */

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolAdmin INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
DECLARE @cat INT, @p INT, @lote INT, @aprobador INT, @rolInv INT, @actorInv INT;
DECLARE @n INT, @msg NVARCHAR(400), @hist INT, @cant INT;

BEGIN TRY
    IF @admin IS NULL THROW 51000, N'FALLÓ INV-02: no existe el usuario admin.', 1;
    IF @rolAdmin IS NULL THROW 51000, N'FALLÓ INV-02: no existe el rol Administradora.', 1;

    /* ---------- Caso 1: autoaprobación permitida y dentro del tope ---------- */
    PRINT N'INV-02 1: autoaprobación dentro del tope';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV02 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV02 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV02 P', @marca = N'M', @presentacion = N'U',
             @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV02 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV02-L1', 100);
        SET @lote = SCOPE_IDENTITY();
        SET @hist = (SELECT COUNT(*) FROM dbo.HistorialActividad
                     WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario');

        EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 10,
             @motivo = N'Merma autoaprobada', @id_usuario = @admin, @id_aprobador = @admin;

        SET @cant = (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote);
        IF @cant <> 90 THROW 51000, N'FALLÓ INV-02 1a: el lote debía quedar en 90.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoInventario
                       WHERE id_lote = @lote AND tipo = N'AjusteSalida' AND aprobado_por = @admin)
            THROW 51000, N'FALLÓ INV-02 1b: no se registró el movimiento con el aprobador.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario'
                         AND CHARINDEX(N'[autoaprobado]', referencia) > 0
                         AND CHARINDEX(N'Merma autoaprobada', referencia) > 0)
            THROW 51000, N'FALLÓ INV-02 1c: el historial debe marcar "[autoaprobado]".', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario') <= @hist
            THROW 51000, N'FALLÓ INV-02 1d: debía registrarse una fila de historial.', 1;
    ROLLBACK;

    /* ---------- Caso 2: autoaprobación por encima del tope ---------- */
    PRINT N'INV-02 2: autoaprobación por encima del tope';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV02 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV02 cat2');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV02 P2', @marca = N'M2', @presentacion = N'U',
             @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV02 P2');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV02-L2', 100);
        SET @lote = SCOPE_IDENTITY();
        SET @hist = (SELECT COUNT(*) FROM dbo.HistorialActividad
                     WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 30,
                 @motivo = N'Supera tope', @id_usuario = @admin, @id_aprobador = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ INV-02 2a: el monto por encima del tope debía fallar con 50001.', 1;
        IF CHARINDEX(N'supera el tope de autoaprobación', ISNULL(@msg, N'')) = 0
            THROW 51000, N'FALLÓ INV-02 2b: el mensaje del tope no es el esperado.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 100
            THROW 51000, N'FALLÓ INV-02 2c: el lote no debía modificarse.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario') <> @hist
            THROW 51000, N'FALLÓ INV-02 2d: no debía registrarse historial.', 1;
    ROLLBACK;

    /* ---------- Caso 3: parámetro desactivado ---------- */
    PRINT N'INV-02 3: autoaprobación desactivada por parámetro';
    BEGIN TRAN;
        UPDATE dbo.Parametro SET valor = N'0' WHERE clave = N'INVENTARIO_PERMITE_AUTOAPROBACION';
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV02 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV02 cat3');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV02 P3', @marca = N'M3', @presentacion = N'U',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV02 P3');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV02-L3', 10);
        SET @lote = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1,
                 @motivo = N'Parámetro apagado', @id_usuario = @admin, @id_aprobador = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ INV-02 3a: con el parámetro en 0 debía fallar con 50003.', 1;
        IF CHARINDEX(N'autoaprobación', ISNULL(@msg, N'')) = 0
            THROW 51000, N'FALLÓ INV-02 3b: el mensaje de autoaprobación no es el esperado.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 10
            THROW 51000, N'FALLÓ INV-02 3c: el lote no debía modificarse.', 1;
    ROLLBACK;

    /* ---------- Caso 4: aprobador distinto no marca autoaprobado ---------- */
    PRINT N'INV-02 4: aprobador distinto';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV02 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV02 cat4');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV02 P4', @marca = N'M4', @presentacion = N'U',
             @precio_costo = 10, @precio_venta = 20, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV02 P4');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV02-L4', 100);
        SET @lote = SCOPE_IDENTITY();

        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV02 aprobador', @usuario = N'inv02_aprobador',
             @contrasena_cifrada = N'HASH', @id_rol = @rolAdmin, @id_usuario_admin = @admin;
        SET @aprobador = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv02_aprobador');
        SET @hist = (SELECT COUNT(*) FROM dbo.HistorialActividad
                     WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario'
                       AND CHARINDEX(N'[autoaprobado]', ISNULL(referencia, N'')) > 0);

        EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 50,
             @motivo = N'Merma aprobada por otra persona', @id_usuario = @admin, @id_aprobador = @aprobador;

        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario'
              AND CHARINDEX(N'[autoaprobado]', ISNULL(referencia, N'')) > 0) <> @hist
            THROW 51000, N'FALLÓ INV-02 4a: un aprobador distinto no debe marcar "[autoaprobado]".', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Ajuste de inventario'
                         AND CHARINDEX(N'Merma aprobada por otra persona', ISNULL(referencia, N'')) > 0)
            THROW 51000, N'FALLÓ INV-02 4b: debía registrarse el historial del ajuste.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoInventario
                       WHERE id_lote = @lote AND aprobado_por = @aprobador)
            THROW 51000, N'FALLÓ INV-02 4c: el movimiento debe quedar con el aprobador indicado.', 1;
    ROLLBACK;

    /* ---------- Caso 5: usuario con permisos pero no Administradora ---------- */
    PRINT N'INV-02 5: autoaprobación por no Administradora';
    BEGIN TRAN;
        INSERT dbo.Rol(nombre) VALUES (N'INV02 rol');
        SET @rolInv = SCOPE_IDENTITY();
        INSERT dbo.RolPermiso(id_rol, id_permiso)
        SELECT @rolInv, id_permiso FROM dbo.Permiso
        WHERE nombre IN (N'INVENTARIO_AJUSTAR', N'INVENTARIO_AJUSTE_APROBAR');

        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV02 actor', @usuario = N'inv02_actor',
             @contrasena_cifrada = N'HASH', @id_rol = @rolInv, @id_usuario_admin = @admin;
        SET @actorInv = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv02_actor');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV02 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV02 cat5');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV02 P5', @marca = N'M5', @presentacion = N'U',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV02 P5');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV02-L5', 10);
        SET @lote = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1,
                 @motivo = N'No administradora', @id_usuario = @actorInv, @id_aprobador = @actorInv;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ INV-02 5a: no Administradora debía fallar con 50003.', 1;
        IF CHARINDEX(N'Solo la Administradora', ISNULL(@msg, N'')) = 0
            THROW 51000, N'FALLÓ INV-02 5b: el mensaje de rol no es el esperado.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 10
            THROW 51000, N'FALLÓ INV-02 5c: el lote no debía modificarse.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS INV-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
