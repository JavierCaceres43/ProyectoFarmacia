USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ================= REPORTES OPERATIVOS ================= */
-- REP-05: ventas netas restando devoluciones; devoluciones en la fecha de la venta original.
-- CU-60: ventas confirmadas por día, por producto y por medio de pago
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Ventas @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;

    ;WITH mov_dia AS (
        SELECT CAST(v.fecha AS DATE) AS dia, COUNT(*) AS ventas, SUM(v.total) AS total,
               SUM(v.descuento_total) AS descuentos, CAST(0 AS DECIMAL(14,2)) AS devoluciones
        FROM dbo.Venta v
        WHERE v.estado = N'Confirmada' AND v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
        GROUP BY CAST(v.fecha AS DATE)
        UNION ALL
        SELECT CAST(v.fecha AS DATE) AS dia, 0 AS ventas, CAST(0 AS DECIMAL(14,2)) AS total,
               CAST(0 AS DECIMAL(14,2)) AS descuentos,
               SUM(CAST(ROUND(d.subtotal * dd.cantidad / d.cantidad, 2) AS DECIMAL(14,2))) AS devoluciones
        FROM dbo.DevolucionVenta dv
        JOIN dbo.Venta v ON v.id_venta = dv.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.DetalleDevVenta dd ON dd.id_devolucion = dv.id_devolucion
        JOIN dbo.DetalleVenta d ON d.id_detalle = dd.id_detalle_venta
        WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
        GROUP BY CAST(v.fecha AS DATE)
    )
    SELECT dia,
           SUM(ventas) AS ventas, SUM(total) AS total, SUM(descuentos) AS descuentos,
           SUM(devoluciones) AS devoluciones, SUM(total) - SUM(devoluciones) AS total_neto
    FROM mov_dia
    GROUP BY dia ORDER BY dia;

    ;WITH mov_producto AS (
        SELECT p.id_producto, p.nombre, p.marca, p.presentacion,
               d.cantidad AS unidades, d.subtotal AS importe,
               0 AS devueltas, CAST(0 AS DECIMAL(14,2)) AS importe_dev
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
        UNION ALL
        SELECT p.id_producto, p.nombre, p.marca, p.presentacion,
               0 AS unidades, CAST(0 AS DECIMAL(14,2)) AS importe,
               dd.cantidad AS devueltas,
               CAST(ROUND(d.subtotal * dd.cantidad / d.cantidad, 2) AS DECIMAL(14,2)) AS importe_dev
        FROM dbo.DevolucionVenta dv
        JOIN dbo.Venta v ON v.id_venta = dv.id_venta AND v.estado = N'Confirmada'
        JOIN dbo.DetalleDevVenta dd ON dd.id_devolucion = dv.id_devolucion
        JOIN dbo.DetalleVenta d ON d.id_detalle = dd.id_detalle_venta
        JOIN dbo.Producto p ON p.id_producto = d.id_producto
        WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
    )
    SELECT nombre AS producto, marca, presentacion,
           SUM(unidades) AS unidades, SUM(importe) AS importe,
           SUM(devueltas) AS devueltas, SUM(importe) - SUM(importe_dev) AS importe_neto
    FROM mov_producto
    GROUP BY id_producto, nombre, marca, presentacion
    ORDER BY importe DESC;

    SELECT m.nombre AS medio_pago,
           CASE WHEN c.posterior = 1 THEN N'Crédito posterior' ELSE N'Del día' END AS tipo_cobro,
           COUNT(*) AS cobros, SUM(c.monto) AS importe
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta AND v.estado = N'Confirmada' JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.fecha >= @desde AND c.fecha < DATEADD(DAY,1,@hasta) GROUP BY m.nombre, c.posterior ORDER BY m.nombre, c.posterior;
END;
GO
