USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Migración 022 - TES-02: reportes de caja y movimientos bancarios
    - Reportes: usp_Reporte_CajaDiario, usp_Reporte_DiferenciasCaja, usp_Reporte_ResumenMediosPago
    - MovimientoBancario: tabla + registrar/anular/conciliar/desconciliar/listar
    - Depósito desde caja: egreso en sesión Abierta + movimiento bancario en una transacción
    - Cuenta deshabilitada no admite movimientos nuevos
    - Compatibilidad: objetos nuevos; no modifica firmas existentes de otros módulos.
*/
IF OBJECT_ID(N'dbo.MovimientoBancario', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MovimientoBancario (
        id_movimiento INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MovimientoBancario PRIMARY KEY,
        id_cuenta INT NOT NULL CONSTRAINT FK_MovBancario_Cuenta FOREIGN KEY REFERENCES dbo.CuentaBancaria(id_cuenta),
        fecha DATETIME2(0) NOT NULL CONSTRAINT DF_MovBancario_fecha DEFAULT SYSDATETIME(),
        tipo NVARCHAR(15) NOT NULL,
        monto DECIMAL(14,2) NOT NULL,
        referencia NVARCHAR(60) NULL,
        id_sesion INT NULL CONSTRAINT FK_MovBancario_Sesion FOREIGN KEY REFERENCES dbo.SesionCaja(id_sesion),
        id_movimiento_caja INT NULL CONSTRAINT FK_MovBancario_MovCaja FOREIGN KEY REFERENCES dbo.MovimientoCaja(id_movimiento),
        conciliado BIT NOT NULL CONSTRAINT DF_MovBancario_conciliado DEFAULT 0,
        estado NVARCHAR(10) NOT NULL CONSTRAINT DF_MovBancario_estado DEFAULT N'Activo',
        id_usuario_registro INT NOT NULL CONSTRAINT FK_MovBancario_UsuarioReg FOREIGN KEY REFERENCES dbo.Usuario(id_usuario),
        id_usuario_anulacion INT NULL CONSTRAINT FK_MovBancario_UsuarioAnul FOREIGN KEY REFERENCES dbo.Usuario(id_usuario),
        fecha_anulacion DATETIME2(0) NULL,
        motivo_anulacion NVARCHAR(200) NULL,
        CONSTRAINT CK_MovBancario_tipo CHECK (tipo IN (N'Depósito',N'Retiro',N'Comisión',N'Transferencia',N'Ajuste')),
        CONSTRAINT CK_MovBancario_estado CHECK (estado IN (N'Activo',N'Anulado')),
        CONSTRAINT CK_MovBancario_monto CHECK (monto > 0)
    );
END;
GO
IF COL_LENGTH(N'dbo.MovimientoBancario', N'id_movimiento_caja') IS NULL
    ALTER TABLE dbo.MovimientoBancario ADD id_movimiento_caja INT NULL CONSTRAINT FK_MovBancario_MovCaja2 FOREIGN KEY REFERENCES dbo.MovimientoCaja(id_movimiento);
GO

CREATE OR ALTER PROCEDURE dbo.usp_Reporte_CajaDiario
    @desde DATE, @hasta DATE, @id_caja INT = NULL, @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar reportes de caja.', 1;
    IF @desde IS NULL OR @hasta IS NULL THROW 50001, N'El rango de fechas es obligatorio.', 1;
    IF @desde > @hasta THROW 50001, N'La fecha desde no puede ser mayor que hasta.', 1;
    DECLARE @es_gestor BIT = CASE WHEN dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 1 THEN 1 ELSE 0 END;
    DECLARE @has_estado BIT = CASE WHEN COL_LENGTH(N'dbo.MovimientoCaja', N'estado') IS NULL THEN 0 ELSE 1 END;
    DECLARE @cond_mov NVARCHAR(200) = CASE WHEN @has_estado=1 THEN N' AND m.estado=N''Activo''' ELSE N'' END;

    DECLARE @sql NVARCHAR(MAX) = N'
    ;WITH base AS (
        SELECT s.id_sesion, CAST(s.apertura AS DATE) AS dia, s.id_caja, c.nombre AS caja,
               s.id_usuario, u.nombre AS cajero, s.estado, s.saldo_inicial, s.saldo_final, s.diferencia
        FROM dbo.SesionCaja s
        JOIN dbo.Caja c ON c.id_caja = s.id_caja
        JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
        WHERE CAST(s.apertura AS DATE) BETWEEN @desde AND @hasta
          AND (@id_caja IS NULL OR s.id_caja = @id_caja)
          AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    ), cobros AS (
        SELECT cb.id_sesion, mp.id_medio, mp.nombre AS medio, mp.tipo AS tipo_medio,
               SUM(CASE WHEN v.estado <> N''Anulada'' THEN cb.monto ELSE 0 END) AS total,
               SUM(CASE WHEN v.estado = N''Anulada'' THEN cb.monto ELSE 0 END) AS total_anulado
        FROM dbo.Cobro cb
        JOIN dbo.Venta v ON v.id_venta = cb.id_venta
        JOIN dbo.MedioPago mp ON mp.id_medio = cb.id_medio
        JOIN base b ON b.id_sesion = cb.id_sesion
        GROUP BY cb.id_sesion, mp.id_medio, mp.nombre, mp.tipo
    ), movs AS (
        SELECT m.id_sesion,
               SUM(CASE WHEN m.tipo=N''Ingreso''' + @cond_mov + N' THEN m.monto ELSE 0 END) AS ingresos,
               SUM(CASE WHEN m.tipo=N''Egreso''' + @cond_mov + N' THEN m.monto ELSE 0 END) AS egresos
        FROM dbo.MovimientoCaja m
        JOIN base b ON b.id_sesion = m.id_sesion
        GROUP BY m.id_sesion
    )
    SELECT b.dia, b.id_caja, b.caja,
           COUNT(DISTINCT b.id_sesion) AS sesiones,
           COALESCE(SUM(ISNULL(m.ingresos,0)),0) AS ingresos,
           COALESCE(SUM(ISNULL(m.egresos,0)),0) AS egresos,
           COALESCE(SUM(CASE WHEN b.estado=N''Cerrada'' THEN ISNULL(b.diferencia,0) ELSE 0 END),0) AS diferencias,
           COALESCE(SUM(CASE WHEN b.estado=N''Cerrada'' THEN ISNULL(b.saldo_final,0) ELSE 0 END),0) AS saldo_cerrado
    FROM base b
    LEFT JOIN movs m ON m.id_sesion = b.id_sesion
    GROUP BY b.dia, b.id_caja, b.caja
    ORDER BY b.dia DESC, b.caja;

    ;WITH base AS (
        SELECT s.id_sesion, CAST(s.apertura AS DATE) AS dia, s.id_caja, c.nombre AS caja,
               s.id_usuario
        FROM dbo.SesionCaja s
        JOIN dbo.Caja c ON c.id_caja = s.id_caja
        WHERE CAST(s.apertura AS DATE) BETWEEN @desde AND @hasta
          AND (@id_caja IS NULL OR s.id_caja = @id_caja)
          AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    ), cobros AS (
        SELECT cb.id_sesion, mp.id_medio, mp.nombre AS medio, mp.tipo AS tipo_medio,
               SUM(CASE WHEN v.estado <> N''Anulada'' THEN cb.monto ELSE 0 END) AS total,
               SUM(CASE WHEN v.estado = N''Anulada'' THEN cb.monto ELSE 0 END) AS total_anulado
        FROM dbo.Cobro cb
        JOIN dbo.Venta v ON v.id_venta = cb.id_venta
        JOIN dbo.MedioPago mp ON mp.id_medio = cb.id_medio
        JOIN base b ON b.id_sesion = cb.id_sesion
        GROUP BY cb.id_sesion, mp.id_medio, mp.nombre, mp.tipo
    )
    SELECT b.dia, b.id_caja, b.caja, cb.id_medio, cb.medio, cb.tipo_medio,
           SUM(cb.total) AS total, SUM(cb.total_anulado) AS total_anulado
    FROM base b
    JOIN cobros cb ON cb.id_sesion = b.id_sesion
    GROUP BY b.dia, b.id_caja, b.caja, cb.id_medio, cb.medio, cb.tipo_medio
    ORDER BY b.dia DESC, b.caja, cb.medio;';

    EXEC sp_executesql @sql,
        N'@desde DATE, @hasta DATE, @id_caja INT, @id_usuario_consulta INT, @es_gestor BIT',
        @desde=@desde, @hasta=@hasta, @id_caja=@id_caja, @id_usuario_consulta=@id_usuario_consulta, @es_gestor=@es_gestor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Reporte_DiferenciasCaja
    @desde DATE, @hasta DATE, @id_usuario INT = NULL, @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar reportes de caja.', 1;
    IF @desde IS NULL OR @hasta IS NULL THROW 50001, N'El rango de fechas es obligatorio.', 1;
    IF @desde > @hasta THROW 50001, N'La fecha desde no puede ser mayor que hasta.', 1;
    DECLARE @es_gestor BIT = CASE WHEN dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 1 THEN 1 ELSE 0 END;
    IF @es_gestor = 0 SET @id_usuario = @id_usuario_consulta;

    SELECT s.id_sesion, s.id_caja, c.nombre AS caja, s.id_usuario, u.nombre AS cajero,
           s.apertura, s.cierre, s.saldo_inicial, s.saldo_final, s.diferencia,
           dbo.fn_SaldoEsperadoCaja(s.id_sesion) AS saldo_esperado,
           COALESCE(h.referencia, N'') AS explicacion
    FROM dbo.SesionCaja s
    JOIN dbo.Caja c ON c.id_caja = s.id_caja
    JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
    OUTER APPLY (
        SELECT TOP 1 ha.referencia
        FROM dbo.HistorialActividad ha
        WHERE ha.modulo = N'Caja' AND ha.accion = N'Diferencia de caja'
          AND ha.referencia IS NOT NULL
          AND ha.id_usuario = s.id_usuario
          AND ha.fecha_hora >= s.apertura AND ha.fecha_hora <= ISNULL(s.cierre, SYSDATETIME())
        ORDER BY ha.id_historial DESC
    ) h
    WHERE s.estado = N'Cerrada'
      AND CAST(s.cierre AS DATE) BETWEEN @desde AND @hasta
      AND ISNULL(s.diferencia,0) <> 0
      AND (@id_usuario IS NULL OR s.id_usuario = @id_usuario)
      AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    ORDER BY s.cierre DESC, s.id_sesion DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Reporte_ResumenMediosPago
    @desde DATE, @hasta DATE, @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar reportes de caja.', 1;
    IF @desde IS NULL OR @hasta IS NULL THROW 50001, N'El rango de fechas es obligatorio.', 1;
    IF @desde > @hasta THROW 50001, N'La fecha desde no puede ser mayor que hasta.', 1;
    DECLARE @es_gestor BIT = CASE WHEN dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 1 THEN 1 ELSE 0 END;

    SELECT mp.id_medio, mp.nombre AS medio, mp.tipo AS tipo_medio,
           COUNT(cb.id_cobro) AS cantidad_cobros,
           SUM(CASE WHEN v.estado <> N'Anulada' THEN cb.monto ELSE 0 END) AS total,
           SUM(CASE WHEN v.estado = N'Anulada' THEN cb.monto ELSE 0 END) AS total_anulado
    FROM dbo.Cobro cb
    JOIN dbo.Venta v ON v.id_venta = cb.id_venta
    JOIN dbo.MedioPago mp ON mp.id_medio = cb.id_medio
    JOIN dbo.SesionCaja s ON s.id_sesion = cb.id_sesion
    WHERE CAST(ISNULL(cb.fecha, v.fecha) AS DATE) BETWEEN @desde AND @hasta
      AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    GROUP BY mp.id_medio, mp.nombre, mp.tipo
    ORDER BY total DESC, mp.nombre;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Registrar
    @id_cuenta INT, @tipo NVARCHAR(15), @monto DECIMAL(14,2),
    @referencia NVARCHAR(60) = NULL, @fecha DATETIME2(0) = NULL,
    @id_sesion INT = NULL, @id_movimiento_caja INT = NULL, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF @tipo NOT IN (N'Depósito',N'Retiro',N'Comisión',N'Transferencia',N'Ajuste')
        THROW 50001, N'El tipo de movimiento bancario no es válido.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @fecha IS NULL SET @fecha = SYSDATETIME();

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MovBancario_Registrar';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @estado_cb NVARCHAR(10);
    SELECT @estado_cb = estado FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE id_cuenta = @id_cuenta;
    IF @estado_cb IS NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria no existe.', 1;
    END
    IF @estado_cb <> N'Activa'
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria está deshabilitada y no admite movimientos nuevos.', 1;
    END

    INSERT dbo.MovimientoBancario(id_cuenta,fecha,tipo,monto,referencia,id_sesion,id_movimiento_caja,conciliado,estado,id_usuario_registro)
    VALUES (@id_cuenta,@fecha,@tipo,@monto,NULLIF(LTRIM(RTRIM(@referencia)),N''),@id_sesion,@id_movimiento_caja,0,N'Activo',@id_usuario);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Movimiento bancario registrado', @id;
    IF @tran_iniciada = 1 COMMIT;
    SELECT @id AS id_movimiento;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_DepositoDesdeCaja
    @id_cuenta INT, @id_sesion INT, @monto DECIMAL(14,2),
    @referencia NVARCHAR(60) = NULL, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MovBancario_DepCaja';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @estado_cb NVARCHAR(10), @ses_estado NVARCHAR(10), @ses_usuario INT;
    SELECT @estado_cb = estado FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE id_cuenta = @id_cuenta;
    IF @estado_cb IS NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria no existe.', 1;
    END
    IF @estado_cb <> N'Activa'
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria está deshabilitada y no admite movimientos nuevos.', 1;
    END
    SELECT @ses_estado = estado, @ses_usuario = id_usuario FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK) WHERE id_sesion = @id_sesion;
    IF @ses_estado IS NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La sesión de caja no existe.', 1;
    END
    IF @ses_estado <> N'Abierta'
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La sesión de caja no está abierta.', 1;
    END

    DECLARE @saldo DECIMAL(14,2) = dbo.fn_SaldoEsperadoCaja(@id_sesion);
    IF @monto > @saldo
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El depósito supera el efectivo disponible en caja.', 1;
    END

    DECLARE @concepto NVARCHAR(200) = LEFT(CONCAT(N'Depósito bancario cuenta ', @id_cuenta, CASE WHEN NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THEN N'' ELSE CONCAT(N' ref ', LTRIM(RTRIM(@referencia))) END),200);
    DECLARE @has_estado_mc BIT = CASE WHEN COL_LENGTH(N'dbo.MovimientoCaja', N'estado') IS NULL THEN 0 ELSE 1 END;
    DECLARE @has_usr_mc BIT = CASE WHEN COL_LENGTH(N'dbo.MovimientoCaja', N'id_usuario_registro') IS NULL THEN 0 ELSE 1 END;
    DECLARE @sql NVARCHAR(MAX) = N'INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto'
        + CASE WHEN @has_usr_mc=1 THEN N',id_usuario_registro' ELSE N'' END
        + CASE WHEN @has_estado_mc=1 THEN N',estado' ELSE N'' END
        + N') VALUES (@id_sesion, N''Egreso'', @monto, @concepto'
        + CASE WHEN @has_usr_mc=1 THEN N', @id_usuario' ELSE N'' END
        + CASE WHEN @has_estado_mc=1 THEN N', N''Activo''' ELSE N'' END
        + N'); SET @id_mov_caja_out = SCOPE_IDENTITY();';
    DECLARE @id_mov_caja INT;
    EXEC sp_executesql @sql,
        N'@id_sesion INT, @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT, @id_mov_caja_out INT OUTPUT',
        @id_sesion=@id_sesion, @monto=@monto, @concepto=@concepto, @id_usuario=@id_usuario, @id_mov_caja_out=@id_mov_caja OUTPUT;

    INSERT dbo.MovimientoBancario(id_cuenta,fecha,tipo,monto,referencia,id_sesion,id_movimiento_caja,conciliado,estado,id_usuario_registro)
    VALUES (@id_cuenta, SYSDATETIME(), N'Depósito', @monto, NULLIF(LTRIM(RTRIM(@referencia)),N''), @id_sesion, @id_mov_caja, 0, N'Activo', @id_usuario);
    DECLARE @id_mov_banc INT = SCOPE_IDENTITY();

    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Depósito bancario desde caja', @id_mov_banc;
    IF @tran_iniciada = 1 COMMIT;
    SELECT @id_mov_banc AS id_movimiento, @id_mov_caja AS id_movimiento_caja;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Anular
    @id_movimiento INT, @motivo NVARCHAR(200), @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)), N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MovBancario_Anular';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @estado NVARCHAR(10), @id_mov_caja INT, @id_sesion INT;
    SELECT @estado=estado, @id_mov_caja=id_movimiento_caja, @id_sesion=id_sesion
    FROM dbo.MovimientoBancario WITH (UPDLOCK, HOLDLOCK) WHERE id_movimiento=@id_movimiento;
    IF @estado IS NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El movimiento bancario no existe.', 1;
    END
    IF @estado = N'Anulado'
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El movimiento bancario ya está anulado.', 1;
    END
    IF @id_mov_caja IS NOT NULL
    BEGIN
        DECLARE @sesEstado NVARCHAR(10);
        SELECT @sesEstado=s.estado
        FROM dbo.MovimientoCaja m JOIN dbo.SesionCaja s ON s.id_sesion=m.id_sesion
        WHERE m.id_movimiento=@id_mov_caja;
        IF @sesEstado <> N'Abierta'
        BEGIN
            IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
            THROW 50001, N'No se puede anular: la sesión de caja asociada no está abierta.', 1;
        END
        IF COL_LENGTH(N'dbo.MovimientoCaja', N'estado') IS NOT NULL
        BEGIN
            DECLARE @sql_an NVARCHAR(MAX) = N'UPDATE dbo.MovimientoCaja SET estado=N''Anulado'', anulado_por=@id_usuario, fecha_anulacion=SYSDATETIME(), motivo_anulacion=@motivo WHERE id_movimiento=@id_mov_caja AND (estado IS NULL OR estado=N''Activo'')';
            EXEC sp_executesql @sql_an, N'@id_usuario INT, @motivo NVARCHAR(200), @id_mov_caja INT', @id_usuario=@id_usuario, @motivo=@motivo, @id_mov_caja=@id_mov_caja;
        END
    END
    UPDATE dbo.MovimientoBancario
    SET estado=N'Anulado', id_usuario_anulacion=@id_usuario, fecha_anulacion=SYSDATETIME(), motivo_anulacion=@motivo
    WHERE id_movimiento=@id_movimiento;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Movimiento bancario anulado', @id_movimiento;
    IF @tran_iniciada=1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Conciliar
    @id_movimiento INT, @conciliar BIT, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    DECLARE @estado NVARCHAR(10);
    SELECT @estado=estado FROM dbo.MovimientoBancario WITH (UPDLOCK, HOLDLOCK) WHERE id_movimiento=@id_movimiento;
    IF @estado IS NULL THROW 50001, N'El movimiento bancario no existe.', 1;
    IF @estado = N'Anulado' THROW 50001, N'No se puede conciliar un movimiento bancario anulado.', 1;
    UPDATE dbo.MovimientoBancario SET conciliado = CASE WHEN @conciliar=1 THEN 1 ELSE 0 END WHERE id_movimiento=@id_movimiento;
    DECLARE @accion NVARCHAR(100) = CASE WHEN @conciliar=1 THEN N'Movimiento bancario conciliado' ELSE N'Movimiento bancario desconciliado' END;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', @accion, @id_movimiento;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Listar
    @id_cuenta INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @tipo NVARCHAR(15) = NULL,
    @estado NVARCHAR(10) = NULL, @conciliado BIT = NULL, @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR') = 0
        AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar movimientos bancarios.', 1;
    IF @desde IS NOT NULL AND @hasta IS NOT NULL AND @desde > @hasta
        THROW 50001, N'La fecha desde no puede ser mayor que hasta.', 1;

    SELECT mb.id_movimiento, mb.id_cuenta, cb.banco, cb.numero AS cuenta_numero, cb.moneda,
           mb.fecha, mb.tipo, mb.monto, mb.referencia, mb.id_sesion, mb.id_movimiento_caja,
           mb.conciliado, mb.estado, mb.id_usuario_registro, ur.nombre AS usuario_registro,
           mb.id_usuario_anulacion, ua.nombre AS usuario_anulacion, mb.fecha_anulacion, mb.motivo_anulacion
    FROM dbo.MovimientoBancario mb
    JOIN dbo.CuentaBancaria cb ON cb.id_cuenta = mb.id_cuenta
    JOIN dbo.Usuario ur ON ur.id_usuario = mb.id_usuario_registro
    LEFT JOIN dbo.Usuario ua ON ua.id_usuario = mb.id_usuario_anulacion
    WHERE (@id_cuenta IS NULL OR mb.id_cuenta=@id_cuenta)
      AND (@desde IS NULL OR CAST(mb.fecha AS DATE) >= @desde)
      AND (@hasta IS NULL OR CAST(mb.fecha AS DATE) <= @hasta)
      AND (@tipo IS NULL OR mb.tipo=@tipo)
      AND (@estado IS NULL OR mb.estado=@estado)
      AND (@conciliado IS NULL OR mb.conciliado=@conciliado)
    ORDER BY mb.fecha DESC, mb.id_movimiento DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Saldo
    @id_cuenta INT, @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR') = 0
        AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar movimientos bancarios.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@id_cuenta)
        THROW 50001, N'La cuenta bancaria no existe.', 1;
    SELECT
        COALESCE(SUM(CASE WHEN tipo IN (N'Depósito',N'Ajuste') THEN monto ELSE 0 END),0)
      - COALESCE(SUM(CASE WHEN tipo IN (N'Retiro',N'Comisión',N'Transferencia') THEN monto ELSE 0 END),0) AS saldo
    FROM dbo.MovimientoBancario
    WHERE id_cuenta=@id_cuenta AND estado=N'Activo';
END;
GO
