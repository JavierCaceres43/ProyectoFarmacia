USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: utilidad y margen por producto. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_UtilidadProducto
    @desde DATE,
    @hasta DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    ;WITH mov AS (
        SELECT p.id_producto, p.nombre, p.marca, p.presentacion,
               d.cantidad, d.subtotal,
               COALESCE(d.costo_unitario,p.precio_costo) AS costo_unitario_real,
               CASE WHEN d.costo_unitario IS NULL THEN 1 ELSE 0 END AS sin_costo
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
    ), agregado AS (
        SELECT id_producto, nombre, marca, presentacion,
               SUM(cantidad) AS unidades,
               SUM(subtotal) AS importe,
               SUM(cantidad * costo_unitario_real) AS costo,
               SUM(sin_costo) AS lineas_sin_costo
        FROM mov
        GROUP BY id_producto, nombre, marca, presentacion
    )
    SELECT nombre AS producto, marca, presentacion,
           unidades, importe, costo,
           importe - costo AS utilidad,
           CAST((importe - costo) * 100.0 / NULLIF(importe,0) AS DECIMAL(9,2)) AS margen_pct,
           lineas_sin_costo
    FROM agregado
    ORDER BY importe - costo DESC;
END;
GO
