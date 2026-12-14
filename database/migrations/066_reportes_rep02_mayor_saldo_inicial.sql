USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-02: el libro mayor parte del saldo anterior a @desde. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Mayor @id_cuenta INT, @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    DECLARE @nat NVARCHAR(10) = (SELECT naturaleza FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta);
    IF @nat IS NULL THROW 50001, N'La cuenta no existe.', 1;

    DECLARE @saldo_inicial DECIMAL(14,2) = (
        SELECT COALESCE(SUM(CASE WHEN @nat = N'Deudora' THEN d.debe - d.haber ELSE d.haber - d.debe END),0)
        FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento
        WHERE d.id_cuenta = @id_cuenta AND a.fecha < @desde);

    ;WITH mov AS (
        SELECT a.fecha, a.id_asiento, a.glosa, d.debe, d.haber, d.id_detalle,
               @saldo_inicial + SUM(CASE WHEN @nat = N'Deudora' THEN d.debe - d.haber ELSE d.haber - d.debe END)
                 OVER (ORDER BY a.fecha, a.id_asiento, d.id_detalle ROWS UNBOUNDED PRECEDING) AS saldo
        FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento
        WHERE d.id_cuenta = @id_cuenta AND a.fecha BETWEEN @desde AND @hasta
    )
    SELECT fecha, id_asiento, glosa, debe, haber, saldo
    FROM (
        SELECT CAST(0 AS INT) AS orden, @desde AS fecha, CAST(NULL AS INT) AS id_asiento,
               CAST(N'Saldo anterior' AS NVARCHAR(200)) AS glosa,
               CAST(NULL AS DECIMAL(14,2)) AS debe, CAST(NULL AS DECIMAL(14,2)) AS haber,
               CAST(@saldo_inicial AS DECIMAL(38,2)) AS saldo
        WHERE @saldo_inicial <> 0
        UNION ALL
        SELECT CAST(1 AS INT), fecha, id_asiento, glosa, debe, haber, saldo FROM mov
    ) x
    ORDER BY orden, fecha, id_asiento;
END;
GO
