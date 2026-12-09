USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: gastos por periodo. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_GastosPeriodo
    @desde DATE,
    @hasta DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    SELECT clasificacion, tipo,
           COUNT(*) AS gastos,
           SUM(importe) AS total
    FROM dbo.Gasto
    WHERE fecha BETWEEN @desde AND @hasta
    GROUP BY clasificacion, tipo
    ORDER BY total DESC;
END;
GO
