/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-10 (usp_Promocion_Listar permisos)

   Separa lectura pública de gestión:
     * usp_Promocion_Listar exige PROMOCIONES_GESTIONAR siempre.
     * usp_Promocion_ListarVigentes exige PRODUCTOS_CONSULTAR o
       PROMOCIONES_GESTIONAR y devuelve solo promociones vigentes.

   Casos:
     1. Vendedor (solo PRODUCTOS_CONSULTAR) -> ListarVigentes ve la
        campaña vigente y no la finalizada; 1 fila.
     2. Vendedor -> usp_Promocion_Listar @solo_vigentes=1 -> 50003.
     3. Vendedor -> usp_Promocion_Listar @solo_vigentes=0 -> 50003.
     4. Administración -> usp_Promocion_Listar ve ambas (2 filas).
     5. Administración -> ListarVigentes ve solo la vigente (1 fila).
     6. @id_campana filtra en ListarVigentes (campaña finalizada -> 0).
     7. @id_usuario_consulta sin permisos -> ListarVigentes 50003.
     8. Contrato: usp_Promocion_Listar ya no usa fn_TieneAlgunPermiso;
        existe usp_Promocion_ListarVigentes.

   Cada caso en su propio BEGIN TRAN ... ROLLBACK. No deja datos.
   CATCH internos sólo capturan numero y mensaje; CATCH exterior
   revierte y relanza. SET XACT_ABORT OFF. Sin % en mensajes.
   Tabla temporal con COLLATE DATABASE_DEFAULT. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-10: no existe el usuario admin.', 1;
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');

DECLARE @hoy DATE, @ini DATE, @fin DATE;
DECLARE @cat INT, @p1 INT, @camp INT, @camp2 INT, @promo INT, @promo2 INT, @vend INT;
DECLARE @j NVARCHAR(MAX);
DECLARE @n INT, @msg NVARCHAR(400), @def NVARCHAR(MAX);

CREATE TABLE #r (
    id_promocion INT NULL,
    campana NVARCHAR(100) COLLATE DATABASE_DEFAULT NULL,
    nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT NULL,
    tipo_descuento NVARCHAR(12) COLLATE DATABASE_DEFAULT NULL,
    valor DECIMAL(12,2) NULL,
    estado_promocion NVARCHAR(12) COLLATE DATABASE_DEFAULT NULL,
    estado_campana NVARCHAR(12) COLLATE DATABASE_DEFAULT NULL,
    fecha_inicio DATE NULL,
    fecha_fin DATE NULL,
    productos NVARCHAR(MAX) COLLATE DATABASE_DEFAULT NULL
);

SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @ini = DATEADD(DAY,-1,@hoy);
SET @fin = DATEADD(DAY,30,@hoy);

