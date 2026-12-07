USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-10: vencimientos disponibles para reportes con REPORTES_VER. */
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_AlertasVencimiento @dias INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR', N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    DECLARE @d INT = COALESCE(@dias, dbo.fn_ParametroInt(N'DIAS_ALERTA_VENCIMIENTO',60)), @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT p.id_producto, p.nombre, p.presentacion, l.id_lote, l.numero_lote, l.fecha_vencimiento, l.cantidad,
           DATEDIFF(DAY,@hoy,l.fecha_vencimiento) AS dias_restantes,
           CASE WHEN l.fecha_vencimiento < @hoy THEN N'Vencido' ELSE N'Por vencer' END AS situacion
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto
    WHERE l.cantidad > 0 AND l.fecha_vencimiento IS NOT NULL AND l.fecha_vencimiento <= DATEADD(DAY,@d,@hoy)
    ORDER BY l.fecha_vencimiento, p.nombre;
END;
GO
