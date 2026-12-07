USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 043: PRO-06 - El reporte de descuentos no dice si valio la pena.
--
-- usp_Promocion_ReporteDescuentos sumaba el descuento entregado
-- agrupando por NOMBRE de promocion y de producto (dos productos
-- con el mismo nombre y distinta presentacion se sumaban como uno).
-- No mostraba si el periodo fue mejor o peor que el anterior.
--
-- Cambios (misma firma; no se agregan ni quitan parametros):
--   * Agrupa por id_promocion e id_producto (no por nombre).
--   * Devuelve nombre, marca y presentacion del producto.
--   * Columnas nuevas conservando las existentes:
--       - id_promocion, id_producto
--       - promocion / producto (nombres; producto sigue devuelto
--         con el nombre de la columna 'producto', promocion con 'promocion')
--       - marca, presentacion
--       - descuento_total
--       - unidades_anterior, ventas_netas_anterior
--       - variacion_unidades_pct, variacion_ventas_pct
--   * Columnas conservadas: promocion, producto, unidades,
--     descuento_promocion, descuento_manual, ventas_netas.
--   * Comparativo contra el periodo anterior de igual duracion:
--     mismo numero de dias inmediatamente anteriores a @desde;
--     si el periodo anterior no tiene movimiento, la variacion es NULL.
--   * Se valida el rango de fechas (@desde/@hasta obligatorias y
--     @hasta >= @desde); permiso REPORTES_VER; ventas Confirmada.
--
-- Con TRV-06 (costo por lote en la venta) se podria agregar costo
-- y margen; hoy DetalleVenta.costo_unitario queda NULL. No incluido.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ReporteDescuentos
    @desde DATE, @hasta DATE, @id_promocion INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;
    IF @desde IS NULL OR @hasta IS NULL OR @hasta < @desde
        THROW 50001, N'El rango de fechas no es válido.', 1;

    DECLARE @dias INT = DATEDIFF(DAY, @desde, @hasta) + 1;
    DECLARE @desde_ant DATE = DATEADD(DAY, -@dias, @desde);
    DECLARE @hasta_ant DATE = DATEADD(DAY, -1, @desde);

    ;WITH mov AS (
        SELECT d.id_promocion, d.id_producto,
               CASE WHEN v.fecha >= @desde THEN 1 ELSE 0 END AS es_actual,
               d.cantidad, d.descuento_promo, d.descuento_manual, d.subtotal
        FROM dbo.DetalleVenta d
        JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
        WHERE (d.descuento_promo > 0 OR d.descuento_manual > 0)
          AND (@id_promocion IS NULL OR d.id_promocion = @id_promocion)
          AND ((v.fecha >= @desde     AND v.fecha < DATEADD(DAY,1,@hasta))
            OR (v.fecha >= @desde_ant AND v.fecha < DATEADD(DAY,1,@hasta_ant)))
    ), tot AS (
        SELECT id_promocion, id_producto,
               SUM(CASE WHEN es_actual = 1 THEN cantidad END)       AS unidades,
               SUM(CASE WHEN es_actual = 1 THEN descuento_promo END)  AS descuento_promocion,
               SUM(CASE WHEN es_actual = 1 THEN descuento_manual END) AS descuento_manual,
               SUM(CASE WHEN es_actual = 1 THEN subtotal END)        AS ventas_netas,
               SUM(CASE WHEN es_actual = 0 THEN cantidad END)       AS unidades_anterior,
               SUM(CASE WHEN es_actual = 0 THEN subtotal END)       AS ventas_netas_anterior
        FROM mov
        GROUP BY id_promocion, id_producto
    )
    SELECT t.id_promocion,
           COALESCE(pr.nombre, N'(descuento manual)') AS promocion,
           t.id_producto, p.nombre AS producto, p.marca, p.presentacion,
           t.unidades, t.descuento_promocion, t.descuento_manual,
           ISNULL(t.descuento_promocion,0) + ISNULL(t.descuento_manual,0) AS descuento_total,
           t.ventas_netas, t.unidades_anterior, t.ventas_netas_anterior,
           CASE WHEN ISNULL(t.unidades_anterior,0) = 0 THEN NULL
                ELSE CAST((t.unidades - t.unidades_anterior) * 100.0 / t.unidades_anterior AS DECIMAL(9,2))
           END AS variacion_unidades_pct,
           CASE WHEN ISNULL(t.ventas_netas_anterior,0) = 0 THEN NULL
                ELSE CAST((t.ventas_netas - t.ventas_netas_anterior) * 100.0 / t.ventas_netas_anterior AS DECIMAL(9,2))
           END AS variacion_ventas_pct
    FROM tot t
    JOIN dbo.Producto p ON p.id_producto = t.id_producto
    LEFT JOIN dbo.Promocion pr ON pr.id_promocion = t.id_promocion
    WHERE t.unidades IS NOT NULL
    ORDER BY ISNULL(t.descuento_promocion,0) + ISNULL(t.descuento_manual,0) DESC, p.nombre;
END;
GO
