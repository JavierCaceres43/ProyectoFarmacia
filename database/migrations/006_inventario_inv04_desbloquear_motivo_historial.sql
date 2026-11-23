USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 006: INV-04 - usp_Lote_Desbloquear exige motivo y
-- registra historial (modulo Inventario, accion "Lote desbloqueado").
-- Nuevo parametro opcional @motivo al final. Misma firma salvo eso.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Lote_Desbloquear @id_lote INT, @id_usuario INT, @motivo NVARCHAR(200) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'Solo quien aprueba ajustes puede desbloquear lotes.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)), N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @cantidad INT, @nuevo_estado NVARCHAR(12), @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Lote SET estado = CASE WHEN cantidad = 0 THEN N'Agotado' ELSE N'Disponible' END
        WHERE id_lote = @id_lote AND estado = N'Bloqueado'
          AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE));
        IF @@ROWCOUNT = 0 THROW 50001, N'El lote no está bloqueado o ya venció (si la fecha estaba mal digitada, corríjala con usp_Lote_CorregirVencimiento).', 1;
        SELECT @cantidad = cantidad, @nuevo_estado = estado FROM dbo.Lote WHERE id_lote = @id_lote;
        SET @referencia = LEFT(CONCAT(N'Lote ', @id_lote, N' Bloqueado->', @nuevo_estado, N', ', @cantidad, N' u.: ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Lote desbloqueado', @referencia;
    COMMIT;
END;
GO