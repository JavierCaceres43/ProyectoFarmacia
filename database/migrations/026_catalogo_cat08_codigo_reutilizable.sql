USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 026: CAT-08 - un codigo reemplazado no se puede reutilizar.
-- Se elimina la restriccion UNIQUE (codigo) de la tabla y se crea un
-- indice unico parcial WHERE activo = 1, para permitir reutilizar codigos
-- inactivos (reemplazados) mientras se sigue prohibiendo duplicar activos.
-- ============================================================

IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_CodigoProducto_codigo'
           AND object_id = OBJECT_ID(N'dbo.CodigoProducto'))
    ALTER TABLE dbo.CodigoProducto DROP CONSTRAINT UQ_CodigoProducto_codigo;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_CodigoProducto_codigo_activo'
               AND object_id = OBJECT_ID(N'dbo.CodigoProducto'))
    CREATE UNIQUE INDEX UX_CodigoProducto_codigo_activo
    ON dbo.CodigoProducto(codigo) WHERE activo = 1;
GO

/* ---------- Asociar codigo (permite reutilizar inactivos) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Asociar @id_producto INT, @tipo NVARCHAR(20), @codigo NVARCHAR(60), @presentacion NVARCHAR(100) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto) THROW 50001, N'El producto no existe.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @codigo AND activo = 1) THROW 50001, N'Ese código ya está asociado a un producto.', 1;
    INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) VALUES (@tipo,@codigo,@presentacion,@id_producto);
    DECLARE @nuevo_codigo INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Código asociado', @nuevo_codigo;
    SELECT @nuevo_codigo AS id_codigo;
END;
GO

/* ---------- Reemplazar codigo (permite reutilizar inactivos) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Reemplazar @id_codigo INT, @nuevo_codigo NVARCHAR(60), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @nuevo_codigo AND activo = 1) THROW 50001, N'El nuevo código ya está asociado a un producto.', 1;
    BEGIN TRAN;
        INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) SELECT tipo,@nuevo_codigo,presentacion,id_producto FROM dbo.CodigoProducto WHERE id_codigo = @id_codigo;
        IF @@ROWCOUNT = 0 THROW 50001, N'El código a reemplazar no existe.', 1;
        DECLARE @nuevo INT = SCOPE_IDENTITY();
        UPDATE dbo.CodigoProducto SET activo = 0 WHERE id_codigo = @id_codigo;
    COMMIT;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Código reemplazado', @nuevo;
    SELECT @nuevo AS id_codigo;
END;
GO
