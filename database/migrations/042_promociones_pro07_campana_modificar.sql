USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 042: PRO-07 - No se puede editar una campana.
--
-- Faltaba forma de corregir o ampliar una campana registrada:
-- solo existian Registrar, Activar y Finalizar. Se agrega
-- usp_Campana_Modificar con estas reglas:
--   * Solo campanas Pendiente o Vigente; una campana
--     Finalizada o Desactivada no se puede modificar.
--   * Una campana Vigente solo puede ampliar su fecha de fin:
--     nombre, tipo y fecha de inicio no se pueden cambiar y la
--     fecha de fin no se puede reducir.
--   * Se validan nombre y tipo obligatorios, fechas obligatorias y
--     fecha_fin >= fecha_inicio.
--   * Todo cambio queda en el historial con el valor anterior y
--     el nuevo (accion 'Campaña modificada', modulo Promociones).
-- Firma solicitada por el hallazgo:
--   @id_campana, @nombre, @tipo, @fecha_inicio, @fecha_fin, @id_usuario
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Campana_Modificar
    @id_campana INT, @nombre NVARCHAR(100), @tipo NVARCHAR(40),
    @fecha_inicio DATE, @fecha_fin DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar promociones.', 1;

    DECLARE @estado NVARCHAR(12), @nombre_anterior NVARCHAR(100), @tipo_anterior NVARCHAR(40),
            @inicio_anterior DATE, @fin_anterior DATE, @referencia NVARCHAR(200);

    SELECT @estado = estado, @nombre_anterior = nombre, @tipo_anterior = tipo,
           @inicio_anterior = fecha_inicio, @fin_anterior = fecha_fin
    FROM dbo.Campana
    WHERE id_campana = @id_campana;

    IF @estado IS NULL THROW 50001, N'La campaña no existe.', 1;
    IF @estado NOT IN (N'Pendiente', N'Vigente')
        THROW 50001, N'La campaña ya terminó o fue desactivada; no se puede modificar.', 1;

    IF @nombre IS NULL OR LTRIM(RTRIM(@nombre)) = N''
        THROW 50001, N'El nombre de la campaña es obligatorio.', 1;
    IF @tipo IS NULL OR LTRIM(RTRIM(@tipo)) = N''
        THROW 50001, N'El tipo de campaña es obligatorio.', 1;
    IF @fecha_inicio IS NULL OR @fecha_fin IS NULL
        THROW 50001, N'Las fechas de inicio y fin son obligatorias.', 1;
    IF @fecha_fin < @fecha_inicio
        THROW 50001, N'La fecha de fin no puede ser anterior a la de inicio.', 1;

    SET @nombre = LTRIM(RTRIM(@nombre));
    SET @tipo = LTRIM(RTRIM(@tipo));

    -- PRO-07: una campaña ya vigente solo puede ampliar su fecha de fin.
    IF @estado = N'Vigente'
    BEGIN
        IF @nombre <> @nombre_anterior OR @tipo <> @tipo_anterior OR @fecha_inicio <> @inicio_anterior
            THROW 50001, N'A una campaña vigente solo se le puede ampliar la fecha de fin.', 1;
        IF @fecha_fin < @fin_anterior
            THROW 50001, N'La fecha de fin de una campaña vigente no se puede reducir.', 1;
    END;

    BEGIN TRAN;
        UPDATE dbo.Campana
        SET nombre = @nombre, tipo = @tipo, fecha_inicio = @fecha_inicio, fecha_fin = @fecha_fin
        WHERE id_campana = @id_campana;
        IF @@ROWCOUNT = 0 THROW 50001, N'La campaña no existe.', 1;

        SET @referencia = LEFT(CONCAT(
            N'Campaña ', @id_campana, N': ',
            @nombre_anterior, N', ', @tipo_anterior, N', ',
            CONVERT(NVARCHAR(10), @inicio_anterior, 23), N' a ', CONVERT(NVARCHAR(10), @fin_anterior, 23),
            N' -> ',
            @nombre, N', ', @tipo, N', ',
            CONVERT(NVARCHAR(10), @fecha_inicio, 23), N' a ', CONVERT(NVARCHAR(10), @fecha_fin, 23)), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña modificada', @referencia;
    COMMIT;
END;
GO
