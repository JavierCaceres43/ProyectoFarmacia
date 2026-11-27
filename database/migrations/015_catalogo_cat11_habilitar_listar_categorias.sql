USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 015: CAT-11 (parte categorias) - procedimiento
-- nuevo usp_Categoria_Habilitar y columnas total_productos /
-- total_habilitados en usp_Categoria_Listar. Misma firma en Listar.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Habilitar @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Categoria SET estado = N'Habilitada' WHERE id_categoria = @id_categoria;
        IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Categoría ', @id_categoria, N': habilitada'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Categoría habilitada', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Listar @solo_habilitadas BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT c.id_categoria,
           c.nombre,
           c.estado,
           COUNT(p.id_producto) AS total_productos,
           COUNT(CASE WHEN p.estado = N'Habilitado' THEN p.id_producto END) AS total_habilitados
    FROM dbo.Categoria AS c
    LEFT JOIN dbo.Producto AS p ON p.id_categoria = c.id_categoria
    WHERE @solo_habilitadas = 0 OR c.estado = N'Habilitada'
    GROUP BY c.id_categoria, c.nombre, c.estado
    ORDER BY c.nombre;
END;
GO
