/* =====================================================================
   FARMACIA MAMAN - Migracion 027
   CMP-01: el detalle de compra debe servir para operar, no solo para mirar.

   Problema: usp_Compra_ObtenerDetalle devolvia las lineas sin id_producto ni
   controla_lote, y no devolvia las recepciones de la compra. Con eso el
   frontend no podia:
     - listar los lotes del producto para registrar una devolucion,
     - saber cuanto de cada linea ya se recibio,
     - confirmar una recepcion pendiente.

   Solucion (compatible hacia atras: solo se agregan columnas y un recordset):
     - Recordset 2 (lineas): + id_producto, controla_lote, cantidad_recibida.
     - Recordset 5 (nuevo): recepciones de la compra.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Compra_ObtenerDetalle @id_compra INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar compras.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra) THROW 50001, N'La compra no existe.', 1;

    SELECT c.*, p.nombre AS proveedor
    FROM dbo.Compra c JOIN dbo.Proveedor p ON p.id_proveedor = c.id_proveedor
    WHERE c.id_compra = @id_compra;

    SELECT d.id_detalle, d.id_producto, pr.nombre AS producto, pr.controla_lote,
           d.cantidad, d.costo_unitario, d.costo_ajustado, d.destino,
           COALESCE((SELECT SUM(dr.cant_recibida - dr.cant_danada)
                     FROM dbo.DetalleRecepcion dr
                     JOIN dbo.Recepcion r ON r.id_recepcion = dr.id_recepcion
                     WHERE dr.id_detalle_compra = d.id_detalle AND r.estado = N'Confirmada'), 0) AS cantidad_recibida
    FROM dbo.DetalleCompra d
    JOIN dbo.Producto pr ON pr.id_producto = d.id_producto
    WHERE d.id_compra = @id_compra
    ORDER BY d.id_detalle;

    SELECT c.id_costo, c.tipo, c.importe, c.fecha, c.cobrado_por, pv.nombre AS empresa, c.saldo_por_pagar,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.DistribucionCosto dc WHERE dc.id_costo = c.id_costo) THEN 1 ELSE 0 END AS distribuido
    FROM dbo.CostoAdicional c LEFT JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor
    WHERE c.id_compra = @id_compra
    ORDER BY c.id_costo;

    SELECT pg.id_pago, pg.fecha, pg.monto, m.nombre AS medio, pg.referencia
    FROM dbo.PagoProveedor pg JOIN dbo.MedioPago m ON m.id_medio = pg.id_medio
    WHERE pg.id_compra = @id_compra
    ORDER BY pg.id_pago;

    SELECT r.id_recepcion, r.fecha, r.estado
    FROM dbo.Recepcion r
    WHERE r.id_compra = @id_compra
    ORDER BY r.id_recepcion DESC;
END;
GO
