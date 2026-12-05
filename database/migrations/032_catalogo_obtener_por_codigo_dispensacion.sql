USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 032: CAT-07 / VTA-06 - usp_Producto_ObtenerPorCodigo devuelve
-- los datos de dispensacion que el punto de venta necesita (D-01 y D-03).
-- Misma firma que la migracion 022. Conserva permiso, filtro cp.activo = 1,
-- stock_disponible y proximo_vencimiento. Agrega al FINAL del SELECT:
-- tipo_dispensacion, es_fraccionable, unidad_base, controla_lote,
-- cadena_frio, es_medicamento. No devuelve costos.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Producto_ObtenerPorCodigo @codigo NVARCHAR(60), @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_venta, p.estado,
           COALESCE((SELECT SUM(l.cantidad - l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
                      AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0) AS stock_disponible,
           (SELECT MIN(l.fecha_vencimiento) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
            AND l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) AS proximo_vencimiento,
           p.tipo_dispensacion, p.es_fraccionable, p.unidad_base, p.controla_lote,
           p.cadena_frio, p.es_medicamento
    FROM dbo.CodigoProducto cp JOIN dbo.Producto p ON p.id_producto = cp.id_producto WHERE cp.codigo = @codigo AND cp.activo = 1;
END;
GO
