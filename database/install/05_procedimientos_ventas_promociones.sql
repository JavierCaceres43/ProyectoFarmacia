/* =====================================================================
   FARMACIA MAMAN - Script 05: Ventas (CU-28..36) y Promociones (CU-37..46)
   Flujo de venta: usp_Venta_Registrar -> usp_Cobro_Registrar (una o más veces) -> usp_Venta_Confirmar
   Detalle de venta (JSON): N'[{"id_producto":1,"cantidad":2,"descuento_manual":0}]'
   descuento_manual es el importe total de descuento de esa línea (no por unidad).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Mejor promoción vigente para un producto (descuento por unidad) ---------- */
CREATE OR ALTER FUNCTION dbo.fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))
RETURNS TABLE AS
RETURN
    SELECT TOP (1) pr.id_promocion,
           CAST(CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN ROUND(@precio * pr.valor / 100.0, 2)
                     WHEN pr.valor > @precio THEN @precio ELSE pr.valor END AS DECIMAL(12,2)) AS descuento_unitario
    FROM dbo.Promocion pr
    JOIN dbo.Campana c ON c.id_campana = pr.id_campana
    JOIN dbo.ProductoPromocion pp ON pp.id_promocion = pr.id_promocion AND pp.id_producto = @id_producto AND pp.excluido = 0
    WHERE pr.estado = N'Activa' AND c.estado = N'Vigente'
      AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
    ORDER BY CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN @precio * pr.valor / 100.0 WHEN pr.valor > @precio THEN @precio ELSE pr.valor END DESC;
GO

