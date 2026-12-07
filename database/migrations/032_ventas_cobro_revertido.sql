USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* VTA-01: conservar el cobro revertido antes de borrarlo.
   No cambia la firma de usp_Cobro_Revertir. Se agrega id_cobro al
   tercer recordset del comprobante para que la UI pueda revertir. */
CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Revertir
    @id_cobro INT, @motivo NVARCHAR(200), @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @id_venta INT, @monto DECIMAL(14,2), @ref NVARCHAR(60), @posterior BIT,
            @medio NVARCHAR(50), @id_medio INT, @fecha_cobro DATETIME2(0),
            @estado NVARCHAR(12), @vendedor INT;
    SELECT @id_venta = c.id_venta, @monto = c.monto, @ref = c.referencia,
           @posterior = c.posterior, @medio = m.nombre, @id_medio = c.id_medio,
           @fecha_cobro = c.fecha
    FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.id_cobro = @id_cobro;
    IF @id_venta IS NULL THROW 50001, N'El cobro no existe.', 1;
    IF @posterior = 1 THROW 50001, N'Solo se revierten cobros de ventas pendientes; un cobro de crédito ya contabilizado se corrige con un ajuste.', 1;
    BEGIN TRAN;
        SELECT @estado = estado, @vendedor = id_usuario FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
        IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden revertir cobros de ventas pendientes.', 1;
        IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1)
           AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
            THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede revertir sus cobros.', 1;
        INSERT dbo.CobroRevertido(id_cobro, id_venta, id_medio, monto, referencia, fecha_cobro, fecha_reversion, motivo, id_usuario)
        VALUES (@id_cobro, @id_venta, @id_medio, @monto, @ref, @fecha_cobro, SYSDATETIME(), @motivo, @id_usuario);
        DELETE dbo.Cobro WHERE id_cobro = @id_cobro;
        DECLARE @ref_hist NVARCHAR(200) = LEFT(CONCAT(N'Venta ', @id_venta, N': ', @medio, N' ', @monto, N' ref ', COALESCE(@ref,N'-'), N' - ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Cobro revertido en venta pendiente', @ref_hist;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Venta_ObtenerComprobante @id_venta INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para ver comprobantes.', 1;
    SELECT v.id_venta, v.fecha, v.estado, v.condicion, v.total, v.descuento_total, u.nombre AS atendido_por, c.nombre AS cliente, c.documento
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente WHERE v.id_venta = @id_venta;
    SELECT p.nombre, p.presentacion, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_venta ORDER BY d.id_detalle;
    SELECT c.id_cobro, m.nombre AS medio, c.monto, c.referencia
    FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_venta = @id_venta ORDER BY c.id_cobro;
END;
GO