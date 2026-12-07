USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: antigüedad de saldos por cobrar. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_AntiguedadCobrar
    @id_usuario INT,
    @fecha_corte DATE = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    SET @fecha_corte = COALESCE(@fecha_corte, CAST(SYSDATETIME() AS DATE));

    ;WITH pendientes AS (
        SELECT cp.id_cliente, cl.nombre AS cliente, cp.saldo, cp.vencimiento
        FROM dbo.CuentaPorCobrar cp
        JOIN dbo.Cliente cl ON cl.id_cliente = cp.id_cliente
        WHERE cp.saldo > 0 AND cp.estado <> N'Pagada'
    ), clasificados AS (
        SELECT id_cliente, cliente, saldo, vencimiento,
               CASE
                   WHEN vencimiento >= @fecha_corte THEN N'corriente'
                   WHEN DATEDIFF(DAY,vencimiento,@fecha_corte) BETWEEN 1 AND 30 THEN N'd1_30'
                   WHEN DATEDIFF(DAY,vencimiento,@fecha_corte) BETWEEN 31 AND 60 THEN N'd31_60'
                   WHEN DATEDIFF(DAY,vencimiento,@fecha_corte) BETWEEN 61 AND 90 THEN N'd61_90'
                   ELSE N'd91_mas'
               END AS tramo
        FROM pendientes
    )
    SELECT id_cliente,
           cliente,
           COUNT(*) AS documentos,
           SUM(CASE WHEN tramo = N'corriente' THEN saldo ELSE 0 END) AS corriente,
           SUM(CASE WHEN tramo = N'd1_30' THEN saldo ELSE 0 END) AS d1_30,
           SUM(CASE WHEN tramo = N'd31_60' THEN saldo ELSE 0 END) AS d31_60,
           SUM(CASE WHEN tramo = N'd61_90' THEN saldo ELSE 0 END) AS d61_90,
           SUM(CASE WHEN tramo = N'd91_mas' THEN saldo ELSE 0 END) AS d91_mas,
           SUM(CASE WHEN tramo <> N'corriente' THEN saldo ELSE 0 END) AS vencido,
           SUM(saldo) AS total,
           MIN(vencimiento) AS vencimiento_mas_antiguo
    FROM clasificados
    GROUP BY id_cliente, cliente
    ORDER BY vencido DESC, total DESC;
END;
GO
