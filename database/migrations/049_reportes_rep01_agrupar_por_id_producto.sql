USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ================= REPORTES OPERATIVOS ================= */
-- REP-01: agrupar por id_producto, no por nombre.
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
    SELECT m.nombre AS medio_pago, COUNT(*) AS cobros, SUM(c.monto) AS importe
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta AND v.estado <> N'Anulada' JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.fecha >= @desde AND c.fecha < DATEADD(DAY,1,@hasta) GROUP BY m.nombre ORDER BY importe DESC;
END;
GO
-- CU-61
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Compras @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT pv.nombre AS proveedor, COUNT(*) AS compras, SUM(c.total) AS total_comprado, SUM(c.saldo_por_pagar) AS saldo_por_pagar
    FROM dbo.Compra c JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor WHERE c.estado <> N'Anulada' AND c.fecha BETWEEN @desde AND @hasta GROUP BY pv.nombre ORDER BY total_comprado DESC;
    SELECT p.nombre AS producto, p.marca, p.presentacion, SUM(d.cantidad) AS unidades, SUM(d.cantidad * d.costo_unitario) AS costo_factura, SUM(d.cantidad * COALESCE(d.costo_ajustado,d.costo_unitario)) AS costo_ajustado
    FROM dbo.DetalleCompra d JOIN dbo.Compra c ON c.id_compra = d.id_compra AND c.estado <> N'Anulada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE c.fecha BETWEEN @desde AND @hasta GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion ORDER BY costo_ajustado DESC;
END;
GO
-- CU-62
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Inventario @dias_vencimiento INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT p.nombre AS producto, p.marca, p.presentacion, SUM(l.cantidad) AS unidades, SUM(l.cantidad * p.precio_costo) AS valor_al_costo
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto WHERE l.cantidad > 0 GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion ORDER BY valor_al_costo DESC;
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias_vencimiento, @id_usuario;
END;
GO
