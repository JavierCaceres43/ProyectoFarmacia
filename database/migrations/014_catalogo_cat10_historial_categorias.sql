USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 014: CAT-10 (parte categorias) - historial en
-- usp_Categoria_Registrar, usp_Categoria_Modificar y
-- usp_Categoria_Deshabilitar. Cambio e historial en una
-- transaccion con SET XACT_ABORT ON. Misma firma.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Registrar @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    DECLARE @id_categoria INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Categoria(nombre) VALUES (@nombre);
        SET @id_categoria = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Categoría ', @id_categoria, N': ', @nombre), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Categoría registrada', @referencia;
    COMMIT;
    SELECT @id_categoria AS id_categoria;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Modificar @id_categoria INT, @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre AND id_categoria <> @id_categoria) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    DECLARE @nombre_anterior NVARCHAR(80), @referencia NVARCHAR(200);
    SELECT @nombre_anterior = nombre FROM dbo.Categoria WHERE id_categoria = @id_categoria;
    BEGIN TRAN;
        UPDATE dbo.Categoria SET nombre = @nombre WHERE id_categoria = @id_categoria;
        IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Categoría ', @id_categoria, N': ', @nombre_anterior, N' -> ', @nombre), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Categoría modificada', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Deshabilitar @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Categoria SET estado = N'Deshabilitada' WHERE id_categoria = @id_categoria;
        IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Categoría ', @id_categoria, N': deshabilitada'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Categoría deshabilitada', @referencia;
    COMMIT;
END;
GO
