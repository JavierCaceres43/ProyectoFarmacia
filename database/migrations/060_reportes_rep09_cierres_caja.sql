USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* REP-09: cierres de caja y diferencias por sesión. */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_CierresCaja
    @desde DATE,
    @hasta DATE,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0
        THROW 50003, N'No tiene permiso para ver reportes.', 1;

    SELECT s.id_sesion,
           caja.nombre AS caja,
           usuario.nombre AS usuario,
           s.apertura,
           s.cierre,
           s.estado,
           s.saldo_inicial,
           s.saldo_final,
           s.diferencia
    FROM dbo.SesionCaja s
    JOIN dbo.Caja caja ON caja.id_caja = s.id_caja
    JOIN dbo.Usuario usuario ON usuario.id_usuario = s.id_usuario
    WHERE s.apertura >= @desde AND s.apertura < DATEADD(DAY,1,@hasta)
    ORDER BY s.apertura DESC;
END;
GO