/* ================= VENTAS ================= */
-- CU-28 / 29 / 30: registra la venta en estado Pendiente. Asigna lotes por FEFO y aplica promociones automáticamente.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Registrar
    @id_usuario INT, @id_sesion INT, @id_cliente INT = NULL, @detalle NVARCHAR(MAX), @id_autoriza_descuento INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar ventas.', 1;
    EXEC dbo.usp_Venta_LiberarReservasVencidas @devolver = 0;   -- las reservas olvidadas no deben dejar sin stock a otras ventas
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta')
        THROW 50001, N'Debe tener una caja abierta para registrar ventas.', 1;
    IF @id_cliente IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente AND estado = N'Habilitado') THROW 50001, N'El cliente no existe o está deshabilitado.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #raw(id_producto INT, cantidad INT, desc_manual DECIMAL(12,2));
    INSERT #raw SELECT id_producto, cantidad, COALESCE(descuento_manual,0)
    FROM OPENJSON(@detalle) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad', descuento_manual DECIMAL(12,2) '$.descuento_manual');
    IF NOT EXISTS (SELECT 1 FROM #raw) THROW 50001, N'La venta debe tener al menos un producto.', 1;
    IF EXISTS (SELECT 1 FROM #raw WHERE id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR desc_manual < 0) THROW 50001, N'Hay líneas con producto, cantidad o descuento inválidos.', 1;
    CREATE TABLE #req(id_producto INT PRIMARY KEY, cantidad INT, desc_manual DECIMAL(12,2));
    INSERT #req SELECT id_producto, SUM(cantidad), SUM(desc_manual) FROM #raw GROUP BY id_producto;
    IF EXISTS (SELECT 1 FROM #req r LEFT JOIN dbo.Producto p ON p.id_producto = r.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;

    -- Desde aquí hasta el COMMIT todo es una sola transacción: se bloquean los lotes, se asignan por FEFO y se reservan las unidades,
    -- de modo que dos ventas pendientes nunca puedan apartar las mismas existencias.
    BEGIN TRAN;
    -- asignación de lotes por FEFO (primero el que vence antes; los sin vencimiento al final) sobre lo libre = cantidad - reservas
    CREATE TABLE #pz(n INT IDENTITY(1,1), id_producto INT, id_lote INT, cantidad INT,
                     precio DECIMAL(12,2) NULL, id_promocion INT NULL, desc_promo DECIMAL(12,2) NOT NULL DEFAULT 0, desc_manual DECIMAL(12,2) NOT NULL DEFAULT 0);
    ;WITH lotes AS (
        SELECT l.id_lote, l.id_producto, l.cantidad - l.cantidad_reservada AS cantidad, r.cantidad AS req,
               SUM(l.cantidad - l.cantidad_reservada) OVER (PARTITION BY l.id_producto
                    ORDER BY CASE WHEN l.fecha_vencimiento IS NULL THEN 1 ELSE 0 END, l.fecha_vencimiento, l.id_lote ROWS UNBOUNDED PRECEDING) AS acum
        FROM dbo.Lote l WITH (UPDLOCK, HOLDLOCK) JOIN #req r ON r.id_producto = l.id_producto
        WHERE l.estado = N'Disponible' AND l.cantidad - l.cantidad_reservada > 0 AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)))
    INSERT #pz(id_producto,id_lote,cantidad)
    SELECT id_producto, id_lote, CASE WHEN acum >= req THEN req - (acum - cantidad) ELSE cantidad END
    FROM lotes WHERE acum - cantidad < req ORDER BY id_producto, acum;

    IF EXISTS (SELECT 1 FROM #req r WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0))
    BEGIN
        DECLARE @pf INT = (SELECT TOP 1 r.id_producto FROM #req r
                           WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0) ORDER BY r.id_producto);
        DECLARE @faltante NVARCHAR(200) = (SELECT nombre FROM dbo.Producto WHERE id_producto = @pf);
        DECLARE @fisico INT = COALESCE((SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @pf AND estado = N'Disponible'
                                        AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0);
        DECLARE @msg NVARCHAR(300) = N'Stock insuficiente para: ' + @faltante + CASE WHEN @fisico >= (SELECT cantidad FROM #req WHERE id_producto = @pf)
                THEN N'. Hay unidades reservadas por otras ventas pendientes.' ELSE N'.' END;
        THROW 50002, @msg, 1;
    END

    -- precios y promociones
    UPDATE z SET precio = p.precio_venta, id_promocion = pv.id_promocion, desc_promo = COALESCE(pv.descuento_unitario,0) * z.cantidad
    FROM #pz z JOIN dbo.Producto p ON p.id_producto = z.id_producto
    OUTER APPLY dbo.fn_PromocionVigente(p.id_producto, p.precio_venta) pv;
    -- descuento manual repartido proporcionalmente entre los lotes de la línea; el redondeo se ajusta en la primera pieza
    UPDATE z SET desc_manual = ROUND(r.desc_manual * z.cantidad / r.cantidad, 2) FROM #pz z JOIN #req r ON r.id_producto = z.id_producto;
    UPDATE z SET desc_manual = z.desc_manual + (r.desc_manual - s.tot)
    FROM #pz z JOIN #req r ON r.id_producto = z.id_producto
    JOIN (SELECT id_producto, SUM(desc_manual) AS tot, MIN(n) AS nmin FROM #pz GROUP BY id_producto) s ON s.id_producto = z.id_producto AND s.nmin = z.n;

    -- reglas de descuento manual
    IF EXISTS (SELECT 1 FROM #pz WHERE desc_promo + desc_manual > cantidad * precio) THROW 50001, N'El descuento de una línea supera su importe.', 1;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_MANUAL_MAX_PORC',10);
    IF EXISTS (SELECT 1 FROM (SELECT id_producto, SUM(desc_manual) AS dm, SUM(desc_promo) AS dp, SUM(cantidad * precio) AS bruto FROM #pz GROUP BY id_producto) x
               WHERE x.dm > 0 AND (x.dm > x.bruto * @maxpct / 100.0 OR x.dp > 0))
       AND dbo.fn_TienePermiso(COALESCE(@id_autoriza_descuento, @id_usuario), N'DESCUENTO_MANUAL') = 0
        THROW 50003, N'El descuento manual excede el límite o se combina con una promoción: requiere autorización.', 1;

    DECLARE @id INT;
        INSERT dbo.Venta(id_usuario,id_sesion,id_cliente) VALUES (@id_usuario,@id_sesion,@id_cliente);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,id_promocion)
        SELECT @id, id_producto, id_lote, cantidad, precio, desc_promo, desc_manual, id_promocion FROM #pz ORDER BY n;
        -- reserva: las unidades de cada lote quedan apartadas para esta venta hasta confirmarla, cancelarla o vencer la reserva
        UPDATE l SET cantidad_reservada = l.cantidad_reservada + x.q
        FROM dbo.Lote l JOIN (SELECT id_lote, SUM(cantidad) AS q FROM #pz GROUP BY id_lote) x ON x.id_lote = l.id_lote;
        UPDATE dbo.Venta SET total = (SELECT SUM(subtotal) FROM dbo.DetalleVenta WHERE id_venta = @id),
                             descuento_total = (SELECT SUM(descuento_promo + descuento_manual) FROM dbo.DetalleVenta WHERE id_venta = @id)
        WHERE id_venta = @id;
    COMMIT;
    SELECT v.id_venta, v.total, v.descuento_total, v.estado FROM dbo.Venta v WHERE v.id_venta = @id;
    SELECT d.id_detalle, p.nombre AS producto, l.numero_lote, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto JOIN dbo.Lote l ON l.id_lote = d.id_lote WHERE d.id_venta = @id;
END;
GO
-- CU-31
CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Registrar
    @id_venta INT, @id_medio INT, @monto DECIMAL(14,2), @referencia NVARCHAR(60) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar cobros.', 1;
    DECLARE @total DECIMAL(14,2), @estado NVARCHAR(12), @id_sesion INT;
    BEGIN TRAN;   -- el bloqueo de la venta se mantiene hasta insertar el cobro: una reserva vencida no puede anularla en medio
    SELECT @total = total, @estado = estado, @id_sesion = id_sesion FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden registrar cobros en ventas pendientes.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    DECLARE @cobrado DECIMAL(14,2) = COALESCE((SELECT SUM(monto) FROM dbo.Cobro WHERE id_venta = @id_venta),0);
    IF @cobrado + @monto > @total THROW 50001, N'El cobro supera el total de la venta.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    IF @tipo = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta')
        THROW 50001, N'El cobro en efectivo requiere una caja abierta.', 1;
    INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia) VALUES (@id_venta,@id_medio,CASE WHEN @tipo = N'Efectivo' THEN @id_sesion END,@monto,@referencia);
    COMMIT;
    SELECT SCOPE_IDENTITY() AS id_cobro, @cobrado + @monto AS cobrado, @total - @cobrado - @monto AS pendiente;
END;
GO
-- CU-28/31/32: confirma la venta, descuenta stock y, si es a crédito, genera la cuenta por cobrar por el saldo no cobrado
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Confirmar @id_venta INT, @id_usuario INT, @a_credito BIT = 0, @dias_credito INT = NULL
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
    IF @a_credito = 1
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario, N'CREDITO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para vender a crédito.', 1;
        IF @id_cliente IS NULL THROW 50001, N'Una venta a crédito requiere un cliente identificado.', 1;
        IF @pendiente <= 0 THROW 50001, N'No hay saldo pendiente para dejar a crédito.', 1;
        DECLARE @adeudado DECIMAL(14,2) = COALESCE((SELECT SUM(saldo) FROM dbo.CuentaPorCobrar WHERE id_cliente = @id_cliente AND estado <> N'Pagada'),0);
        IF @adeudado + @pendiente > (SELECT limite_credito FROM dbo.Cliente WHERE id_cliente = @id_cliente) THROW 50004, N'La venta supera el límite de crédito del cliente.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.DetalleVenta d JOIN dbo.Lote l ON l.id_lote = d.id_lote
               WHERE d.id_venta = @id_venta AND (l.estado <> N'Disponible' OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE)))
        THROW 50002, N'Un lote de la venta ya no está disponible. Vuelva a registrar la venta.', 1;
    CREATE TABLE #d(n INT IDENTITY(1,1), id_lote INT, cantidad INT);
    INSERT #d(id_lote,cantidad) SELECT id_lote, cantidad FROM dbo.DetalleVenta WHERE id_venta = @id_venta;
    BEGIN TRAN;
        IF NOT EXISTS (SELECT 1 FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta AND estado = N'Pendiente')
            THROW 50001, N'La venta ya no está pendiente (su reserva pudo haber vencido).', 1;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #d), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #d WHERE n = @i;
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Salida', @cant, N'Venta', N'Venta', @id_venta, NULL, @id_usuario, 1;   -- consume las unidades reservadas
            SET @i += 1;
        END
        UPDATE dbo.Venta SET estado = N'Confirmada', condicion = CASE WHEN @a_credito = 1 THEN N'Credito' ELSE N'Contado' END WHERE id_venta = @id_venta;
        IF @a_credito = 1
            INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento)
            VALUES (@id_cliente,@id_venta,@pendiente,@pendiente,DATEADD(DAY, COALESCE(@dias_credito, dbo.fn_ParametroInt(N'DIAS_CREDITO_DEFECTO',30)), CAST(SYSDATETIME() AS DATE)));
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta confirmada', @id_venta;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'Venta', @id_venta, @id_usuario;   -- no depende de permisos contables del vendedor ni bloquea la venta si falla
    SELECT @id_venta AS id_venta, @total AS total, @cobrado AS cobrado, CASE WHEN @a_credito = 1 THEN @pendiente ELSE 0 END AS a_credito;
