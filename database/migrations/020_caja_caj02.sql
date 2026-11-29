USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ============================================================
   Migración 020: CAJ-02 - operación de caja
   - Renombrar/eliminar caja
   - Índice único de sesión abierta por usuario (con guarda)
   - Sesión actual, cierre con bloqueo, cierre forzado
   - MovimientoCaja: estado/anulación/auditoría, actualizar/anular
   - fn_SaldoEsperadoCaja excluye anulados
   - Compatibilidad con procs que insertan MovimientoCaja

   Restricciones:
   - No cambia firmas de procs existentes; parámetros nuevos solo al final.
   - No modifica usp_SesionCaja_Abrir salvo captura 2601 del índice nuevo.
   - No toca Ventas/Compras/Contabilidad/Inventario fuera de compatibilidad
     por columnas nuevas con default en MovimientoCaja.
   ============================================================ */

-- ---------- Cajas: renombrar / eliminar ----------
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Renombrar @id_caja INT, @nombre NVARCHAR(50), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para administrar cajas.', 1;
    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre de la caja no puede estar vacío.', 1;
    DECLARE @anterior NVARCHAR(50);
    DECLARE @ref NVARCHAR(200);
    BEGIN TRAN;
        SELECT @anterior = nombre
        FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK)
        WHERE id_caja = @id_caja;
        IF @anterior IS NULL THROW 50001, N'La caja no existe.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja = @id_caja AND estado = N'Inactiva')
            THROW 50001, N'La caja está inactiva.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK) WHERE nombre = @nombre AND id_caja <> @id_caja)
            THROW 50001, N'Ya existe una caja con ese nombre.', 1;
        UPDATE dbo.Caja SET nombre = @nombre WHERE id_caja = @id_caja;
        SET @ref = LEFT(CONCAT(N'Caja ', @id_caja, N': ', @anterior, N' -> ', @nombre), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja renombrada', @ref;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Caja_Eliminar @id_caja INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para administrar cajas.', 1;
    DECLARE @nombre NVARCHAR(50);
    DECLARE @ref NVARCHAR(200);
    BEGIN TRAN;
        SELECT @nombre = nombre FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK) WHERE id_caja = @id_caja;
        IF @nombre IS NULL THROW 50001, N'La caja no existe.', 1;
        IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_caja = @id_caja)
            THROW 50001, N'La caja tiene sesiones registradas; deshabilítela.', 1;
        DELETE dbo.Caja WHERE id_caja = @id_caja;
        SET @ref = LEFT(CONCAT(N'Caja ', @id_caja, N': ', @nombre), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja eliminada', @ref;
    COMMIT;
END;
GO

-- ---------- Índice único: una sesión abierta por usuario ----------
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'UX_SesionCaja_una_abierta_por_usuario'
      AND object_id = OBJECT_ID(N'dbo.SesionCaja')
)
AND NOT EXISTS (
    SELECT id_usuario
    FROM dbo.SesionCaja
    WHERE estado = N'Abierta'
    GROUP BY id_usuario
    HAVING COUNT(*) > 1
)
BEGIN
    CREATE UNIQUE INDEX UX_SesionCaja_una_abierta_por_usuario
        ON dbo.SesionCaja(id_usuario)
        WHERE estado = N'Abierta';
END;
GO

-- ---------- MovimientoCaja: columnas de auditoría/anulación ----------
IF COL_LENGTH(N'dbo.MovimientoCaja', N'id_usuario_registro') IS NULL
    ALTER TABLE dbo.MovimientoCaja ADD id_usuario_registro INT NULL
        CONSTRAINT FK_MovCaja_UsuarioRegistro FOREIGN KEY REFERENCES dbo.Usuario(id_usuario);
GO
IF COL_LENGTH(N'dbo.MovimientoCaja', N'estado') IS NULL
    ALTER TABLE dbo.MovimientoCaja ADD estado NVARCHAR(10) NOT NULL
        CONSTRAINT DF_MovCaja_estado DEFAULT N'Activo';
GO
IF COL_LENGTH(N'dbo.MovimientoCaja', N'anulado_por') IS NULL
    ALTER TABLE dbo.MovimientoCaja ADD anulado_por INT NULL
        CONSTRAINT FK_MovCaja_AnuladoPor FOREIGN KEY REFERENCES dbo.Usuario(id_usuario);
GO
IF COL_LENGTH(N'dbo.MovimientoCaja', N'fecha_anulacion') IS NULL
    ALTER TABLE dbo.MovimientoCaja ADD fecha_anulacion DATETIME2(0) NULL;
GO
IF COL_LENGTH(N'dbo.MovimientoCaja', N'motivo_anulacion') IS NULL
    ALTER TABLE dbo.MovimientoCaja ADD motivo_anulacion NVARCHAR(200) NULL;
GO
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_MovCaja_estado' AND parent_object_id = OBJECT_ID(N'dbo.MovimientoCaja')
)
    ALTER TABLE dbo.MovimientoCaja WITH NOCHECK
        ADD CONSTRAINT CK_MovCaja_estado CHECK (estado IN (N'Activo', N'Anulado'));
GO

-- ---------- Saldo esperado: excluye movimientos anulados ----------
CREATE OR ALTER FUNCTION dbo.fn_SaldoEsperadoCaja(@id_sesion INT)
RETURNS DECIMAL(14,2) AS
BEGIN
    RETURN (SELECT s.saldo_inicial
        + COALESCE((SELECT SUM(c.monto) FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = s.id_sesion AND v.estado <> N'Anulada'),0)
        + COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Ingreso' AND estado = N'Activo'),0)
        - COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Egreso' AND estado = N'Activo'),0)
        FROM dbo.SesionCaja s WHERE s.id_sesion = @id_sesion);
END;
GO

-- ---------- Abrir sesión: misma firma, solo captura 2601 del índice nuevo ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Abrir @id_caja INT, @saldo_inicial DECIMAL(14,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_inicial IS NULL OR @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;
    DECLARE @id INT;
    BEGIN TRY
        BEGIN TRAN;
            IF NOT EXISTS (SELECT 1 FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK)
                           WHERE id_caja = @id_caja AND estado = N'Activa')
                THROW 50001, N'La caja no existe o está inactiva.', 1;
            IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_caja = @id_caja AND estado = N'Abierta')
                THROW 50001, N'La caja ya tiene una sesión abierta.', 1;
            IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_usuario = @id_usuario AND estado = N'Abierta')
                THROW 50001, N'Ya tiene una caja abierta; ciérrela antes de abrir otra.', 1;
            INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@id_caja,@id_usuario,@saldo_inicial);
            SET @id = SCOPE_IDENTITY();
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja abierta', @id;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF ERROR_NUMBER() IN (2601, 2627)
           AND EXISTS (
               SELECT 1 FROM sys.indexes
               WHERE name = N'UX_SesionCaja_una_abierta_por_usuario'
                 AND object_id = OBJECT_ID(N'dbo.SesionCaja')
           )
            THROW 50001, N'Ya tiene una caja abierta; ciérrela antes de abrir otra.', 1;
        THROW;
    END CATCH
    SELECT @id AS id_sesion;
END;
GO

-- ---------- Cerrar sesión: misma firma, bloqueo de fila ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Cerrar @id_sesion INT, @saldo_contado DECIMAL(14,2), @explicacion NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_contado IS NULL OR @saldo_contado < 0 THROW 50001, N'El efectivo contado no puede ser negativo.', 1;
    DECLARE @esperado DECIMAL(14,2), @dif DECIMAL(14,2), @id_usuario_sesion INT, @estado NVARCHAR(10);
    BEGIN TRAN;
        SELECT @id_usuario_sesion = id_usuario, @estado = estado
        FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK)
        WHERE id_sesion = @id_sesion;
        IF @id_usuario_sesion IS NULL OR @estado <> N'Abierta' OR @id_usuario_sesion <> @id_usuario
            THROW 50001, N'No tiene esa caja abierta.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Venta WHERE id_sesion = @id_sesion AND estado = N'Pendiente')
            THROW 50001, N'Hay ventas pendientes en esta caja; confírmelas antes de cerrar.', 1;
        SET @esperado = dbo.fn_SaldoEsperadoCaja(@id_sesion);
        SET @dif = @saldo_contado - @esperado;
        IF @dif <> 0 AND NULLIF(LTRIM(RTRIM(@explicacion)),N'') IS NULL
            THROW 50001, N'Hay diferencia en caja: indique la explicación.', 1;
        UPDATE dbo.SesionCaja
        SET cierre = SYSDATETIME(), saldo_final = @saldo_contado, diferencia = @dif, estado = N'Cerrada'
        WHERE id_sesion = @id_sesion;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja cerrada', @id_sesion;
        IF @dif <> 0 EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Diferencia de caja', @explicacion;
    COMMIT;
    SELECT @esperado AS saldo_esperado, @saldo_contado AS saldo_contado, @dif AS diferencia;
END;
GO

-- ---------- Cierre forzado ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_CerrarForzado @id_sesion INT, @saldo_contado DECIMAL(14,2), @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para forzar el cierre de caja.', 1;
    IF @saldo_contado IS NULL OR @saldo_contado < 0 THROW 50001, N'El efectivo contado no puede ser negativo.', 1;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');
    IF @motivo IS NULL THROW 50001, N'El motivo es obligatorio para el cierre forzado.', 1;
    DECLARE @esperado DECIMAL(14,2), @dif DECIMAL(14,2), @estado NVARCHAR(10), @ref NVARCHAR(200);
    BEGIN TRAN;
        SELECT @estado = estado
        FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK)
        WHERE id_sesion = @id_sesion;
        IF @estado IS NULL THROW 50001, N'La sesión de caja no existe.', 1;
        IF @estado <> N'Abierta' THROW 50001, N'La sesión de caja no está abierta.', 1;
        SET @esperado = dbo.fn_SaldoEsperadoCaja(@id_sesion);
        SET @dif = @saldo_contado - @esperado;
        UPDATE dbo.SesionCaja
        SET cierre = SYSDATETIME(), saldo_final = @saldo_contado, diferencia = @dif, estado = N'Cerrada'
        WHERE id_sesion = @id_sesion;
        SET @ref = LEFT(CONCAT(N'Sesión ', @id_sesion, N': ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Cierre forzado de caja', @ref;
    COMMIT;
    SELECT @esperado AS saldo_esperado, @saldo_contado AS saldo_contado, @dif AS diferencia;
END;
GO

-- ---------- Sesión actual ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Actual @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'CAJA_OPERAR', N'CAJA_CONSULTAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar la caja.', 1;
    SELECT TOP 1
        s.id_sesion,
        s.id_caja,
        c.nombre AS caja,
        s.apertura,
        s.saldo_inicial,
        COALESCE((SELECT SUM(cb.monto)
                  FROM dbo.Cobro cb
                  JOIN dbo.Venta v ON v.id_venta = cb.id_venta
                  JOIN dbo.MedioPago mp ON mp.id_medio = cb.id_medio
                  WHERE cb.id_sesion = s.id_sesion AND v.estado <> N'Anulada' AND mp.tipo = N'Efectivo'), 0) AS cobros_efectivo,
        COALESCE((SELECT SUM(cb.monto)
                  FROM dbo.Cobro cb
                  JOIN dbo.Venta v ON v.id_venta = cb.id_venta
                  JOIN dbo.MedioPago mp ON mp.id_medio = cb.id_medio
                  WHERE cb.id_sesion = s.id_sesion AND v.estado <> N'Anulada' AND mp.tipo <> N'Efectivo'), 0) AS cobros_no_efectivo,
        COALESCE((SELECT SUM(m.monto) FROM dbo.MovimientoCaja m WHERE m.id_sesion = s.id_sesion AND m.tipo = N'Ingreso' AND m.estado = N'Activo'), 0) AS ingresos,
        COALESCE((SELECT SUM(m.monto) FROM dbo.MovimientoCaja m WHERE m.id_sesion = s.id_sesion AND m.tipo = N'Egreso' AND m.estado = N'Activo'), 0) AS egresos,
        dbo.fn_SaldoEsperadoCaja(s.id_sesion) AS saldo_esperado,
        CASE WHEN CAST(s.apertura AS date) < CAST(SYSDATETIME() AS date) THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS apertura_dias_anteriores
    FROM dbo.SesionCaja s
    JOIN dbo.Caja c ON c.id_caja = s.id_caja
    WHERE s.id_usuario = @id_usuario AND s.estado = N'Abierta'
    ORDER BY s.apertura DESC, s.id_sesion DESC;
END;
GO

-- ---------- Movimientos: registrar misma firma, guarda id_usuario/estado ----------
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Registrar @id_sesion INT, @tipo NVARCHAR(10), @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @tipo NOT IN (N'Ingreso',N'Egreso') THROW 50001, N'El tipo debe ser Ingreso o Egreso.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    SET @concepto = NULLIF(LTRIM(RTRIM(@concepto)),N'');
    IF @concepto IS NULL THROW 50001, N'El concepto es obligatorio.', 1;
    BEGIN TRAN;
        IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK) WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta')
            THROW 50001, N'No tiene esa caja abierta.', 1;
        IF @tipo = N'Egreso' AND @monto > dbo.fn_SaldoEsperadoCaja(@id_sesion)
            THROW 50001, N'El egreso supera el efectivo disponible en caja.', 1;
        INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto,id_usuario_registro,estado)
        VALUES (@id_sesion,@tipo,@monto,@concepto,@id_usuario,N'Activo');
        SELECT SCOPE_IDENTITY() AS id_movimiento, dbo.fn_SaldoEsperadoCaja(@id_sesion) AS saldo_esperado;
    COMMIT;
END;
GO

-- ---------- Consultar movimientos: misma firma, columnas nuevas al final ----------
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Consultar @id_sesion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para consultar las cajas.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario_consulta) THROW 50003, N'Solo puede consultar sus propias sesiones de caja.', 1;
    END
    SELECT m.id_movimiento, m.fecha, m.tipo, m.monto, m.concepto,
           m.id_usuario_registro, m.estado, m.anulado_por, m.fecha_anulacion, m.motivo_anulacion,
           CASE
             WHEN EXISTS (SELECT 1 FROM dbo.PagoProveedor pp WHERE pp.id_movimiento_caja=m.id_movimiento) THEN N'Pago a proveedor'
             WHEN EXISTS (SELECT 1 FROM dbo.Gasto g WHERE g.id_movimiento_caja=m.id_movimiento) THEN N'Gasto'
             WHEN EXISTS (SELECT 1 FROM dbo.CostoAdicional ca WHERE ca.id_movimiento_caja=m.id_movimiento) THEN N'Costo adicional'
             ELSE N'Manual'
           END AS origen,
           CASE
             WHEN EXISTS (SELECT 1 FROM dbo.PagoProveedor pp WHERE pp.id_movimiento_caja=m.id_movimiento)
               OR EXISTS (SELECT 1 FROM dbo.Gasto g WHERE g.id_movimiento_caja=m.id_movimiento)
               OR EXISTS (SELECT 1 FROM dbo.CostoAdicional ca WHERE ca.id_movimiento_caja=m.id_movimiento)
             THEN CAST(1 AS bit) ELSE CAST(0 AS bit)
           END AS solo_lectura
    FROM dbo.MovimientoCaja m
    WHERE m.id_sesion = @id_sesion
    ORDER BY m.fecha, m.id_movimiento;
    SELECT c.id_cobro, c.fecha, c.id_venta, c.monto, c.posterior AS cobro_de_credito
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = @id_sesion AND v.estado <> N'Anulada' ORDER BY c.fecha;
END;
GO

-- ---------- Actualizar movimiento ----------
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Actualizar @id_movimiento INT, @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'CAJA_OPERAR', N'CAJA_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para modificar movimientos de caja.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    SET @concepto = NULLIF(LTRIM(RTRIM(@concepto)), N'');
    IF @concepto IS NULL THROW 50001, N'El concepto es obligatorio.', 1;

    DECLARE @id_sesion INT, @estado NVARCHAR(10), @tipo NVARCHAR(10), @monto_ant DECIMAL(14,2), @concepto_ant NVARCHAR(200);
    DECLARE @id_usuario_reg INT, @sesion_estado NVARCHAR(10), @sesion_usuario INT, @ref NVARCHAR(400);
    BEGIN TRAN;
        SELECT @id_sesion=m.id_sesion, @estado=m.estado, @tipo=m.tipo, @monto_ant=m.monto, @concepto_ant=m.concepto,
               @id_usuario_reg=m.id_usuario_registro
        FROM dbo.MovimientoCaja m WITH (UPDLOCK, HOLDLOCK)
        WHERE m.id_movimiento = @id_movimiento;
        IF @id_sesion IS NULL THROW 50001, N'El movimiento no existe.', 1;
        IF @estado <> N'Activo' THROW 50001, N'El movimiento no está activo.', 1;
        IF EXISTS (SELECT 1 FROM dbo.PagoProveedor WHERE id_movimiento_caja=@id_movimiento)
           OR EXISTS (SELECT 1 FROM dbo.Gasto WHERE id_movimiento_caja=@id_movimiento)
           OR EXISTS (SELECT 1 FROM dbo.CostoAdicional WHERE id_movimiento_caja=@id_movimiento)
            THROW 50001, N'Este movimiento fue generado por otro módulo; corríjalo desde su módulo.', 1;

        SELECT @sesion_estado=s.estado, @sesion_usuario=s.id_usuario
        FROM dbo.SesionCaja s WITH (UPDLOCK, HOLDLOCK)
        WHERE s.id_sesion = @id_sesion;
        IF @sesion_estado <> N'Abierta' THROW 50001, N'La sesión de caja no está abierta.', 1;
        IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0
           AND NOT (@sesion_usuario = @id_usuario AND (@id_usuario_reg = @id_usuario OR @id_usuario_reg IS NULL))
            THROW 50003, N'Solo el dueño del movimiento o un gestor de caja puede modificarlo.', 1;

        IF @tipo = N'Egreso'
        BEGIN
            DECLARE @saldo DECIMAL(14,2) = dbo.fn_SaldoEsperadoCaja(@id_sesion);
            IF (@saldo + @monto_ant - @monto) < 0
                THROW 50001, N'El egreso supera el efectivo disponible en caja.', 1;
        END

        UPDATE dbo.MovimientoCaja SET monto=@monto, concepto=@concepto WHERE id_movimiento=@id_movimiento;
        SET @ref = LEFT(CONCAT(N'Mov ', @id_movimiento, N': monto ', @monto_ant, N'->', @monto, N'; concepto "', @concepto_ant, N'"->"', @concepto, N'"'), 400);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Movimiento de caja actualizado', @ref;
    COMMIT;
END;
GO

-- ---------- Anular movimiento ----------
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Anular @id_movimiento INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'CAJA_OPERAR', N'CAJA_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para anular movimientos de caja.', 1;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');
    IF @motivo IS NULL THROW 50001, N'El motivo es obligatorio para anular el movimiento.', 1;

    DECLARE @id_sesion INT, @estado NVARCHAR(10), @id_usuario_reg INT, @sesion_estado NVARCHAR(10), @sesion_usuario INT, @ref NVARCHAR(400);
    BEGIN TRAN;
        SELECT @id_sesion=m.id_sesion, @estado=m.estado, @id_usuario_reg=m.id_usuario_registro
        FROM dbo.MovimientoCaja m WITH (UPDLOCK, HOLDLOCK)
        WHERE m.id_movimiento=@id_movimiento;
        IF @id_sesion IS NULL THROW 50001, N'El movimiento no existe.', 1;
        IF @estado <> N'Activo' THROW 50001, N'El movimiento ya está anulado.', 1;
        IF EXISTS (SELECT 1 FROM dbo.PagoProveedor WHERE id_movimiento_caja=@id_movimiento)
           OR EXISTS (SELECT 1 FROM dbo.Gasto WHERE id_movimiento_caja=@id_movimiento)
           OR EXISTS (SELECT 1 FROM dbo.CostoAdicional WHERE id_movimiento_caja=@id_movimiento)
            THROW 50001, N'Este movimiento fue generado por otro módulo; corríjalo desde su módulo.', 1;

        SELECT @sesion_estado=s.estado, @sesion_usuario=s.id_usuario
        FROM dbo.SesionCaja s WITH (UPDLOCK, HOLDLOCK)
        WHERE s.id_sesion=@id_sesion;
        IF @sesion_estado <> N'Abierta' THROW 50001, N'La sesión de caja no está abierta.', 1;
        IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0
           AND NOT (@sesion_usuario = @id_usuario AND (@id_usuario_reg = @id_usuario OR @id_usuario_reg IS NULL))
            THROW 50003, N'Solo el dueño del movimiento o un gestor de caja puede anularlo.', 1;

        UPDATE dbo.MovimientoCaja
        SET estado=N'Anulado', anulado_por=@id_usuario, fecha_anulacion=SYSDATETIME(), motivo_anulacion=@motivo
        WHERE id_movimiento=@id_movimiento;
        SET @ref = LEFT(CONCAT(N'Mov ', @id_movimiento, N' anulado: ', @motivo), 400);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Movimiento de caja anulado', @ref;
    COMMIT;
END;
GO


-- ---------- CAJ-02 v2: saldo inicial sugerido ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_SaldoInicialSugerido @id_caja INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    SELECT TOP 1 ISNULL(s.saldo_final, 0) AS saldo_sugerido, s.id_sesion, s.cierre
    FROM dbo.SesionCaja s
    WHERE s.id_caja = @id_caja AND s.estado = N'Cerrada'
    ORDER BY s.cierre DESC, s.id_sesion DESC;
END;
GO

-- ---------- CAJ-02 v2: resumen por medio de pago ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_ResumenMedios @id_sesion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @ses_usuario INT;
    SELECT @ses_usuario = id_usuario FROM dbo.SesionCaja WHERE id_sesion=@id_sesion;
    IF @ses_usuario IS NULL THROW 50001, N'La sesión de caja no existe.', 1;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 0
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 OR @ses_usuario <> @id_usuario_consulta
            THROW 50003, N'No tiene permiso para consultar esta sesión.', 1;
    END
    SELECT mp.id_medio, mp.nombre, mp.tipo,
           COUNT(c.id_cobro) AS cantidad_cobros,
           COALESCE(SUM(c.monto),0) AS total
    FROM dbo.Cobro c
    JOIN dbo.Venta v ON v.id_venta=c.id_venta
    JOIN dbo.MedioPago mp ON mp.id_medio=c.id_medio
    WHERE c.id_sesion=@id_sesion AND v.estado <> N'Anulada'
    GROUP BY mp.id_medio, mp.nombre, mp.tipo
    ORDER BY mp.tipo DESC, mp.nombre;
END;
GO

-- ---------- CAJ-02 v2: alertas sesiones abiertas de días anteriores ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_AlertasAbiertas @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @esGestor BIT = CASE WHEN dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR')=1 THEN 1 ELSE 0 END;
    IF @esGestor = 0 AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR')=0
        THROW 50003, N'No tiene permiso para consultar sesiones.', 1;
    SELECT s.id_sesion, s.id_caja, c.nombre AS caja, s.id_usuario, u.nombre AS cajero,
           s.apertura, s.saldo_inicial
    FROM dbo.SesionCaja s
    JOIN dbo.Caja c ON c.id_caja=s.id_caja
    JOIN dbo.Usuario u ON u.id_usuario=s.id_usuario
    WHERE s.estado=N'Abierta'
      AND CAST(s.apertura AS date) < CAST(SYSDATETIME() AS date)
      AND (@esGestor=1 OR s.id_usuario=@id_usuario_consulta)
    ORDER BY s.apertura;
END;
GO

-- ---------- CAJ-02 v2: sesiones cerradas para reimpresión ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Cerradas @id_usuario_consulta INT, @top INT = 20
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @esGestor BIT = CASE WHEN dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR')=1 THEN 1 ELSE 0 END;
    IF @esGestor = 0 AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR')=0
        THROW 50003, N'No tiene permiso para consultar sesiones.', 1;
    IF @top IS NULL OR @top < 1 SET @top = 20;
    IF @top > 100 SET @top = 100;
    SELECT TOP (@top) s.id_sesion, s.id_caja, c.nombre AS caja, s.id_usuario, u.nombre AS cajero,
           s.apertura, s.cierre, s.saldo_inicial, s.saldo_final, s.diferencia, s.estado
    FROM dbo.SesionCaja s
    JOIN dbo.Caja c ON c.id_caja=s.id_caja
    JOIN dbo.Usuario u ON u.id_usuario=s.id_usuario
    WHERE s.estado=N'Cerrada'
      AND (@esGestor=1 OR s.id_usuario=@id_usuario_consulta)
    ORDER BY s.cierre DESC, s.id_sesion DESC;
END;
GO

-- ---------- CAJ-02 v2: comprobante de cierre ----------
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Comprobante @id_sesion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @ses_usuario INT, @estado NVARCHAR(10);
    SELECT @ses_usuario=id_usuario, @estado=estado FROM dbo.SesionCaja WHERE id_sesion=@id_sesion;
    IF @ses_usuario IS NULL THROW 50001, N'La sesión de caja no existe.', 1;
    IF @estado <> N'Cerrada' THROW 50001, N'La sesión no está cerrada.', 1;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 0
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 OR @ses_usuario <> @id_usuario_consulta
            THROW 50003, N'No tiene permiso para consultar esta sesión.', 1;
    END
    SELECT s.id_sesion, s.id_caja, c.nombre AS caja, s.id_usuario, u.nombre AS cajero,
           s.apertura, s.cierre, s.saldo_inicial, s.saldo_final, s.diferencia,
           dbo.fn_SaldoEsperadoCaja(s.id_sesion) AS saldo_esperado,
           COALESCE((SELECT SUM(cb.monto) FROM dbo.Cobro cb JOIN dbo.Venta v ON v.id_venta=cb.id_venta JOIN dbo.MedioPago mp ON mp.id_medio=cb.id_medio WHERE cb.id_sesion=s.id_sesion AND v.estado<>N'Anulada' AND mp.tipo=N'Efectivo'),0) AS cobros_efectivo,
           COALESCE((SELECT SUM(cb.monto) FROM dbo.Cobro cb JOIN dbo.Venta v ON v.id_venta=cb.id_venta JOIN dbo.MedioPago mp ON mp.id_medio=cb.id_medio WHERE cb.id_sesion=s.id_sesion AND v.estado<>N'Anulada' AND mp.tipo<>N'Efectivo'),0) AS cobros_no_efectivo,
           COALESCE((SELECT SUM(m.monto) FROM dbo.MovimientoCaja m WHERE m.id_sesion=s.id_sesion AND m.tipo=N'Ingreso' AND m.estado=N'Activo'),0) AS ingresos,
           COALESCE((SELECT SUM(m.monto) FROM dbo.MovimientoCaja m WHERE m.id_sesion=s.id_sesion AND m.tipo=N'Egreso' AND m.estado=N'Activo'),0) AS egresos
    FROM dbo.SesionCaja s
    JOIN dbo.Caja c ON c.id_caja=s.id_caja
    JOIN dbo.Usuario u ON u.id_usuario=s.id_usuario
    WHERE s.id_sesion=@id_sesion;

    EXEC dbo.usp_SesionCaja_ResumenMedios @id_sesion=@id_sesion, @id_usuario_consulta=@id_usuario_consulta;
END;
GO

