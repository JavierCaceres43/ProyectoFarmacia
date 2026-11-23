/* =====================================================================
   FARMACIA MAMAN - Prueba INV-04
   usp_Lote_Desbloquear exige @motivo y registra historial en
   HistorialActividad (modulo Inventario, accion "Lote desbloqueado").

   Casos:
     1. Lote bloqueado con stock -> desbloquear con motivo: Disponible y
        fila de historial cuya referencia contiene "Lote <id>" y el motivo.
     2. Lote bloqueado con cantidad 0 -> desbloquear con motivo: Agotado y
        fila de historial.
     3. Motivo omitido -> 50001 "El motivo es obligatorio." (lote sigue
        Bloqueado, sin fila nueva de historial).
     4. Motivo solo espacios -> 50001 con el mismo mensaje.
     5. Usuario sin INVENTARIO_AJUSTE_APROBAR -> 50003.
     6. Lote que no esta bloqueado -> 50001 con el mensaje existente.
     7. Lote bloqueado y ya vencido -> 50001 con el mensaje existente.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   Los CATCH internos solo capturan el error; el CATCH exterior revierte
   y relanza. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @actor_sin_permiso INT, @cat INT, @prod INT;
DECLARE @lote_ok INT, @lote_zero INT, @lote_libre INT, @lote_vencido INT;
DECLARE @rol_personal INT;
DECLARE @motivo_ok NVARCHAR(200) = N'Motivo de prueba INV04';
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ INV-04: no existe el usuario admin.', 1;

    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLÓ INV-04: falta el rol Personal de atención.', 1;

    /* ---------- Caso 1: bloqueado con stock -> Disponible + historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04', @marca = N'Marca INV04', @presentacion = N'Pres INV04',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04' AND marca = N'Marca INV04');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L1', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 10, N'Disponible');
        SET @lote_ok = SCOPE_IDENTITY();

        EXEC dbo.usp_Lote_Bloquear @id_lote = @lote_ok, @motivo = N'bloqueo previo', @id_usuario = @admin;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_ok, @motivo = @motivo_ok, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_ok) <> N'Disponible'
            THROW 51000, N'FALLÓ INV-04 1a: el lote con stock debía quedar Disponible.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <= @hist_before
            THROW 51000, N'FALLÓ INV-04 1b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado'
                         AND CHARINDEX(N'Lote ' + CAST(@lote_ok AS NVARCHAR(20)), referencia) > 0
                         AND CHARINDEX(@motivo_ok, referencia) > 0)
            THROW 51000, N'FALLÓ INV-04 1c: la referencia del historial debe contener "Lote <id>" y el motivo.', 1;
    ROLLBACK;

    /* ---------- Caso 2: bloqueado con cantidad 0 -> Agotado + historial ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat2');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04b', @marca = N'Marca INV04b', @presentacion = N'Pres INV04b',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04b' AND marca = N'Marca INV04b');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L2', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 0, N'Bloqueado');
        SET @lote_zero = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_zero, @motivo = @motivo_ok, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_zero) <> N'Agotado'
            THROW 51000, N'FALLÓ INV-04 2a: el lote sin stock debía quedar Agotado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <= @hist_before
            THROW 51000, N'FALLÓ INV-04 2b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado'
                         AND CHARINDEX(N'Lote ' + CAST(@lote_zero AS NVARCHAR(20)), referencia) > 0
                         AND CHARINDEX(@motivo_ok, referencia) > 0)
            THROW 51000, N'FALLÓ INV-04 2c: la referencia del historial debe contener "Lote <id>" y el motivo.', 1;
    ROLLBACK;

    /* ---------- Caso 3: motivo omitido -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat3');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04c', @marca = N'Marca INV04c', @presentacion = N'Pres INV04c',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04c' AND marca = N'Marca INV04c');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L3', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 5, N'Bloqueado');
        SET @lote_libre = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_libre, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ INV-04 3a: motivo omitido debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El motivo es obligatorio.'
            THROW 51000, N'FALLÓ INV-04 3b: el mensaje de motivo obligatorio no es el esperado.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_libre) <> N'Bloqueado'
            THROW 51000, N'FALLÓ INV-04 3c: el lote debía seguir Bloqueado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <> @hist_before
            THROW 51000, N'FALLÓ INV-04 3d: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- Caso 4: motivo solo espacios -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat4');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04d', @marca = N'Marca INV04d', @presentacion = N'Pres INV04d',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04d' AND marca = N'Marca INV04d');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L4', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 5, N'Bloqueado');
        SET @lote_libre = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_libre, @motivo = N'   ', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ INV-04 4a: motivo de espacios debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El motivo es obligatorio.'
            THROW 51000, N'FALLÓ INV-04 4b: el mensaje de motivo obligatorio no es el esperado.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_libre) <> N'Bloqueado'
            THROW 51000, N'FALLÓ INV-04 4c: el lote debía seguir Bloqueado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <> @hist_before
            THROW 51000, N'FALLÓ INV-04 4d: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- Caso 5: usuario sin INVENTARIO_AJUSTE_APROBAR -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat5');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04e', @marca = N'Marca INV04e', @presentacion = N'Pres INV04e',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04e' AND marca = N'Marca INV04e');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L5', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 5, N'Bloqueado');
        SET @lote_libre = SCOPE_IDENTITY();

        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV04 actor', @usuario = N'INV04_actor',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @actor_sin_permiso = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'INV04_actor');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_libre, @motivo = @motivo_ok, @id_usuario = @actor_sin_permiso;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ INV-04 5a: usuario sin permiso debía fallar con 50003.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_libre) <> N'Bloqueado'
            THROW 51000, N'FALLÓ INV-04 5b: el lote debía seguir Bloqueado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <> @hist_before
            THROW 51000, N'FALLÓ INV-04 5c: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- Caso 6: lote no bloqueado -> 50001 mensaje existente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat6');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04f', @marca = N'Marca INV04f', @presentacion = N'Pres INV04f',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04f' AND marca = N'Marca INV04f');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L6', DATEADD(DAY, 100, CAST(SYSDATETIME() AS DATE)), 5, N'Disponible');
        SET @lote_libre = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_libre, @motivo = @motivo_ok, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ INV-04 6a: lote no bloqueado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El lote no está bloqueado o ya venció (si la fecha estaba mal digitada, corríjala con usp_Lote_CorregirVencimiento).'
            THROW 51000, N'FALLÓ INV-04 6b: el mensaje existente no es el esperado.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_libre) <> N'Disponible'
            THROW 51000, N'FALLÓ INV-04 6c: el lote debía seguir sin bloquearse.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <> @hist_before
            THROW 51000, N'FALLÓ INV-04 6d: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    /* ---------- Caso 7: bloqueado y ya vencido -> 50001 mensaje existente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV04 cat7', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV04 cat7');
        EXEC dbo.usp_Producto_Registrar
             @nombre = N'Prod INV04g', @marca = N'Marca INV04g', @presentacion = N'Pres INV04g',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 1, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'Prod INV04g' AND marca = N'Marca INV04g');

        INSERT dbo.Lote(id_producto, numero_lote, fecha_vencimiento, cantidad, estado)
        VALUES (@prod, N'INV04-L7', DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE)), 5, N'Bloqueado');
        SET @lote_vencido = SCOPE_IDENTITY();

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Lote_Desbloquear @id_lote = @lote_vencido, @motivo = @motivo_ok, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ INV-04 7a: lote bloqueado y vencido debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El lote no está bloqueado o ya venció (si la fecha estaba mal digitada, corríjala con usp_Lote_CorregirVencimiento).'
            THROW 51000, N'FALLÓ INV-04 7b: el mensaje existente no es el esperado.', 1;
        IF (SELECT estado FROM dbo.Lote WHERE id_lote = @lote_vencido) <> N'Bloqueado'
            THROW 51000, N'FALLÓ INV-04 7c: el lote debía seguir Bloqueado.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Inventario' AND accion = N'Lote desbloqueado') <> @hist_before
            THROW 51000, N'FALLÓ INV-04 7d: no debía registrarse fila de historial.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS INV-04';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO