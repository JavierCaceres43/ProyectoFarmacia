USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 024: Gap de contrato - listar codigos de un producto.
-- Crea usp_CodigoProducto_Listar (@id_producto, @id_usuario_consulta)
-- con permiso PRODUCTOS_CONSULTAR. Devuelve id_codigo, tipo, codigo,
-- presentacion, activo, id_presentacion ordenados por activo DESC.
-- No existe en el anexo; anotar en el PR para que el owner lo agregue.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Listar
    @id_producto INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto)
        THROW 50001, N'El producto no existe.', 1;
    SELECT id_codigo, tipo, codigo, presentacion, activo, id_presentacion
    FROM dbo.CodigoProducto
    WHERE id_producto = @id_producto
    ORDER BY activo DESC, id_codigo;
END;
GO