END;
GO
-- Descarta una venta que nunca se confirmó. El stock no se había descontado, pero sí estaba reservado: se libera.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_CancelarPendiente @id_venta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @estado NVARCHAR(12), @vendedor INT;
    SELECT @estado = estado, @vendedor = id_usuario FROM dbo.Venta WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden cancelar ventas pendientes; para una confirmada use la anulación.', 1;
    IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
        THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede cancelarla.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta) THROW 50001, N'La venta ya tiene cobros registrados; reviértalos primero con usp_Cobro_Revertir.', 1;
    BEGIN TRAN;
        UPDATE dbo.Venta SET estado = N'Anulada', motivo_anulacion = N'Cancelada antes de confirmar' WHERE id_venta = @id_venta AND estado = N'Pendiente';
        IF @@ROWCOUNT = 0 THROW 50001, N'La venta ya no está pendiente.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta) THROW 50001, N'Se registró un cobro mientras se cancelaba la venta; reviértalo primero.', 1;
        UPDATE l SET cantidad_reservada = l.cantidad_reservada - x.q
        FROM dbo.Lote l JOIN (SELECT id_lote, SUM(cantidad) AS q FROM dbo.DetalleVenta WHERE id_venta = @id_venta GROUP BY id_lote) x ON x.id_lote = l.id_lote;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta pendiente cancelada', @id_venta;
    COMMIT;
