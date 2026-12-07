USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 041: PRO-12 - Listado de campanas.
--
-- El modulo de promociones no tenia forma de listar campanas:
-- solo existian Registrar, Activar y Finalizar. La pantalla
-- "Campanas" terminaba mostrando promociones.
--
--   * Devuelve todas las campanas, con filtro opcional por estado.
--   * Incluye el conteo de promociones, de promociones activas y de
--     productos asignados (excluido = 0). usp_Campana_Activar exige
--     al menos una promocion activa con productos; el conteo permite
--     explicar por que una campana no se puede activar.
--   * Mismo criterio de permisos que el listado de gestion
--     usp_Promocion_Listar (@solo_vigentes = 0): PROMOCIONES_GESTIONAR.
--   * Orden: Vigente, Pendiente, Finalizada, Desactivada y, dentro de
--     cada estado, la mas reciente primero.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Campana_Listar
    @estado NVARCHAR(20) = NULL,
    @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar campañas.', 1;

    SELECT c.id_campana, c.nombre, c.tipo, c.fecha_inicio, c.fecha_fin, c.estado,
           (SELECT COUNT(*)
              FROM dbo.Promocion p
             WHERE p.id_campana = c.id_campana) AS promociones,
           (SELECT COUNT(*)
              FROM dbo.Promocion p
             WHERE p.id_campana = c.id_campana AND p.estado = N'Activa') AS promociones_activas,
           (SELECT COUNT(DISTINCT pp.id_producto)
              FROM dbo.Promocion p
              JOIN dbo.ProductoPromocion pp
                ON pp.id_promocion = p.id_promocion AND pp.excluido = 0
             WHERE p.id_campana = c.id_campana) AS productos_asignados
    FROM dbo.Campana c
    WHERE (@estado IS NULL OR c.estado = @estado)
    ORDER BY CASE c.estado
                 WHEN N'Vigente' THEN 0
                 WHEN N'Pendiente' THEN 1
                 WHEN N'Finalizada' THEN 2
                 ELSE 3
             END,
             c.fecha_inicio DESC,
             c.id_campana DESC;
END;
GO
