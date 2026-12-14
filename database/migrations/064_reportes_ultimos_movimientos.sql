USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- =====================================================================
-- Migración 064: REP-11 - Últimos movimientos de todos los módulos
-- Unifica los movimientos que ya guardan los demás módulos (ventas,
-- compras, recepciones, caja, tesorería, inventario y gastos) para que
-- el módulo de reportes muestre el último movimiento de cada uno y,
-- opcionalmente, los movimientos de un rango de fechas.
-- Idempotente: CREATE OR ALTER.
-- =====================================================================

CREATE OR ALTER PROCEDURE dbo.usp_Reporte_UltimosMovimientos
    @id_usuario INT,
    @desde DATE = NULL,
    @hasta DATE = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    IF @desde IS NOT NULL AND @hasta IS NOT NULL AND @desde > @hasta THROW 50001, N'La fecha inicial no puede ser posterior a la fecha final.', 1;

    DECLARE @d DATETIME2 = IIF(@desde IS NULL, CAST('19000101' AS DATETIME2), CAST(@desde AS DATETIME2));
    DECLARE @h DATETIME2 = IIF(@hasta IS NULL, CAST('99991231' AS DATETIME2), DATEADD(DAY, 1, CAST(@hasta AS DATETIME2)));

    /* ---------- 1. Último movimiento de cada módulo ---------- */
    SELECT x.modulo, x.tipo, x.id_registro, x.fecha, x.referencia, x.monto, x.estado, x.usuario
    FROM (
        SELECT TOP 1 N'Ventas' AS modulo, N'Venta' AS tipo, CAST(v.id_venta AS NVARCHAR(20)) AS id_registro,
               CAST(v.fecha AS DATETIME2) AS fecha, CONCAT(N'Venta #', v.id_venta) AS referencia,
               CAST(v.total AS DECIMAL(14,2)) AS monto, CAST(v.estado AS NVARCHAR(30)) AS estado, u.nombre AS usuario
        FROM dbo.Venta v LEFT JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario
        WHERE v.fecha >= @d AND v.fecha < @h
        ORDER BY v.fecha DESC, v.id_venta DESC
        UNION ALL
        SELECT TOP 1 N'Compras', N'Compra', CAST(c.id_compra AS NVARCHAR(20)),
               CAST(c.fecha AS DATETIME2), CONCAT(N'Compra ', c.documento_ref),
               CAST(c.total AS DECIMAL(14,2)), CAST(c.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.Compra c LEFT JOIN dbo.Usuario u ON u.id_usuario = c.id_usuario
        WHERE c.fecha >= @d AND c.fecha < @h
        ORDER BY c.fecha DESC, c.id_compra DESC
        UNION ALL
        SELECT TOP 1 N'Compras y gastos', N'Recepción', CAST(r.id_recepcion AS NVARCHAR(20)),
               CAST(r.fecha AS DATETIME2), CONCAT(N'Recepción #', r.id_recepcion, N' de compra #', r.id_compra),
               CAST(NULL AS DECIMAL(14,2)), CAST(r.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.Recepcion r LEFT JOIN dbo.Usuario u ON u.id_usuario = r.id_usuario
        WHERE r.fecha >= @d AND r.fecha < @h
        ORDER BY r.fecha DESC, r.id_recepcion DESC
        UNION ALL
        SELECT TOP 1 N'Caja y tesorería', N'Turno de caja', CAST(s.id_sesion AS NVARCHAR(20)),
               CAST(s.apertura AS DATETIME2), CONCAT(N'Turno #', s.id_sesion, N' - ', s.estado),
               CAST(COALESCE(s.saldo_final, s.saldo_inicial) AS DECIMAL(14,2)), CAST(s.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.SesionCaja s LEFT JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
        WHERE s.apertura >= @d AND s.apertura < @h
        ORDER BY s.apertura DESC, s.id_sesion DESC
        UNION ALL
        SELECT TOP 1 N'Caja y tesorería', N'Movimiento de caja', CAST(mc.id_movimiento AS NVARCHAR(20)),
               CAST(mc.fecha AS DATETIME2), CONCAT(mc.tipo, N': ', mc.concepto),
               CAST(mc.monto AS DECIMAL(14,2)), CAST(mc.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoCaja mc LEFT JOIN dbo.Usuario u ON u.id_usuario = mc.id_usuario_registro
        WHERE mc.fecha >= @d AND mc.fecha < @h
        ORDER BY mc.fecha DESC, mc.id_movimiento DESC
        UNION ALL
        SELECT TOP 1 N'Caja y tesorería', N'Movimiento bancario', CAST(mb.id_movimiento AS NVARCHAR(20)),
               CAST(mb.fecha AS DATETIME2), CONCAT(mb.tipo, N' - ', COALESCE(mb.referencia, N'sin referencia')),
               CAST(mb.monto AS DECIMAL(14,2)), CAST(mb.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoBancario mb LEFT JOIN dbo.Usuario u ON u.id_usuario = mb.id_usuario_registro
        WHERE mb.fecha >= @d AND mb.fecha < @h
        ORDER BY mb.fecha DESC, mb.id_movimiento DESC
        UNION ALL
        SELECT TOP 1 N'Inventario', N'Movimiento de inventario', CAST(mi.id_movimiento AS NVARCHAR(20)),
               CAST(mi.fecha AS DATETIME2), CONCAT(mi.tipo, N' de ', mi.cantidad, N' u. - ', COALESCE(mi.motivo, N'sin motivo')),
               CAST(NULL AS DECIMAL(14,2)), CAST(N'Registrado' AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoInventario mi LEFT JOIN dbo.Usuario u ON u.id_usuario = mi.id_usuario
        WHERE mi.fecha >= @d AND mi.fecha < @h
        ORDER BY mi.fecha DESC, mi.id_movimiento DESC
        UNION ALL
        SELECT TOP 1 N'Compras y gastos', N'Gasto', CAST(g.id_gasto AS NVARCHAR(20)),
               CAST(g.fecha AS DATETIME2), CONCAT(N'Gasto: ', g.clasificacion),
               CAST(g.importe AS DECIMAL(14,2)), CAST(g.tipo AS NVARCHAR(30)), u.nombre
        FROM dbo.Gasto g LEFT JOIN dbo.Usuario u ON u.id_usuario = g.id_usuario
        WHERE g.fecha >= @d AND g.fecha < @h
        ORDER BY g.fecha DESC, g.id_gasto DESC
    ) x
    ORDER BY x.fecha DESC;

    /* ---------- 2. Movimientos recientes (últimos 60 del rango) ---------- */
    SELECT TOP 60 y.modulo, y.tipo, y.referencia, y.fecha, y.monto, y.estado, y.usuario
    FROM (
        SELECT N'Ventas' AS modulo, N'Venta' AS tipo, CONCAT(N'Venta #', v.id_venta) AS referencia,
               CAST(v.fecha AS DATETIME2) AS fecha, CAST(v.total AS DECIMAL(14,2)) AS monto,
               CAST(v.estado AS NVARCHAR(30)) AS estado, u.nombre AS usuario
        FROM dbo.Venta v LEFT JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario
        WHERE v.fecha >= @d AND v.fecha < @h
        UNION ALL
        SELECT N'Compras', N'Compra', CONCAT(N'Compra ', c.documento_ref), CAST(c.fecha AS DATETIME2),
               CAST(c.total AS DECIMAL(14,2)), CAST(c.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.Compra c LEFT JOIN dbo.Usuario u ON u.id_usuario = c.id_usuario
        WHERE c.fecha >= @d AND c.fecha < @h
        UNION ALL
        SELECT N'Compras y gastos', N'Recepción', CONCAT(N'Recepción #', r.id_recepcion, N' de compra #', r.id_compra),
               CAST(r.fecha AS DATETIME2), CAST(NULL AS DECIMAL(14,2)), CAST(r.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.Recepcion r LEFT JOIN dbo.Usuario u ON u.id_usuario = r.id_usuario
        WHERE r.fecha >= @d AND r.fecha < @h
        UNION ALL
        SELECT N'Caja y tesorería', N'Turno de caja', CONCAT(N'Turno #', s.id_sesion, N' - ', s.estado),
               CAST(s.apertura AS DATETIME2), CAST(COALESCE(s.saldo_final, s.saldo_inicial) AS DECIMAL(14,2)),
               CAST(s.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.SesionCaja s LEFT JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
        WHERE s.apertura >= @d AND s.apertura < @h
        UNION ALL
        SELECT N'Caja y tesorería', N'Movimiento de caja', CONCAT(mc.tipo, N': ', mc.concepto),
               CAST(mc.fecha AS DATETIME2), CAST(mc.monto AS DECIMAL(14,2)), CAST(mc.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoCaja mc LEFT JOIN dbo.Usuario u ON u.id_usuario = mc.id_usuario_registro
        WHERE mc.fecha >= @d AND mc.fecha < @h
        UNION ALL
        SELECT N'Caja y tesorería', N'Movimiento bancario', CONCAT(mb.tipo, N' - ', COALESCE(mb.referencia, N'sin referencia')),
               CAST(mb.fecha AS DATETIME2), CAST(mb.monto AS DECIMAL(14,2)), CAST(mb.estado AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoBancario mb LEFT JOIN dbo.Usuario u ON u.id_usuario = mb.id_usuario_registro
        WHERE mb.fecha >= @d AND mb.fecha < @h
        UNION ALL
        SELECT N'Inventario', N'Movimiento de inventario', CONCAT(mi.tipo, N' de ', mi.cantidad, N' u. - ', COALESCE(mi.motivo, N'sin motivo')),
               CAST(mi.fecha AS DATETIME2), CAST(NULL AS DECIMAL(14,2)), CAST(N'Registrado' AS NVARCHAR(30)), u.nombre
        FROM dbo.MovimientoInventario mi LEFT JOIN dbo.Usuario u ON u.id_usuario = mi.id_usuario
        WHERE mi.fecha >= @d AND mi.fecha < @h
        UNION ALL
        SELECT N'Compras y gastos', N'Gasto', CONCAT(N'Gasto: ', g.clasificacion), CAST(g.fecha AS DATETIME2),
               CAST(g.importe AS DECIMAL(14,2)), CAST(g.tipo AS NVARCHAR(30)), u.nombre
        FROM dbo.Gasto g LEFT JOIN dbo.Usuario u ON u.id_usuario = g.id_usuario
        WHERE g.fecha >= @d AND g.fecha < @h
    ) y
    ORDER BY y.fecha DESC;
END;
GO

SELECT N'MIGRACIÓN 064 CARGADA - usp_Reporte_UltimosMovimientos' AS resultado;
GO