USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 028: INV-02 - separacion de funciones en los ajustes.
-- Si quien ejecuta es quien aprueba, solo se permite cuando:
--   1) INVENTARIO_PERMITE_AUTOAPROBACION = 1,
--   2) el usuario pertenece al rol Administradora, y
--   3) el monto del ajuste (cantidad * precio_costo del producto)
--      no supera MONTO_MAX_AUTOAPROBACION_INV.
-- El historial queda marcado con "[autoaprobado]" para que la
-- separacion de funciones sea auditable. Misma firma.
-- No cambia usp_MovimientoInventario_Registrar (INV-01 ya aplicado).
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Inventario_Ajustar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200), @id_usuario INT, @id_aprobador INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTAR') = 0 THROW 50003, N'No tiene permiso para ajustar el inventario.', 1;
    IF @tipo NOT IN (N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'El tipo debe ser AjusteEntrada o AjusteSalida.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Todo ajuste exige un motivo.', 1;
    IF @id_aprobador IS NULL OR dbo.fn_TienePermiso(@id_aprobador, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'El ajuste requiere la aprobación de la Administradora.', 1;

    DECLARE @auto BIT = CASE WHEN @id_usuario = @id_aprobador THEN 1 ELSE 0 END;
    DECLARE @monto DECIMAL(18,4), @referencia NVARCHAR(200);

    IF @auto = 1
    BEGIN
        IF dbo.fn_ParametroInt(N'INVENTARIO_PERMITE_AUTOAPROBACION', 0) <> 1
            THROW 50003, N'La autoaprobación de ajustes no está permitida.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol
                       WHERE u.id_usuario = @id_usuario AND r.nombre = N'Administradora')
            THROW 50003, N'Solo la Administradora puede autoaprobar ajustes.', 1;

        SELECT @monto = CAST(@cantidad AS DECIMAL(18,4)) * COALESCE(p.precio_costo, 0)
        FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto
        WHERE l.id_lote = @id_lote;
        IF @monto IS NULL THROW 50001, N'El lote no existe.', 1;
        IF @monto > dbo.fn_ParametroDec(N'MONTO_MAX_AUTOAPROBACION_INV', 200)
            THROW 50001, N'El monto del ajuste supera el tope de autoaprobación; requiere otra persona que apruebe.', 1;
    END

    SET @referencia = LEFT(CONCAT(CASE WHEN @auto = 1 THEN N'[autoaprobado] ' ELSE N'' END, @motivo), 200);
    BEGIN TRAN;
        EXEC dbo.usp_MovimientoInventario_Registrar @id_lote, @tipo, @cantidad, @motivo, N'Ajuste', NULL, @id_aprobador, @id_usuario;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Ajuste de inventario', @referencia;
    COMMIT;
END;
GO