BEGIN TRY
    /* ========== Montaje común repetido por caso: evita dependencias ========== */

    /* ---------- Caso 1: vendedor lectura pública ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO10 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO10 cat1');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO10 P1', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO10 P1');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 vigente', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 vigente');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO10 promo vigente',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo vigente');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 finalizada', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp2 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 finalizada');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp2, @nombre = N'PRO10 promo finalizada',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2 = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo finalizada');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2, @productos = @j, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp2;

        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO10 vendedor', @usuario = N'pro10_vend1',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro10_vend1');
        IF NOT EXISTS (SELECT 1 FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso=rp.id_permiso
                       WHERE rp.id_rol=@rolPersonal AND p.nombre=N'PRODUCTOS_CONSULTAR')
            THROW 51000, N'FALLÓ PRO-10: rol Personal de atención sin PRODUCTOS_CONSULTAR.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Permiso p WHERE p.nombre=N'PROMOCIONES_GESTIONAR')
            THROW 51000, N'FALLÓ PRO-10: no existe permiso PROMOCIONES_GESTIONAR.', 1;

        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ListarVigentes @id_usuario_consulta = @vend;
        IF (SELECT COUNT(*) FROM #r WHERE id_promocion = @promo) <> 1 THROW 51000, N'FALLÓ PRO-10 1a: se esperaba 1 promoción vigente.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo) THROW 51000, N'FALLÓ PRO-10 1b: no vio la promoción vigente.', 1;
        IF EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo2 OR campana = N'PRO10 finalizada')
            THROW 51000, N'FALLÓ PRO-10 1c: no debía ver la campaña finalizada.', 1;
    ROLLBACK;

    /* ---------- Caso 2: vendedor + Listar @solo_vigentes=1 -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO10 vendedor', @usuario = N'pro10_vend2',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro10_vend2');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Listar @id_campana = NULL, @solo_vigentes = 1, @id_usuario_consulta = @vend;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-10 2a: vendedor con solo_vigentes=1 debía fallar con 50003.', 1;
        IF @msg <> N'No tiene permiso para gestionar promociones.' THROW 51000, N'FALLÓ PRO-10 2b: mensaje incorrecto.', 1;
    ROLLBACK;

    /* ---------- Caso 3: vendedor + Listar @solo_vigentes=0 -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO10 vendedor', @usuario = N'pro10_vend3',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro10_vend3');
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_Listar @id_campana = NULL, @solo_vigentes = 0, @id_usuario_consulta = @vend;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-10 3a: vendedor con solo_vigentes=0 debía fallar con 50003.', 1;
        IF @msg <> N'No tiene permiso para gestionar promociones.' THROW 51000, N'FALLÓ PRO-10 3b: mensaje incorrecto.', 1;
    ROLLBACK;

    /* ---------- Caso 4: admin gestión ve todas ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO10 cat4', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO10 cat4');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO10 P4', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO10 P4');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca4a', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca4a');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO10 promo4a', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo4a');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca4b', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp2 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca4b');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp2, @nombre = N'PRO10 promo4b', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2 = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo4b');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2, @productos = @j, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp2;

        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_Listar @id_campana = NULL, @solo_vigentes = 0, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #r WHERE CHARINDEX(N'PRO10', campana) = 1) <> 2
            THROW 51000, N'FALLÓ PRO-10 4a: administración debía ver 2 filas PRO10.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo) OR NOT EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo2)
            THROW 51000, N'FALLÓ PRO-10 4b: no vio ambas promociones.', 1;
    ROLLBACK;

    /* ---------- Caso 5: admin lectura pública ve solo vigente ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO10 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO10 cat5');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO10 P5', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO10 P5');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca5a', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca5a');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO10 promo5a', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo5a');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca5b', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp2 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca5b');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp2, @nombre = N'PRO10 promo5b', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2 = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo5b');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2, @productos = @j, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp2;

        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ListarVigentes @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #r WHERE CHARINDEX(N'PRO10', campana) = 1) <> 1
            THROW 51000, N'FALLÓ PRO-10 5a: administración en ListarVigentes debía ver 1.', 1;
        IF EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo2) THROW 51000, N'FALLÓ PRO-10 5b: no debía ver finalizada.', 1;
    ROLLBACK;

    /* ---------- Caso 6: @id_campana filtra ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO10 cat6', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO10 cat6');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO10 P6', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0, @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO10 P6');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca6a', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca6a');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO10 promo6a', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo6a');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO10 ca6b', @tipo = N'Descuento', @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp2 = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO10 ca6b');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp2, @nombre = N'PRO10 promo6b', @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2 = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO10 promo6b');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2, @productos = @j, @id_usuario = @admin;
        UPDATE dbo.Campana SET estado = N'Finalizada' WHERE id_campana = @camp2;

        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ListarVigentes @id_campana = @camp2, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #r) <> 0 THROW 51000, N'FALLÓ PRO-10 6: @id_campana no filtró la campaña finalizada.', 1;
    ROLLBACK;

    /* ---------- Caso 7: sin permiso ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ListarVigentes @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-10 7a: sin permiso debía fallar con 50003.', 1;
        IF @msg <> N'No tiene permiso para consultar promociones.' THROW 51000, N'FALLÓ PRO-10 7b: mensaje incorrecto.', 1;
    ROLLBACK;

    /* ---------- Caso 8: contrato ---------- */
    BEGIN TRAN;
        SET @def = OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_Promocion_Listar'));
        IF @def IS NULL THROW 51000, N'FALLÓ PRO-10 8a: usp_Promocion_Listar no existe.', 1;
        IF CHARINDEX(N'fn_TieneAlgunPermiso', @def) > 0
            THROW 51000, N'FALLÓ PRO-10 8b: usp_Promocion_Listar sigue usando fn_TieneAlgunPermiso.', 1;
        IF CHARINDEX(N'fn_TienePermiso', @def) = 0
            THROW 51000, N'FALLÓ PRO-10 8c: usp_Promocion_Listar no exige PROMOCIONES_GESTIONAR.', 1;
        IF CHARINDEX(N'PROMOCIONES_GESTIONAR', @def) = 0
            THROW 51000, N'FALLÓ PRO-10 8d: usp_Promocion_Listar no menciona PROMOCIONES_GESTIONAR.', 1;
        IF OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_Promocion_ListarVigentes')) IS NULL
            THROW 51000, N'FALLÓ PRO-10 8e: no existe usp_Promocion_ListarVigentes.', 1;
    ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-10';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
