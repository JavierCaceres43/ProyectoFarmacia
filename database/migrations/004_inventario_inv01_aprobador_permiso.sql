USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 004: INV-01 - El auxiliar exige permiso de aprobacion
-- En usp_MovimientoInventario_Registrar, para AjusteEntrada/AjusteSalida,
-- ademas de exigir @aprobado_por no nulo, se exige
-- dbo.fn_TienePermiso(@aprobado_por, N'INVENTARIO_AJUSTE_APROBAR') = 1.
-- Un id inexistente o deshabilitado tambien falla con 50003.
-- Misma firma. No se implementa autoaprobacion (INV-02) ni guardia
-- @@NESTLEVEL (TRV-02). Entrada/Salida y ventas/anulacion/devolucion
-- siguen sin aprobar.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoInventario_Registrar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200),
    @tipo_origen NVARCHAR(20) = NULL, @id_origen INT = NULL, @aprobado_por INT = NULL, @id_usuario INT, @desde_reserva BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @actual INT, @reservada INT, @estado NVARCHAR(12), @vence DATE, @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT @actual = cantidad, @reservada = cantidad_reservada, @estado = estado, @vence = fecha_vencimiento
    FROM dbo.Lote WITH (UPDLOCK, HOLDLOCK) WHERE id_lote = @id_lote;
    IF @actual IS NULL THROW 50001, N'El lote no existe.', 1;
    IF @tipo NOT IN (N'Entrada',N'Salida',N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'Tipo de movimiento inválido.', 1;
    IF @cantidad IS NULL OR @cantidad <= 0 THROW 50001, N'La cantidad debe ser mayor que cero.', 1;
    IF @tipo IN (N'AjusteEntrada',N'AjusteSalida') AND @aprobado_por IS NULL THROW 50003, N'Todo ajuste de inventario requiere aprobación.', 1;
    IF @tipo IN (N'AjusteEntrada',N'AjusteSalida') AND dbo.fn_TienePermiso(@aprobado_por, N'INVENTARIO_AJUSTE_APROBAR') = 0
        THROW 50003, N'El aprobador del ajuste no existe o no tiene permiso para aprobar ajustes de inventario (INVENTARIO_AJUSTE_APROBAR).', 1;
    IF @desde_reserva = 1 AND (@tipo <> N'Salida' OR @tipo_origen IS NULL OR @tipo_origen <> N'Venta')
        THROW 50001, N'Solo la salida de una venta puede consumir una reserva.', 1;

    -- un lote con la fecha vencida es Vencido, lo haya marcado ya el proceso programado o no
    IF @vence IS NOT NULL AND @vence < @hoy AND @estado <> N'Vencido'
    BEGIN
        UPDATE dbo.Lote SET estado = N'Vencido' WHERE id_lote = @id_lote;
        SET @estado = N'Vencido';
    END
    -- entradas que solo deshacen una venta: anulación de venta o devolución de un cliente
    DECLARE @es_reversion BIT = CASE WHEN @tipo_origen IN (N'Venta',N'DevVenta') THEN 1 ELSE 0 END;

    IF @tipo IN (N'Salida',N'AjusteSalida')
    BEGIN
        IF @estado = N'Agotado' THROW 50002, N'El lote está agotado: no tiene unidades para esta salida.', 1;
        IF @tipo = N'Salida' AND @tipo_origen = N'Venta'
        BEGIN
            IF @estado = N'Bloqueado' THROW 50002, N'El lote está bloqueado y no se puede vender.', 1;
            IF @estado = N'Vencido' THROW 50002, N'El lote está vencido y no se puede vender.', 1;
        END
        IF @desde_reserva = 1
        BEGIN
            IF @cantidad > @reservada THROW 50002, N'La venta no tiene reservadas tantas unidades en este lote.', 1;
        END
        ELSE
        BEGIN
            IF @cantidad > @actual THROW 50002, N'Stock insuficiente en el lote.', 1;
            IF @cantidad > @actual - @reservada THROW 50002, N'Stock insuficiente: parte del lote está reservada por ventas pendientes.', 1;
        END
        UPDATE dbo.Lote SET cantidad = cantidad - @cantidad,
               cantidad_reservada = cantidad_reservada - CASE WHEN @desde_reserva = 1 THEN @cantidad ELSE 0 END,
               estado = CASE WHEN cantidad - @cantidad = 0 AND estado = N'Disponible' THEN N'Agotado' ELSE estado END
        WHERE id_lote = @id_lote;
    END
    ELSE
    BEGIN
        IF @tipo = N'Entrada' AND @estado = N'Bloqueado' AND @es_reversion = 0
            THROW 50002, N'El lote está bloqueado: solo admite la reversión de una venta o una devolución de cliente. Use otro número de lote o desbloquéelo.', 1;
        IF @tipo = N'Entrada' AND @estado = N'Vencido' AND @es_reversion = 0
            THROW 50002, N'El lote está vencido: una entrada ordinaria no lo puede volver a dejar disponible. Corrija su fecha con una acción autorizada o use otro lote.', 1;
        UPDATE dbo.Lote SET cantidad = cantidad + @cantidad,
               estado = CASE WHEN estado = N'Agotado' THEN N'Disponible' ELSE estado END   -- Bloqueado y Vencido conservan su estado
        WHERE id_lote = @id_lote;
    END
    INSERT dbo.MovimientoInventario(id_lote,tipo,cantidad,motivo,tipo_origen,id_origen,aprobado_por,id_usuario)
    VALUES (@id_lote,@tipo,@cantidad,@motivo,@tipo_origen,@id_origen,@aprobado_por,@id_usuario);
END;
GO