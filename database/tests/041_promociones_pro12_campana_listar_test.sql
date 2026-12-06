/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-12 (usp_Campana_Listar)

   Casos:
     1. Listado general: la campana creada aparece como Pendiente con
        promociones = 1, promociones_activas = 1 y productos_asignados = 1
        (solo cuenta los productos NO excluidos).
     2. Filtro por estado: con @estado = 'Pendiente' aparece; con
        @estado = 'Finalizada' no aparece; y el filtro no mezcla estados.
     3. Usuario sin PRODUCTOS_CONSULTAR ni PROMOCIONES_GESTIONAR
        recibe 50003 con el mensaje esperado.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   Los CATCH internos solo capturan numero y mensaje; el CATCH exterior
   revierte y relanza. No se usa SET XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @campana INT, @promo INT, @cat INT;
DECLARE @prod1 INT, @prod2 INT;
DECLARE @hoy DATE, @fin DATE, @json NVARCHAR(MAX);
DECLARE @n INT, @msg NVARCHAR(400);

CREATE TABLE #campanas(
    id_campana INT,
    nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    tipo NVARCHAR(40) COLLATE DATABASE_DEFAULT,
    fecha_inicio DATE,
    fecha_fin DATE,
    estado NVARCHAR(20) COLLATE DATABASE_DEFAULT,
    promociones INT,
    promociones_activas INT,
    productos_asignados INT
);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ PRO-12: no existe el usuario admin.', 1;

    /* ---------- Caso 1: listado con conteos ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE);
        SET @fin = DATEADD(DAY, 10, @hoy);

        EXEC dbo.usp_Campana_Registrar
             @nombre = N'PRO12 campaña', @tipo = N'Prueba',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @campana = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO12 campaña');
        IF @campana IS NULL THROW 51000, N'FALLÓ PRO-12 1a: no se creó la campaña.', 1;

        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO12 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO12 cat');

        EXEC dbo.usp_Producto_Registrar
             @nombre = N'PRO12 prod uno', @marca = N'PRO12', @presentacion = N'Unidad',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO12 prod uno');

        EXEC dbo.usp_Producto_Registrar
             @nombre = N'PRO12 prod dos', @marca = N'PRO12', @presentacion = N'Unidad',
             @precio_costo = 1, @precio_venta = 2, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @prod2 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO12 prod dos');

        IF @prod1 IS NULL OR @prod2 IS NULL
            THROW 51000, N'FALLÓ PRO-12 1b: no se crearon los productos.', 1;

        EXEC dbo.usp_Promocion_Registrar
             @id_campana = @campana, @nombre = N'PRO12 promo',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO12 promo');
        IF @promo IS NULL THROW 51000, N'FALLÓ PRO-12 1c: no se creó la promoción.', 1;

        /* Un producto incluido y otro excluido: solo cuenta el incluido. */
        SET @json = CONCAT(
            N'[{"id_producto":', @prod1, N',"excluido":false},',
            N'{"id_producto":', @prod2, N',"excluido":true}]');
        EXEC dbo.usp_Promocion_AsignarProductos
             @id_promocion = @promo, @productos = @json, @id_usuario = @admin;

        DELETE #campanas;
        INSERT #campanas EXEC dbo.usp_Campana_Listar @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM #campanas
                       WHERE id_campana = @campana
                         AND estado = N'Pendiente'
                         AND promociones = 1
                         AND promociones_activas = 1
                         AND productos_asignados = 1)
            THROW 51000, N'FALLÓ PRO-12 1d: la campaña debía aparecer con sus conteos (1 promoción, 1 activa, 1 producto no excluido).', 1;
    ROLLBACK;

    /* ---------- Caso 2: filtro por estado ---------- */
    BEGIN TRAN;
        SET @hoy = CAST(SYSDATETIME() AS DATE);
        SET @fin = DATEADD(DAY, 10, @hoy);
        EXEC dbo.usp_Campana_Registrar
             @nombre = N'PRO12 campaña filtro', @tipo = N'Prueba',
             @fecha_inicio = @hoy, @fecha_fin = @fin, @id_usuario = @admin;
        SET @campana = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO12 campaña filtro');
        IF @campana IS NULL THROW 51000, N'FALLÓ PRO-12 2a: no se creó la campaña.', 1;

        DELETE #campanas;
        INSERT #campanas EXEC dbo.usp_Campana_Listar
             @estado = N'Pendiente', @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM #campanas WHERE id_campana = @campana)
            THROW 51000, N'FALLÓ PRO-12 2b: la campaña pendiente debía aparecer en el filtro Pendiente.', 1;
        IF EXISTS (SELECT 1 FROM #campanas WHERE estado <> N'Pendiente')
            THROW 51000, N'FALLÓ PRO-12 2c: el filtro Pendiente no debía devolver otros estados.', 1;

        DELETE #campanas;
        INSERT #campanas EXEC dbo.usp_Campana_Listar
             @estado = N'Finalizada', @id_usuario_consulta = @admin;
        IF EXISTS (SELECT 1 FROM #campanas WHERE id_campana = @campana)
            THROW 51000, N'FALLÓ PRO-12 2d: una campaña pendiente no debía aparecer como finalizada.', 1;
    ROLLBACK;

    /* ---------- Caso 3: usuario sin permiso -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Campana_Listar @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003
            THROW 51000, N'FALLÓ PRO-12 3a: un usuario sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar campañas.'
            THROW 51000, N'FALLÓ PRO-12 3b: el mensaje de permiso no es el esperado.', 1;
        IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-12';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
