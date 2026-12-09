USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: ventas por categoría. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_VentasCategoria
    @desde DATE,
    @hasta DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    ;WITH ventas_categoria AS (
        SELECT p.id_categoria, c.nombre AS categoria,
               p.id_producto, d.cantidad, d.subtotal
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
        WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
    ), agregado AS (
        SELECT id_categoria, categoria,
               COUNT(DISTINCT id_producto) AS productos,
               SUM(cantidad) AS unidades,
               SUM(subtotal) AS importe
        FROM ventas_categoria
        GROUP BY id_categoria, categoria
    ), total AS (
        SELECT SUM(importe) AS importe_total FROM agregado
    )
    SELECT a.categoria, a.productos, a.unidades, a.importe,
           CAST(a.importe * 100.0 / NULLIF(t.importe_total,0) AS DECIMAL(9,2)) AS participacion_pct
    FROM agregado a CROSS JOIN total t
    ORDER BY a.importe DESC;
END;
GO