END;
GO
-- Revierte un cobro de una venta que sigue pendiente (por ejemplo, porque no se pudo confirmar): permite después cancelarla.
-- El dinero debe devolverse al cliente. Queda constancia en el historial. No sirve para cobros de crédito ya confirmados.
CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Revertir @id_cobro INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @id_venta INT, @monto DECIMAL(14,2), @ref NVARCHAR(60), @posterior BIT, @medio NVARCHAR(50), @estado NVARCHAR(12), @vendedor INT;
    SELECT @id_venta = c.id_venta, @monto = c.monto, @ref = c.referencia, @posterior = c.posterior, @medio = m.nombre
    FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_cobro = @id_cobro;
    IF @id_venta IS NULL THROW 50001, N'El cobro no existe.', 1;
    IF @posterior = 1 THROW 50001, N'Solo se revierten cobros de ventas pendientes; un cobro de crédito ya contabilizado se corrige con un ajuste.', 1;
    BEGIN TRAN;
        SELECT @estado = estado, @vendedor = id_usuario FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
        IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden revertir cobros de ventas pendientes.', 1;
        IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
            THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede revertir sus cobros.', 1;
        DELETE dbo.Cobro WHERE id_cobro = @id_cobro;
        DECLARE @ref_hist NVARCHAR(200) = LEFT(CONCAT(N'Venta ', @id_venta, N': ', @medio, N' ', @monto, N' ref ', COALESCE(@ref,N'-'), N' - ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Cobro revertido en venta pendiente', @ref_hist;
    COMMIT;
END;
GO
-- Libera las reservas de ventas pendientes SIN cobros que superaron el plazo (parámetro MINUTOS_RESERVA, 30 por defecto).
-- Las ventas con cobros conservan su reserva hasta confirmarse o hasta revertir los cobros y cancelarlas.
-- La llama usp_Venta_Registrar antes de asignar lotes; también puede programarse como proceso periódico.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_LiberarReservasVencidas @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @min INT = dbo.fn_ParametroInt(N'MINUTOS_RESERVA', 30), @n INT = 0;
    CREATE TABLE #v(id_venta INT PRIMARY KEY);
    BEGIN TRAN;
        UPDATE v SET estado = N'Anulada', motivo_anulacion = N'Reserva vencida: la venta no se confirmó a tiempo'
        OUTPUT inserted.id_venta INTO #v
        FROM dbo.Venta v
        WHERE v.estado = N'Pendiente' AND v.fecha < DATEADD(MINUTE, -@min, SYSDATETIME())
          AND NOT EXISTS (SELECT 1 FROM dbo.Cobro c WHERE c.id_venta = v.id_venta);
        UPDATE l SET cantidad_reservada = l.cantidad_reservada - x.q
        FROM dbo.Lote l JOIN (SELECT d.id_lote, SUM(d.cantidad) AS q FROM dbo.DetalleVenta d JOIN #v ON #v.id_venta = d.id_venta GROUP BY d.id_lote) x ON x.id_lote = l.id_lote;
        SET @n = (SELECT COUNT(*) FROM #v);
        INSERT dbo.HistorialActividad(modulo,accion,referencia,id_usuario) SELECT N'Ventas', N'Reserva de stock vencida', CAST(id_venta AS NVARCHAR(20)), NULL FROM #v;
    COMMIT;
    IF @devolver = 1 SELECT @n AS ventas_liberadas;
END;
GO
-- CU-33: comprobante interno (tres conjuntos de resultados: cabecera, líneas, cobros)
CREATE OR ALTER PROCEDURE dbo.usp_Venta_ObtenerComprobante @id_venta INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para ver comprobantes.', 1;
    SELECT v.id_venta, v.fecha, v.estado, v.condicion, v.total, v.descuento_total, u.nombre AS atendido_por, c.nombre AS cliente, c.documento
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente WHERE v.id_venta = @id_venta;
    SELECT p.nombre, p.presentacion, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_venta ORDER BY d.id_detalle;
    SELECT m.nombre AS medio, c.monto, c.referencia FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_venta = @id_venta ORDER BY c.id_cobro;
END;
GO
-- CU-34
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Consultar
    @desde DATE = NULL, @hasta DATE = NULL, @id_usuario INT = NULL, @id_cliente INT = NULL, @estado NVARCHAR(12) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar ventas.', 1;
    SELECT v.id_venta, v.fecha, u.usuario, c.nombre AS cliente, v.condicion, v.total, v.descuento_total, v.estado, v.motivo_anulacion
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente
    WHERE (@desde IS NULL OR v.fecha >= @desde) AND (@hasta IS NULL OR v.fecha < DATEADD(DAY,1,@hasta))
      AND (@id_usuario IS NULL OR v.id_usuario = @id_usuario) AND (@id_cliente IS NULL OR v.id_cliente = @id_cliente) AND (@estado IS NULL OR v.estado = @estado)
    ORDER BY v.fecha DESC;
END;
GO
-- CU-36: solo ventas confirmadas, de una caja abierta y sin devoluciones; revierte stock y su asiento contable
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Anular @id_venta INT, @motivo NVARCHAR(200), @id_usuario INT, @id_autoriza INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'VENTAS_REGISTRAR', N'VENTAS_ANULAR') = 0 THROW 50003, N'No tiene permiso para operar ventas.', 1;
    IF dbo.fn_TienePermiso(@id_autoriza, N'VENTAS_ANULAR') = 0 THROW 50003, N'La anulación requiere autorización de quien tenga permiso para anular ventas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @estado NVARCHAR(12), @id_sesion INT;
    SELECT @estado = estado, @id_sesion = id_sesion FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Confirmada' THROW 50001, N'Solo se pueden anular ventas confirmadas.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'La caja de la venta ya fue cerrada; use una devolución.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DevolucionVenta WHERE id_venta = @id_venta) THROW 50001, N'La venta tiene devoluciones y no puede anularse.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta AND posterior = 1) THROW 50001, N'La venta tiene cobros de crédito posteriores y no puede anularse.', 1;
    CREATE TABLE #d(n INT IDENTITY(1,1), id_lote INT, cantidad INT);
    INSERT #d(id_lote,cantidad) SELECT id_lote, cantidad FROM dbo.DetalleVenta WHERE id_venta = @id_venta;
    BEGIN TRAN;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #d), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #d WHERE n = @i;
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Entrada', @cant, N'Anulación de venta', N'Venta', @id_venta, @id_autoriza, @id_usuario;
            SET @i += 1;
        END
        DELETE dbo.CuentaPorCobrar WHERE id_venta = @id_venta;
        UPDATE dbo.Venta SET estado = N'Anulada', motivo_anulacion = @motivo WHERE id_venta = @id_venta;
        DECLARE @asiento INT = (SELECT id_asiento FROM dbo.Asiento WHERE tipo_origen = N'Venta' AND id_origen = @id_venta AND estado = N'Contabilizado');
        IF @asiento IS NOT NULL EXEC dbo.usp_Asiento_Revertir @asiento, @motivo, @id_autoriza;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta anulada', @id_venta;
    COMMIT;
END;
GO
-- CU-35: las unidades reutilizables vuelven a su lote; las dañadas no suman stock.
-- Detalle (JSON): [{"id_detalle_venta":1,"cantidad":1,"estado_producto":"Reutilizable"}]
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionVenta_Registrar
    @id_venta INT, @motivo NVARCHAR(200), @tipo_efecto NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT, @id_sesion INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_DEVOLVER') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Venta WHERE id_venta = @id_venta AND estado = N'Confirmada') THROW 50001, N'Solo se pueden devolver productos de ventas confirmadas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @tipo_efecto NOT IN (N'Reembolso',N'Cambio',N'NotaCredito') THROW 50001, N'Efecto de devolución inválido.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #dev(n INT IDENTITY(1,1), id_detalle_venta INT, cantidad INT, estado_producto NVARCHAR(12), id_lote INT, valor DECIMAL(14,2));
    INSERT #dev(id_detalle_venta,cantidad,estado_producto,id_lote,valor)
    SELECT j.id_detalle_venta, j.cantidad, j.estado_producto, d.id_lote, ROUND(d.subtotal * j.cantidad / d.cantidad, 2)
    FROM OPENJSON(@detalle) WITH (id_detalle_venta INT '$.id_detalle_venta', cantidad INT '$.cantidad', estado_producto NVARCHAR(12) '$.estado_producto') j
    LEFT JOIN dbo.DetalleVenta d ON d.id_detalle = j.id_detalle_venta AND d.id_venta = @id_venta;
    IF NOT EXISTS (SELECT 1 FROM #dev) THROW 50001, N'La devolución debe tener al menos una línea.', 1;
    IF EXISTS (SELECT 1 FROM #dev WHERE id_lote IS NULL OR cantidad IS NULL OR cantidad <= 0 OR estado_producto NOT IN (N'Reutilizable',N'Danado'))
        THROW 50001, N'Hay líneas inválidas o que no pertenecen a la venta.', 1;
    IF EXISTS (SELECT 1 FROM #dev x JOIN dbo.DetalleVenta d ON d.id_detalle = x.id_detalle_venta
               WHERE x.cantidad + COALESCE((SELECT SUM(dd.cantidad) FROM dbo.DetalleDevVenta dd WHERE dd.id_detalle_venta = d.id_detalle),0) > d.cantidad)
        THROW 50001, N'Se está devolviendo más de lo vendido.', 1;
    DECLARE @valor DECIMAL(14,2) = (SELECT SUM(valor) FROM #dev);
    BEGIN TRAN;
        INSERT dbo.DevolucionVenta(id_venta,fecha,motivo,tipo_efecto,id_usuario) VALUES (@id_venta,CAST(SYSDATETIME() AS DATE),@motivo,@tipo_efecto,@id_usuario);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleDevVenta(id_devolucion,id_detalle_venta,cantidad,estado_producto) SELECT @id,id_detalle_venta,cantidad,estado_producto FROM #dev;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #dev), @lote INT, @cant INT, @est NVARCHAR(12);
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad, @est = estado_producto FROM #dev WHERE n = @i;
            IF @est = N'Reutilizable'
                EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Entrada', @cant, N'Devolución de venta', N'DevVenta', @id, NULL, @id_usuario;
            SET @i += 1;
        END
        -- si la venta tiene deuda, primero se descuenta de la deuda; lo demás se reembolsa en efectivo
        DECLARE @resto DECIMAL(14,2) = @valor, @reduccion DECIMAL(14,2) = 0;
        SELECT @reduccion = CASE WHEN saldo < @valor THEN saldo ELSE @valor END FROM dbo.CuentaPorCobrar WHERE id_venta = @id_venta AND estado <> N'Pagada';
        IF @reduccion > 0
        BEGIN
            UPDATE dbo.CuentaPorCobrar SET saldo = saldo - @reduccion, monto_original = CASE WHEN monto_original - @reduccion > 0 THEN monto_original - @reduccion ELSE monto_original END,
                   estado = CASE WHEN saldo - @reduccion = 0 THEN N'Pagada' ELSE estado END WHERE id_venta = @id_venta;
            SET @resto = @valor - @reduccion;
        END
        IF @tipo_efecto = N'Reembolso' AND @resto > 0
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El reembolso en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@resto,N'Reembolso por devolución de venta ' + CAST(@id_venta AS NVARCHAR(10)));
        END
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Devolución de venta registrada', @id;
    COMMIT;
    SELECT @id AS id_devolucion, @valor AS valor_devuelto;
END;
GO

/* ---------- Crédito (CU-32) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_RegistrarCobro
    @id_cuenta INT, @monto DECIMAL(14,2), @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CREDITO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para cobrar créditos.', 1;
    DECLARE @saldo DECIMAL(14,2), @id_venta INT;
    SELECT @saldo = saldo, @id_venta = id_venta FROM dbo.CuentaPorCobrar WITH (UPDLOCK) WHERE id_cuenta = @id_cuenta;
    IF @saldo IS NULL THROW 50001, N'La cuenta por cobrar no existe.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El cobro supera el saldo pendiente.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    IF @tipo = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El cobro en efectivo requiere una caja abierta.', 1;
    BEGIN TRAN;
        INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia,posterior) VALUES (@id_venta,@id_medio,CASE WHEN @tipo = N'Efectivo' THEN @id_sesion END,@monto,@referencia,1);
        DECLARE @id INT = SCOPE_IDENTITY();
        UPDATE dbo.CuentaPorCobrar SET saldo = saldo - @monto, estado = CASE WHEN saldo - @monto = 0 THEN N'Pagada' ELSE estado END WHERE id_cuenta = @id_cuenta;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Cobro de crédito registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'CobroCredito', @id, @id_usuario;
    SELECT @id AS id_cobro, @saldo - @monto AS saldo_restante;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_Listar @id_cliente INT = NULL, @solo_pendientes BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CREDITO_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar las cuentas por cobrar.', 1;
    SELECT x.id_cuenta, c.nombre AS cliente, x.id_venta, x.monto_original, x.saldo, x.vencimiento, x.estado
    FROM dbo.CuentaPorCobrar x JOIN dbo.Cliente c ON c.id_cliente = x.id_cliente
    WHERE (@id_cliente IS NULL OR x.id_cliente = @id_cliente) AND (@solo_pendientes = 0 OR x.estado <> N'Pagada') ORDER BY x.vencimiento;
END;
GO
-- Proceso programado: marca como vencidas las deudas con plazo cumplido
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_ActualizarVencidas
AS BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.CuentaPorCobrar SET estado = N'Vencida' WHERE estado = N'Pendiente' AND saldo > 0 AND vencimiento < CAST(SYSDATETIME() AS DATE);
    SELECT @@ROWCOUNT AS cuentas_vencidas;
END;
GO

/* ================= PROMOCIONES ================= */
-- CU-38
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Registrar @nombre NVARCHAR(100), @tipo NVARCHAR(40), @fecha_inicio DATE, @fecha_fin DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @fecha_fin < @fecha_inicio THROW 50001, N'La fecha de fin no puede ser anterior a la de inicio.', 1;
    INSERT dbo.Campana(nombre,tipo,fecha_inicio,fecha_fin) VALUES (@nombre,@tipo,@fecha_inicio,@fecha_fin);
    SELECT SCOPE_IDENTITY() AS id_campana;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Activar @id_campana INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado = N'Pendiente') THROW 50001, N'Solo se pueden activar campañas pendientes.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Promocion p JOIN dbo.ProductoPromocion pp ON pp.id_promocion = p.id_promocion AND pp.excluido = 0
                   WHERE p.id_campana = @id_campana AND p.estado = N'Activa')
        THROW 50001, N'La campaña no tiene promociones con productos asociados.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND fecha_fin < CAST(SYSDATETIME() AS DATE)) THROW 50001, N'La campaña ya terminó según sus fechas.', 1;
    UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @id_campana;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña activada', @id_campana;
END;
GO
-- CU-44: finaliza (terminó) o desactiva (se detiene antes de tiempo); no modifica ventas ya registradas
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Finalizar @id_campana INT, @desactivar BIT = 0, @motivo NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @desactivar = 1 AND NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Para desactivar una campaña indique el motivo.', 1;
    UPDATE dbo.Campana SET estado = CASE WHEN @desactivar = 1 THEN N'Desactivada' ELSE N'Finalizada' END WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente');
    IF @@ROWCOUNT = 0 THROW 50001, N'La campaña no existe o ya está finalizada.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña finalizada o desactivada', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Registrar @id_campana INT, @nombre NVARCHAR(100), @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente')) THROW 50001, N'La campaña no existe o ya terminó.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    INSERT dbo.Promocion(id_campana,nombre,tipo_descuento,valor) VALUES (@id_campana,@nombre,@tipo_descuento,@valor);
    SELECT SCOPE_IDENTITY() AS id_promocion;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Modificar @id_promocion INT, @nombre NVARCHAR(100), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    UPDATE dbo.Promocion SET nombre = @nombre WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
END;
GO
-- CU-40: devuelve precio original, descuento y precio final de ejemplo para un producto
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ConfigurarDescuento @id_promocion INT, @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT, @id_producto_ejemplo INT = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    UPDATE dbo.Promocion SET tipo_descuento = @tipo_descuento, valor = @valor WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
    SELECT p.id_producto, p.nombre, p.precio_venta AS precio_original,
           CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS descuento,
           p.precio_venta - CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS precio_final
    FROM dbo.Producto p WHERE p.id_producto = @id_producto_ejemplo;
END;
GO
-- CU-39: reemplaza los productos de la promoción. Ejemplo: [{"id_producto":1,"excluido":false}]
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_AsignarProductos @id_promocion INT, @productos NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @id_promocion) THROW 50001, N'La promoción no existe.', 1;
    IF ISJSON(@productos) <> 1 THROW 50001, N'La lista de productos debe ser un JSON válido.', 1;
    CREATE TABLE #p(id_producto INT, excluido BIT);
    INSERT #p SELECT DISTINCT id_producto, COALESCE(excluido,0) FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', excluido BIT '$.excluido');
    IF EXISTS (SELECT 1 FROM #p x LEFT JOIN dbo.Producto p ON p.id_producto = x.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    BEGIN TRAN;
        DELETE dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) SELECT @id_promocion, id_producto, excluido FROM #p;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Desactivar @id_promocion INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.Promocion SET estado = N'Inactiva' WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Promoción desactivada', @motivo;
END;
GO
-- CU-41: proceso programado (por ejemplo cada noche): pone en vigencia o finaliza campañas según sus fechas
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ActualizarVigencia
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE), @activadas INT, @finalizadas INT;
    UPDATE c SET estado = N'Vigente' FROM dbo.Campana c
    WHERE c.estado = N'Pendiente' AND @hoy BETWEEN c.fecha_inicio AND c.fecha_fin
      AND EXISTS (SELECT 1 FROM dbo.Promocion p JOIN dbo.ProductoPromocion pp ON pp.id_promocion = p.id_promocion AND pp.excluido = 0 WHERE p.id_campana = c.id_campana AND p.estado = N'Activa');
    SET @activadas = @@ROWCOUNT;
    UPDATE dbo.Campana SET estado = N'Finalizada' WHERE estado = N'Vigente' AND fecha_fin < @hoy;
    SET @finalizadas = @@ROWCOUNT;
    SELECT @activadas AS campanas_activadas, @finalizadas AS campanas_finalizadas;
