USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-08 - Concurrencia en el crédito
   - usp_Venta_Confirmar validaba el limite de credito sin bloquear la
     fila del Cliente: dos confirmaciones simultaneas podian leer el
     mismo limite y ambas pasarlo.
   - Se mueve el BEGIN TRAN antes de la validacion de credito y se toma
     UPDLOCK sobre Cliente; @adeudado se calcula DESPUES del lock para
     ver el saldo ya actualizado por otra sesion.
   - El UPDLOCK se mantiene hasta el COMMIT final (incluido el INSERT en
     CuentaPorCobrar), que es lo que cierra la ventana de carrera.
   - Firma del procedimiento inalterada (AGENTS.md regla 2).
   ===================================================================== */

CREATE OR ALTER PROCEDURE dbo.usp_Venta_Confirmar
    @id_venta INT,
    @id_usuario INT,
    @a_credito BIT = 0,
    @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    DECLARE @total DECIMAL(14,2), @estado NVARCHAR(12), @id_sesion INT, @id_cliente INT, @vendedor INT;
    SELECT @total = total, @estado = estado, @id_sesion = id_sesion, @id_cliente = id_cliente, @vendedor = id_usuario FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'La venta ya fue confirmada o anulada.', 1;
    IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
        THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede confirmarla.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'La caja de esta venta ya está cerrada.', 1;
    DECLARE @cobrado DECIMAL(14,2) = COALESCE((SELECT SUM(monto) FROM dbo.Cobro WHERE id_venta = @id_venta),0), @pendiente DECIMAL(14,2);
    SET @pendiente = @total - @cobrado;
    IF @a_credito = 0 AND @pendiente > 0 THROW 50001, N'La venta no está cobrada por completo. Registre los cobros o marque la venta como crédito.', 1;

    -- PRC-08: la transaccion empieza antes de validar el credito para que
    -- el UPDLOCK sobre Cliente se mantenga hasta el COMMIT final.
    BEGIN TRAN;

    IF @a_credito = 1
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario, N'CREDITO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para vender a crédito.', 1;
        IF @id_cliente IS NULL THROW 50001, N'Una venta a crédito requiere un cliente identificado.', 1;
        IF @pendiente <= 0 THROW 50001, N'No hay saldo pendiente para dejar a crédito.', 1;

        DECLARE @limite_cliente DECIMAL(14,2);
        SELECT @limite_cliente = limite_credito FROM dbo.Cliente WITH (UPDLOCK) WHERE id_cliente = @id_cliente;
        -- La deuda se suma DESPUES del UPDLOCK: asi la segunda confirmacion
        -- ve el CuentaPorCobrar que la primera ya inserto.
        DECLARE @adeudado DECIMAL(14,2) = COALESCE((SELECT SUM(saldo) FROM dbo.CuentaPorCobrar WHERE id_cliente = @id_cliente AND estado <> N'Pagada'),0);
        IF @adeudado + @pendiente > @limite_cliente THROW 50004, N'La venta supera el límite de crédito del cliente.', 1;
    END

    IF EXISTS (SELECT 1 FROM dbo.DetalleVenta d JOIN dbo.Lote l ON l.id_lote = d.id_lote
               WHERE d.id_venta = @id_venta AND (l.estado <> N'Disponible' OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE)))
        THROW 50002, N'Un lote de la venta ya no está disponible. Vuelva a registrar la venta.', 1;
    CREATE TABLE #d(n INT IDENTITY(1,1), id_lote INT, cantidad INT);
    INSERT #d(id_lote,cantidad) SELECT id_lote, cantidad FROM dbo.DetalleVenta WHERE id_venta = @id_venta;
    IF NOT EXISTS (SELECT 1 FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta AND estado = N'Pendiente')
        THROW 50001, N'La venta ya no está pendiente (su reserva pudo haber vencido).', 1;
    DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #d), @lote INT, @cant INT;
    WHILE @i <= @max
    BEGIN
        SELECT @lote = id_lote, @cant = cantidad FROM #d WHERE n = @i;
        EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Salida', @cant, N'Venta', N'Venta', @id_venta, NULL, @id_usuario, 1;
        SET @i += 1;
    END
    UPDATE dbo.Venta SET estado = N'Confirmada', condicion = CASE WHEN @a_credito = 1 THEN N'Credito' ELSE N'Contado' END WHERE id_venta = @id_venta;
    IF @a_credito = 1
        INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento)
        VALUES (@id_cliente,@id_venta,@pendiente,@pendiente,DATEADD(DAY, COALESCE(@dias_credito, dbo.fn_ParametroInt(N'DIAS_CREDITO_DEFECTO',30)), CAST(SYSDATETIME() AS DATE)));
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta confirmada', @id_venta;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'Venta', @id_venta, @id_usuario;
    SELECT @id_venta AS id_venta, @total AS total, @cobrado AS cobrado, CASE WHEN @a_credito = 1 THEN @pendiente ELSE 0 END AS a_credito;
END;
GO
