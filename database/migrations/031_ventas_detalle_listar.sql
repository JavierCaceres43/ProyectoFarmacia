USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* VEN-03: el comprobante de venta no devuelve id_detalle.
   Este procedimiento nuevo (no modifica ninguno existente) permite a la pantalla
   de devoluciones listar las líneas disponibles de una venta confirmada. */
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Detalle_Listar
    @id_venta INT,
    @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_REGISTRAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_DEVOLVER') = 0
        THROW 50003, N'No tiene permiso para consultar el detalle de ventas.', 1;

    SELECT d.id_detalle,
           d.id_producto,
           p.nombre AS producto,
           d.cantidad,
           d.cantidad - COALESCE((
               SELECT SUM(dd.cantidad)
               FROM dbo.DetalleDevVenta dd
               WHERE dd.id_detalle_venta = d.id_detalle
           ), 0) AS cantidad_disponible,
           d.subtotal
    FROM dbo.DetalleVenta d
    JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE d.id_venta = @id_venta
    ORDER BY d.id_detalle;
END;
GO