END;
GO
-- CU-37 / CU-43
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Listar @id_campana INT = NULL, @solo_vigentes BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF @solo_vigentes = 1 AND dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR', N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar promociones.', 1;
    IF @solo_vigentes = 0 AND dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    SELECT p.id_promocion, c.nombre AS campana, p.nombre, p.tipo_descuento, p.valor, p.estado AS estado_promocion, c.estado AS estado_campana, c.fecha_inicio, c.fecha_fin,
           (SELECT STRING_AGG(pr.nombre, N', ') FROM dbo.ProductoPromocion pp JOIN dbo.Producto pr ON pr.id_producto = pp.id_producto WHERE pp.id_promocion = p.id_promocion AND pp.excluido = 0) AS productos
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE (@id_campana IS NULL OR p.id_campana = @id_campana)
      AND (@solo_vigentes = 0 OR (p.estado = N'Activa' AND c.estado = N'Vigente' AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin))
    ORDER BY c.fecha_inicio DESC, p.nombre;
END;
GO
-- CU-45
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Historial @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    SELECT c.id_campana, c.nombre AS campana, c.tipo, c.fecha_inicio, c.fecha_fin, c.estado, COUNT(p.id_promocion) AS promociones
    FROM dbo.Campana c LEFT JOIN dbo.Promocion p ON p.id_campana = c.id_campana
    WHERE c.estado IN (N'Finalizada',N'Desactivada') AND (@desde IS NULL OR c.fecha_fin >= @desde) AND (@hasta IS NULL OR c.fecha_inicio <= @hasta)
    GROUP BY c.id_campana, c.nombre, c.tipo, c.fecha_inicio, c.fecha_fin, c.estado ORDER BY c.fecha_fin DESC;
END;
GO
-- CU-46
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ReporteDescuentos @desde DATE, @hasta DATE, @id_promocion INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT COALESCE(pr.nombre, N'(descuento manual)') AS promocion, p.nombre AS producto, SUM(d.cantidad) AS unidades,
           SUM(d.descuento_promo) AS descuento_promocion, SUM(d.descuento_manual) AS descuento_manual, SUM(d.subtotal) AS ventas_netas
    FROM dbo.DetalleVenta d JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
    JOIN dbo.Producto p ON p.id_producto = d.id_producto LEFT JOIN dbo.Promocion pr ON pr.id_promocion = d.id_promocion
    WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) AND (d.descuento_promo > 0 OR d.descuento_manual > 0)
      AND (@id_promocion IS NULL OR d.id_promocion = @id_promocion)
    GROUP BY pr.nombre, p.nombre ORDER BY SUM(d.descuento_promo + d.descuento_manual) DESC;
END;
GO
