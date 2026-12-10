USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* CON-05 / REP-03: balance de comprobación con totales, cuadre y opciones. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_BalanceComprobacion
    @desde DATE,
    @hasta DATE,
    @id_usuario INT,
    @acumulado BIT = 0,
    @incluir_sin_movimiento BIT = 0
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;

    ;WITH cuentas AS (
        SELECT c.codigo, c.nombre, c.tipo,
               COALESCE(mov.total_debe,0) AS total_debe,
               COALESCE(mov.total_haber,0) AS total_haber,
               CASE WHEN COALESCE(mov.total_debe,0) >= COALESCE(mov.total_haber,0)
                    THEN COALESCE(mov.total_debe,0) - COALESCE(mov.total_haber,0)
                    ELSE 0 END AS saldo_deudor,
               CASE WHEN COALESCE(mov.total_haber,0) > COALESCE(mov.total_debe,0)
                    THEN COALESCE(mov.total_haber,0) - COALESCE(mov.total_debe,0)
                    ELSE 0 END AS saldo_acreedor
        FROM dbo.CuentaContable c
        OUTER APPLY (
            SELECT SUM(d.debe) AS total_debe, SUM(d.haber) AS total_haber
            FROM dbo.DetalleAsiento d
            JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento
            WHERE d.id_cuenta = c.id_cuenta
              AND a.fecha <= @hasta
              AND (@acumulado = 1 OR a.fecha >= @desde)
        ) mov
        WHERE @incluir_sin_movimiento = 1 OR mov.total_debe IS NOT NULL
    ), base AS (
        SELECT CAST(0 AS INT) AS orden,
               codigo, nombre, tipo, total_debe, total_haber, saldo_deudor, saldo_acreedor,
               CAST(NULL AS BIT) AS cuadra
        FROM cuentas
        UNION ALL
        SELECT CAST(1 AS INT) AS orden,
               N'TOTAL' AS codigo, N'Total general' AS nombre, NULL AS tipo,
               COALESCE(SUM(total_debe),0) AS total_debe,
               COALESCE(SUM(total_haber),0) AS total_haber,
               COALESCE(SUM(saldo_deudor),0) AS saldo_deudor,
               COALESCE(SUM(saldo_acreedor),0) AS saldo_acreedor,
               CASE WHEN COALESCE(SUM(total_debe),0) = COALESCE(SUM(total_haber),0)
                    THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS cuadra
        FROM cuentas
    )
    SELECT codigo, nombre, tipo, total_debe, total_haber, saldo_deudor, saldo_acreedor, cuadra
    FROM base
    ORDER BY orden, codigo;
END;
GO
