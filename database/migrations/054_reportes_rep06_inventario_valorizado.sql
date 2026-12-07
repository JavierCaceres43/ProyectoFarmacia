USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ---------- CU-62 REP-06: inventario valorizado por lote + no vendible + reservado ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Inventario @dias_vencimiento INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;

    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE);

    SELECT p.nombre AS producto, p.marca, p.presentacion,
           SUM(l.cantidad) AS unidades,
           SUM(l.cantidad * COALESCE(l.costo_unitario,p.precio_costo)) AS valor_al_costo,
           SUM(l.cantidad_reservada) AS unidades_reservadas,
           SUM(CASE WHEN l.estado = N'Disponible'
                         AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= @hoy)
                    THEN l.cantidad - l.cantidad_reservada ELSE 0 END) AS unidades_disponibles,
           SUM(CASE WHEN l.estado = N'Vencido'
                         OR (l.fecha_vencimiento IS NOT NULL AND l.fecha_vencimiento < @hoy)
                    THEN l.cantidad ELSE 0 END) AS unidades_vencidas,
           SUM(CASE WHEN l.estado = N'Bloqueado' THEN l.cantidad ELSE 0 END) AS unidades_bloqueadas,
           SUM(CASE WHEN l.estado = N'Vencido'
                         OR (l.fecha_vencimiento IS NOT NULL AND l.fecha_vencimiento < @hoy)
                    THEN l.cantidad * COALESCE(l.costo_unitario,p.precio_costo) ELSE 0 END) AS valor_vencido,
           SUM(CASE WHEN l.estado = N'Bloqueado'
                    THEN l.cantidad * COALESCE(l.costo_unitario,p.precio_costo) ELSE 0 END) AS valor_bloqueado
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto
    WHERE l.cantidad > 0
    GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion ORDER BY valor_al_costo DESC;
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias_vencimiento, @id_usuario;
END;
GO
