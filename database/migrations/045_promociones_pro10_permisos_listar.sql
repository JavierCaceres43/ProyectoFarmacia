USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 045: PRO-10 - Permisos de usp_Promocion_Listar mezclados.
--
-- Antes, el permiso exigido por usp_Promocion_Listar dependia de
-- @solo_vigentes: con 1 bastaba PRODUCTOS_CONSULTAR o
-- PROMOCIONES_GESTIONAR; con 0 se exigia PROMOCIONES_GESTIONAR.
--
-- Separa:
--   * usp_Promocion_Listar        -> gestion; siempre PROMOCIONES_GESTIONAR.
--   * usp_Promocion_ListarVigentes-> lectura pública (punto de venta);
--       PRODUCTOS_CONSULTAR o PROMOCIONES_GESTIONAR; solo promociones
--       Activa en campañas Vigente dentro de fechas.
--
-- No se cambia la firma ni la salida de usp_Promocion_Listar.
-- No se edita database/install.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Listar @id_campana INT = NULL, @solo_vigentes BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    SELECT p.id_promocion, c.nombre AS campana, p.nombre, p.tipo_descuento, p.valor, p.estado AS estado_promocion, c.estado AS estado_campana, c.fecha_inicio, c.fecha_fin,
           (SELECT STRING_AGG(pr.nombre, N', ') FROM dbo.ProductoPromocion pp JOIN dbo.Producto pr ON pr.id_producto = pp.id_producto WHERE pp.id_promocion = p.id_promocion AND pp.excluido = 0) AS productos
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE (@id_campana IS NULL OR p.id_campana = @id_campana)
      AND (@solo_vigentes = 0 OR (p.estado = N'Activa' AND c.estado = N'Vigente' AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin))
    ORDER BY c.fecha_inicio DESC, p.nombre;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ListarVigentes
    @id_campana INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR', N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar promociones.', 1;
    SELECT p.id_promocion, c.nombre AS campana, p.nombre, p.tipo_descuento, p.valor, p.estado AS estado_promocion, c.estado AS estado_campana, c.fecha_inicio, c.fecha_fin,
           (SELECT STRING_AGG(pr.nombre, N', ') FROM dbo.ProductoPromocion pp JOIN dbo.Producto pr ON pr.id_producto = pp.id_producto WHERE pp.id_promocion = p.id_promocion AND pp.excluido = 0) AS productos
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE (@id_campana IS NULL OR p.id_campana = @id_campana)
      AND p.estado = N'Activa' AND c.estado = N'Vigente' AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
    ORDER BY c.fecha_inicio DESC, p.nombre;
END;
GO
