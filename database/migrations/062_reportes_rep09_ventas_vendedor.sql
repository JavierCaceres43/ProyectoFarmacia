USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: ventas por vendedor. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_VentasVendedor
    @desde DATE,
    @hasta DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    SELECT u.nombre AS vendedor,
           u.usuario AS usuario_login,
           COUNT(*) AS ventas,
           COUNT(DISTINCT v.id_cliente) AS clientes,
           SUM(v.total) AS total,
           SUM(v.descuento_total) AS descuentos,
           SUM(CASE WHEN v.condicion = N'Contado' THEN v.total ELSE 0 END) AS contado,
           SUM(CASE WHEN v.condicion = N'Credito' THEN v.total ELSE 0 END) AS credito,
           CAST(SUM(v.total) * 1.0 / NULLIF(COUNT(*),0) AS DECIMAL(14,2)) AS ticket_promedio,
           MAX(v.fecha) AS ultima_venta
    FROM dbo.Venta v
    JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario
    WHERE v.estado = N'Confirmada'
      AND v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta)
    GROUP BY v.id_usuario, u.nombre, u.usuario
    ORDER BY total DESC;
END;
GO
