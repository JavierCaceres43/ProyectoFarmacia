USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Lote_Listar @id_producto INT, @incluir_agotados BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT id_lote, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada,
           CASE WHEN estado = N'Disponible' AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))
                THEN cantidad - cantidad_reservada ELSE 0 END AS disponible, estado,
           CASE WHEN fecha_vencimiento IS NULL THEN NULL ELSE DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), fecha_vencimiento) END AS dias_para_vencer,
           CASE WHEN estado IN (N'Bloqueado',N'Vencido') OR fecha_vencimiento < CAST(SYSDATETIME() AS DATE)
                THEN cantidad ELSE 0 END AS stock_no_vendible
    FROM dbo.Lote WHERE id_producto = @id_producto AND (@incluir_agotados = 1 OR cantidad > 0) ORDER BY fecha_vencimiento, id_lote;
END;
GO