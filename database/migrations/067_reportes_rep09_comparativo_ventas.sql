USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: comparativo de ventas por categoría entre dos períodos. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_ComparativoVentas
    @desde1 DATE, @hasta1 DATE,
    @desde2 DATE, @hasta2 DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    ;WITH p1 AS (
        SELECT p.id_categoria, c.nombre AS categoria,
               SUM(d.subtotal) AS importe, SUM(d.cantidad) AS unidades
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
        WHERE v.fecha >= @desde1 AND v.fecha < DATEADD(DAY,1,@hasta1)
        GROUP BY p.id_categoria, c.nombre
    ), p2 AS (
        SELECT p.id_categoria, c.nombre AS categoria,
               SUM(d.subtotal) AS importe, SUM(d.cantidad) AS unidades
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
        WHERE v.fecha >= @desde2 AND v.fecha < DATEADD(DAY,1,@hasta2)
        GROUP BY p.id_categoria, c.nombre
    ), categorias AS (
        SELECT id_categoria, categoria FROM p1
        UNION
        SELECT id_categoria, categoria FROM p2
    )
    SELECT co.categoria,
           COALESCE(p1.importe,0) AS importe_1,
           COALESCE(p1.unidades,0) AS unidades_1,
           COALESCE(p2.importe,0) AS importe_2,
           COALESCE(p2.unidades,0) AS unidades_2,
           COALESCE(p2.importe,0) - COALESCE(p1.importe,0) AS variacion_importe,
           CAST((COALESCE(p2.importe,0) - COALESCE(p1.importe,0)) * 100.0
                / NULLIF(p1.importe,0) AS DECIMAL(9,2)) AS variacion_pct
    FROM categorias co
    LEFT JOIN p1 ON p1.id_categoria = co.id_categoria
    LEFT JOIN p2 ON p2.id_categoria = co.id_categoria
    ORDER BY COALESCE(p2.importe,0) DESC, co.categoria;
END;
GO
