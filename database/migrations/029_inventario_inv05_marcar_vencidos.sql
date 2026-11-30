USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 029: INV-05 - usp_Lote_MarcarVencidos deja rastro y
-- libera reservas atrapadas.
--   * marca Vencido los lotes con fecha pasada;
--   * pone cantidad_reservada = 0 en esos lotes;
--   * anula ventas Pendiente afectadas SIN cobros;
--   * las que SÍ tienen cobros solo se avisan en el historial;
--   * registra una fila de historial por lote, una por venta
--     anulada/avisada y una fila resumen del proceso.
-- Nuevo parametro opcional @id_usuario al final (usuario del sistema).
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Lote_MarcarVencidos @id_usuario INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE);

    CREATE TABLE #vencidos(
        id_lote INT PRIMARY KEY,
        numero_lote NVARCHAR(50),
        cantidad INT,
        reservas INT,
        estado_anterior NVARCHAR(12)
    );
    CREATE TABLE #anuladas(id_venta INT PRIMARY KEY);
    CREATE TABLE #avisadas(id_venta INT PRIMARY KEY);

    BEGIN TRAN;
        INSERT #vencidos(id_lote, numero_lote, cantidad, reservas, estado_anterior)
        SELECT id_lote, numero_lote, cantidad, cantidad_reservada, estado
        FROM dbo.Lote WITH (UPDLOCK, HOLDLOCK)
        WHERE fecha_vencimiento < @hoy AND estado IN (N'Disponible',N'Bloqueado') AND cantidad > 0;

        UPDATE l
        SET estado = N'Vencido', cantidad_reservada = 0
        FROM dbo.Lote l JOIN #vencidos v ON v.id_lote = l.id_lote;

        INSERT #anuladas(id_venta)
        SELECT DISTINCT v.id_venta
        FROM dbo.Venta v
        JOIN dbo.DetalleVenta d ON d.id_venta = v.id_venta
        JOIN #vencidos x ON x.id_lote = d.id_lote
        WHERE v.estado = N'Pendiente'
          AND NOT EXISTS (SELECT 1 FROM dbo.Cobro c WHERE c.id_venta = v.id_venta);

        INSERT #avisadas(id_venta)
        SELECT DISTINCT v.id_venta
        FROM dbo.Venta v
        JOIN dbo.DetalleVenta d ON d.id_venta = v.id_venta
        JOIN #vencidos x ON x.id_lote = d.id_lote
        WHERE v.estado = N'Pendiente'
          AND EXISTS (SELECT 1 FROM dbo.Cobro c WHERE c.id_venta = v.id_venta);

        UPDATE v
        SET estado = N'Anulada', motivo_anulacion = N'Lote vencido: la venta no tenía cobros.'
        FROM dbo.Venta v JOIN #anuladas a ON a.id_venta = v.id_venta;

        INSERT dbo.HistorialActividad(modulo, accion, referencia, id_usuario)
        SELECT N'Inventario', N'Lote marcado vencido',
               LEFT(CONCAT(N'Lote ', id_lote, N' (', numero_lote, N') ', cantidad,
                           N' u., estado ', estado_anterior, N'->Vencido, reservas liberadas ', reservas), 200),
               @id_usuario
        FROM #vencidos;

        INSERT dbo.HistorialActividad(modulo, accion, referencia, id_usuario)
        SELECT N'Ventas', N'Venta anulada por lote vencido', CAST(id_venta AS NVARCHAR(20)), @id_usuario
        FROM #anuladas;

        INSERT dbo.HistorialActividad(modulo, accion, referencia, id_usuario)
        SELECT N'Inventario', N'Venta pendiente con cobros sobre lote vencido',
               CAST(id_venta AS NVARCHAR(20)), @id_usuario
        FROM #avisadas;

        INSERT dbo.HistorialActividad(modulo, accion, referencia, id_usuario)
        VALUES (N'Inventario', N'Proceso lotes vencidos',
                LEFT(CONCAT((SELECT COUNT(*) FROM #vencidos), N' lotes marcados, ',
                            (SELECT COUNT(*) FROM #anuladas), N' ventas anuladas, ',
                            (SELECT COUNT(*) FROM #avisadas), N' ventas con cobros avisadas'), 200),
                @id_usuario);
    COMMIT;

    SELECT (SELECT COUNT(*) FROM #vencidos) AS lotes_marcados,
           (SELECT COUNT(*) FROM #anuladas) AS ventas_anuladas,
           (SELECT COUNT(*) FROM #avisadas) AS ventas_con_cobros;
END;
GO
