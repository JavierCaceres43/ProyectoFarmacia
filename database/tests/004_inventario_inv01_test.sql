/* =====================================================================
   FARMACIA MAMAN - Prueba INV-01
   INV-01: el auxiliar exige permiso INVENTARIO_AJUSTE_APROBAR en @aprobado_por.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
DECLARE @rolAdmin INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
DECLARE @cat INT, @p INT, @lote INT, @vend INT, @aprobador INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @antes_cant INT, @antes_mov INT;

BEGIN TRY
    IF @admin IS NULL THROW 51000, N'FALLÓ INV-01: no existe el usuario admin.', 1;

    /* ---------- Caso 1: usp_Inventario_Ajustar con aprobador con permiso ---------- */
    PRINT N'INV-01 1: Ajustar con aprobador con permiso';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 2, @motivo = N'Merma de prueba', @id_usuario = @vend, @id_aprobador = @admin;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 8
            THROW 51000, N'FALLÓ INV-01 1a: el lote debía quedar en 8.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoInventario WHERE id_lote = @lote AND tipo = N'AjusteSalida' AND aprobado_por = @admin AND id_usuario = @vend)
            THROW 51000, N'FALLÓ INV-01 1b: el movimiento no se registró con el aprobador.', 1;
    ROLLBACK;

    /* ---------- Caso 2: auxiliar directo con aprobador con permiso ---------- */
    PRINT N'INV-01 2: auxiliar directo con aprobador con permiso';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @lote, @tipo = N'AjusteEntrada', @cantidad = 1, @motivo = N'Ajuste de entrada', @tipo_origen = N'Ajuste', @id_origen = NULL, @aprobado_por = @admin, @id_usuario = @vend;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 11
            THROW 51000, N'FALLÓ INV-01 2a: el lote debía quedar en 11.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoInventario WHERE id_lote = @lote AND tipo = N'AjusteEntrada' AND aprobado_por = @admin AND id_usuario = @vend)
            THROW 51000, N'FALLÓ INV-01 2b: el movimiento no se registró.', 1;
    ROLLBACK;

    /* ---------- Caso 3: Entrada sin aprobador ---------- */
    PRINT N'INV-01 3: Entrada sin aprobador';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @lote, @tipo = N'Entrada', @cantidad = 1, @motivo = N'Recepción de prueba', @tipo_origen = N'Recepcion', @id_origen = 0, @aprobado_por = NULL, @id_usuario = @admin;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> 11
            THROW 51000, N'FALLÓ INV-01 3a: el lote debía quedar en 11.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoInventario WHERE id_lote = @lote AND tipo = N'Entrada' AND aprobado_por IS NULL)
            THROW 51000, N'FALLÓ INV-01 3b: el movimiento no se registró.', 1;
    ROLLBACK;

    /* ---------- Caso 4: auxiliar directo AjusteSalida con aprobador sin permiso ---------- */
    PRINT N'INV-01 4: auxiliar directo con aprobador sin permiso';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        SET @antes_cant = (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote);
        SET @antes_mov = (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1, @motivo = N'Sin permiso', @tipo_origen = N'Ajuste', @id_origen = NULL, @aprobado_por = @vend, @id_usuario = @vend;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ INV-01 4a: esperaba error 50003.', 1;
        IF @msg NOT LIKE N'%INVENTARIO_AJUSTE_APROBAR%' THROW 51000, N'FALLÓ INV-01 4b: el mensaje debe mencionar INVENTARIO_AJUSTE_APROBAR.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> @antes_cant
            THROW 51000, N'FALLÓ INV-01 4c: el lote no debía cambiar.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote) <> @antes_mov
            THROW 51000, N'FALLÓ INV-01 4d: MovimientoInventario no debía cambiar.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 5: auxiliar directo AjusteEntrada con aprobador inexistente ---------- */
    PRINT N'INV-01 5: auxiliar directo con aprobador inexistente';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        SET @antes_cant = (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote);
        SET @antes_mov = (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @lote, @tipo = N'AjusteEntrada', @cantidad = 1, @motivo = N'Inexistente', @tipo_origen = N'Ajuste', @id_origen = NULL, @aprobado_por = 2147483647, @id_usuario = @vend;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ INV-01 5a: esperaba error 50003.', 1;
        IF @msg NOT LIKE N'%INVENTARIO_AJUSTE_APROBAR%' THROW 51000, N'FALLÓ INV-01 5b: el mensaje debe mencionar INVENTARIO_AJUSTE_APROBAR.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> @antes_cant
            THROW 51000, N'FALLÓ INV-01 5c: el lote no debía cambiar.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote) <> @antes_mov
            THROW 51000, N'FALLÓ INV-01 5d: MovimientoInventario no debía cambiar.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 6: aprobador con permiso pero deshabilitado ---------- */
    PRINT N'INV-01 6: aprobador con permiso pero deshabilitado';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 aprobador', @usuario = N'inv01_aprobador', @contrasena_cifrada = N'HASH', @id_rol = @rolAdmin, @id_usuario_admin = @admin;
        SET @aprobador = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_aprobador');
        EXEC dbo.usp_Usuario_Deshabilitar @id_usuario = @aprobador, @id_usuario_admin = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        SET @antes_cant = (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote);
        SET @antes_mov = (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoInventario_Registrar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1, @motivo = N'Deshabilitado', @tipo_origen = N'Ajuste', @id_origen = NULL, @aprobado_por = @aprobador, @id_usuario = @vend;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ INV-01 6a: esperaba error 50003.', 1;
        IF @msg NOT LIKE N'%INVENTARIO_AJUSTE_APROBAR%' THROW 51000, N'FALLÓ INV-01 6b: el mensaje debe mencionar INVENTARIO_AJUSTE_APROBAR.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> @antes_cant
            THROW 51000, N'FALLÓ INV-01 6c: el lote no debía cambiar.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote) <> @antes_mov
            THROW 51000, N'FALLÓ INV-01 6d: MovimientoInventario no debía cambiar.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 7: usp_Inventario_Ajustar con aprobador sin permiso ---------- */
    PRINT N'INV-01 7: envoltorio con aprobador sin permiso';
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'INV01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'INV01 cat');
        EXEC dbo.usp_Producto_Registrar @nombre = N'INV01 P', @marca = N'M', @presentacion = N'U', @precio_costo = 10, @precio_venta = 20,
             @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'INV01 P');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p, N'INV01-L1', 10);
        SET @lote = SCOPE_IDENTITY();
        EXEC dbo.usp_Usuario_Registrar @nombre = N'INV01 personal', @usuario = N'inv01_personal', @contrasena_cifrada = N'HASH', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'inv01_personal');
        SET @antes_cant = (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote);
        SET @antes_mov = (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote);
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Inventario_Ajustar @id_lote = @lote, @tipo = N'AjusteSalida', @cantidad = 1, @motivo = N'Sin permiso', @id_usuario = @vend, @id_aprobador = @vend;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE();
        END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ INV-01 7a: esperaba error 50003.', 1;
        IF @msg NOT LIKE N'%aprobación de la Administradora%' THROW 51000, N'FALLÓ INV-01 7b: el mensaje propio del envoltorio.', 1;
        IF (SELECT cantidad FROM dbo.Lote WHERE id_lote = @lote) <> @antes_cant
            THROW 51000, N'FALLÓ INV-01 7c: el lote no debía cambiar.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoInventario WHERE id_lote = @lote) <> @antes_mov
            THROW 51000, N'FALLÓ INV-01 7d: MovimientoInventario no debía cambiar.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS INV-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO