USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ---------- CU-61 REP-07: filtros de fecha base y estado ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Compras
    @desde DATE,
    @hasta DATE,
    @id_usuario INT,
    @fecha_base NVARCHAR(10) = N'Factura',
    @estado NVARCHAR(20) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;

    SET @fecha_base = COALESCE(@fecha_base,N'Factura');
    IF @fecha_base NOT IN (N'Factura',N'Recepcion')
        THROW 50001, N'El parámetro @fecha_base debe ser Factura o Recepcion.', 1;
    IF @estado IS NOT NULL AND @estado NOT IN (N'Registrada',N'Recibida parcial',N'Recibida',N'Anulada')
        THROW 50001, N'El parámetro @estado no es válido.', 1;

    SELECT pv.nombre AS proveedor, COUNT(*) AS compras, SUM(c.total) AS total_comprado, SUM(c.saldo_por_pagar) AS saldo_por_pagar
    FROM dbo.Compra c
    JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor
    OUTER APPLY (
        SELECT MAX(r.fecha) AS fecha_recepcion
        FROM dbo.Recepcion r
        WHERE r.id_compra = c.id_compra AND r.estado = N'Confirmada'
    ) rec
    WHERE ((@estado IS NULL AND c.estado <> N'Anulada') OR (@estado IS NOT NULL AND c.estado = @estado))
      AND ((@fecha_base = N'Factura' AND c.fecha BETWEEN @desde AND @hasta)
        OR (@fecha_base = N'Recepcion' AND rec.fecha_recepcion BETWEEN @desde AND @hasta))
    GROUP BY pv.nombre ORDER BY total_comprado DESC;

    SELECT p.nombre AS producto, p.marca, p.presentacion, SUM(d.cantidad) AS unidades, SUM(d.cantidad * d.costo_unitario) AS costo_factura, SUM(d.cantidad * COALESCE(d.costo_ajustado,d.costo_unitario)) AS costo_ajustado
    FROM dbo.DetalleCompra d
    JOIN dbo.Compra c ON c.id_compra = d.id_compra
    JOIN dbo.Producto p ON p.id_producto = d.id_producto
    OUTER APPLY (
        SELECT MAX(r.fecha) AS fecha_recepcion
        FROM dbo.Recepcion r
        WHERE r.id_compra = c.id_compra AND r.estado = N'Confirmada'
    ) rec
    WHERE ((@estado IS NULL AND c.estado <> N'Anulada') OR (@estado IS NOT NULL AND c.estado = @estado))
      AND ((@fecha_base = N'Factura' AND c.fecha BETWEEN @desde AND @hasta)
        OR (@fecha_base = N'Recepcion' AND rec.fecha_recepcion BETWEEN @desde AND @hasta))
    GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion ORDER BY costo_ajustado DESC;
END;
GO
