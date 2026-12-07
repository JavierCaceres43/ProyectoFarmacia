USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ================= REPORTES OPERATIVOS ================= */
-- REP-04: cobros por medio solo de ventas confirmadas; separar cobros posteriores.
-- CU-60: ventas confirmadas por día, por producto y por medio de pago
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Ventas @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT CAST(v.fecha AS DATE) AS dia, COUNT(*) AS ventas, SUM(v.total) AS total, SUM(v.descuento_total) AS descuentos
    FROM dbo.Venta v WHERE v.estado = N'Confirmada' AND v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY CAST(v.fecha AS DATE) ORDER BY dia;
    SELECT p.nombre AS producto, p.marca, p.presentacion, SUM(d.cantidad) AS unidades, SUM(d.subtotal) AS importe
    FROM dbo.DetalleVenta d JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion ORDER BY importe DESC;
    SELECT m.nombre AS medio_pago,
           CASE WHEN c.posterior = 1 THEN N'Crédito posterior' ELSE N'Del día' END AS tipo_cobro,
           COUNT(*) AS cobros, SUM(c.monto) AS importe
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta AND v.estado = N'Confirmada' JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.fecha >= @desde AND c.fecha < DATEADD(DAY,1,@hasta) GROUP BY m.nombre, c.posterior ORDER BY m.nombre, c.posterior;
END;
GO
