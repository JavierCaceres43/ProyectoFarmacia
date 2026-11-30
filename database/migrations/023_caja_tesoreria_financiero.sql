USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Migración 023 - CAJA/TESORERÍA: consistencia financiera esencial
    - Saldo inicial de cuenta bancaria y saldos por cuenta correctos.
    - Transferencias entre cuentas propias con dos piernas atómicas; no se
      contabilizan porque no existe regla contable aprobada para ellas.
    - El saldo esperado de caja solo incluye cobros en efectivo.
    - Depósito desde caja solo sobre la sesión abierta del propio usuario.
    - Cierre forzado visible en el reporte de diferencias.
    - Conciliación y apertura de sesión con bloqueo/transacción explícita.
    No modifica 019, 020, 021, 022 ni database/install. Firma de los SP
    existentes intacta; solo se agregan parámetros opcionales al final.
*/
IF COL_LENGTH(N'dbo.CuentaBancaria', N'saldo_inicial') IS NULL
    ALTER TABLE dbo.CuentaBancaria ADD saldo_inicial DECIMAL(14,2) NOT NULL
        CONSTRAINT DF_CuentaBancaria_saldo_inicial DEFAULT 0;
GO
IF COL_LENGTH(N'dbo.MovimientoBancario', N'id_cuenta_origen') IS NULL
    ALTER TABLE dbo.MovimientoBancario ADD id_cuenta_origen INT NULL
        CONSTRAINT FK_MovBancario_CuentaOrigen FOREIGN KEY REFERENCES dbo.CuentaBancaria(id_cuenta);
GO
IF COL_LENGTH(N'dbo.MovimientoBancario', N'id_cuenta_destino') IS NULL
    ALTER TABLE dbo.MovimientoBancario ADD id_cuenta_destino INT NULL
        CONSTRAINT FK_MovBancario_CuentaDestino FOREIGN KEY REFERENCES dbo.CuentaBancaria(id_cuenta);
GO
IF COL_LENGTH(N'dbo.MovimientoBancario', N'id_grupo_transferencia') IS NULL
    ALTER TABLE dbo.MovimientoBancario ADD id_grupo_transferencia UNIQUEIDENTIFIER NULL;
GO
IF NOT EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE name = N'CK_MovBancario_Transferencia'
      AND parent_object_id = OBJECT_ID(N'dbo.MovimientoBancario')
)
    ALTER TABLE dbo.MovimientoBancario WITH NOCHECK
        ADD CONSTRAINT CK_MovBancario_Transferencia CHECK (
            (tipo <> N'Transferencia' OR id_cuenta_origen IS NOT NULL OR id_cuenta_destino IS NOT NULL)
            AND NOT (id_cuenta_origen IS NOT NULL AND id_cuenta_destino IS NOT NULL)
        );
GO

-- ============ Saldo esperado de caja: solo efectivo ============
CREATE OR ALTER FUNCTION dbo.fn_SaldoEsperadoCaja(@id_sesion INT)
RETURNS DECIMAL(14,2) AS
BEGIN
    RETURN (SELECT s.saldo_inicial
        + COALESCE((SELECT SUM(c.monto)
            FROM dbo.Cobro c
            JOIN dbo.Venta v ON v.id_venta = c.id_venta
            JOIN dbo.MedioPago mp ON mp.id_medio = c.id_medio
            WHERE c.id_sesion = s.id_sesion
              AND v.estado <> N'Anulada'
              AND mp.tipo = N'Efectivo'),0)
        + COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja
            WHERE id_sesion = s.id_sesion AND tipo = N'Ingreso' AND estado = N'Activo'),0)
        - COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja
            WHERE id_sesion = s.id_sesion AND tipo = N'Egreso' AND estado = N'Activo'),0)
        FROM dbo.SesionCaja s WHERE s.id_sesion = @id_sesion);
END;
GO

-- ============ Apertura de sesión: bloqueo también sobre SesionCaja ============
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
            IF EXISTS (SELECT 1 FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK)
                       WHERE id_caja = @id_caja AND estado = N'Abierta')
                THROW 50001, N'La caja ya tiene una sesión abierta.', 1;
            IF EXISTS (SELECT 1 FROM dbo.SesionCaja WITH (UPDLOCK, HOLDLOCK)
                       WHERE id_usuario = @id_usuario AND estado = N'Abierta')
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

-- ============ Cuenta bancaria: saldo inicial ============
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Registrar
    @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3),
    @id_cuenta_contable INT, @id_usuario INT, @saldo_inicial DECIMAL(14,2) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @saldo_inicial IS NULL SET @saldo_inicial = 0;
    IF @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_CuentaBancaria_Registrar';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @lock INT;
    EXEC @lock = sys.sp_getapplock
        @Resource = N'MedioPago_CuentaBancaria',
        @LockMode = N'Exclusive',
        @LockOwner = N'Transaction',
        @LockTimeout = 10000;
    IF @lock < 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN;
        ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se pudo obtener el bloqueo para gestionar medios de pago y cuentas bancarias.', 1;
    END

    IF NULLIF(LTRIM(RTRIM(@banco)), N'') IS NULL OR LEN(LTRIM(RTRIM(@banco))) > 80
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El banco es obligatorio y no debe exceder 80 caracteres.', 1;
    END
    IF NULLIF(LTRIM(RTRIM(@numero)), N'') IS NULL OR LEN(LTRIM(RTRIM(@numero))) > 30
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El número de cuenta es obligatorio y no debe exceder 30 caracteres.', 1;
    END
    SET @banco = LTRIM(RTRIM(@banco));
    SET @numero = LTRIM(RTRIM(@numero));
    SET @moneda = UPPER(LTRIM(RTRIM(@moneda)));
    IF @moneda NOT IN (N'BOB',N'USD')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La moneda debe ser BOB o USD.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE banco = @banco AND numero = @numero)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'Esa cuenta bancaria ya está registrada.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WITH (HOLDLOCK) WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    END

    INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable,saldo_inicial)
    VALUES (@banco,@numero,@moneda,@id_cuenta_contable,@saldo_inicial);
    SELECT SCOPE_IDENTITY() AS id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Modificar
    @id_cuenta INT, @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3),
    @id_cuenta_contable INT, @id_usuario INT, @saldo_inicial DECIMAL(14,2) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @saldo_inicial IS NOT NULL AND @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_CuentaBancaria_Modificar';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @lock INT;
    EXEC @lock = sys.sp_getapplock
        @Resource = N'MedioPago_CuentaBancaria',
        @LockMode = N'Exclusive',
        @LockOwner = N'Transaction',
        @LockTimeout = 10000;
    IF @lock < 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN;
        ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se pudo obtener el bloqueo para gestionar medios de pago y cuentas bancarias.', 1;
    END

    DECLARE @cb_estado NVARCHAR(20);
    SELECT @cb_estado = estado
    FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
    WHERE id_cuenta = @id_cuenta;
    IF @cb_estado IS NULL
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria no existe.', 1;
    END
    IF NULLIF(LTRIM(RTRIM(@banco)), N'') IS NULL OR LEN(LTRIM(RTRIM(@banco))) > 80
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El banco es obligatorio y no debe exceder 80 caracteres.', 1;
    END
    IF NULLIF(LTRIM(RTRIM(@numero)), N'') IS NULL OR LEN(LTRIM(RTRIM(@numero))) > 30
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El número de cuenta es obligatorio y no debe exceder 30 caracteres.', 1;
    END
    SET @banco = LTRIM(RTRIM(@banco));
    SET @numero = LTRIM(RTRIM(@numero));
    SET @moneda = UPPER(LTRIM(RTRIM(@moneda)));
    IF @moneda NOT IN (N'BOB',N'USD')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La moneda debe ser BOB o USD.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE banco = @banco AND numero = @numero AND id_cuenta <> @id_cuenta)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'Esa cuenta bancaria ya está registrada.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WITH (HOLDLOCK) WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    END

    UPDATE dbo.CuentaBancaria
    SET banco = @banco, numero = @numero, moneda = @moneda, id_cuenta_contable = @id_cuenta_contable,
        saldo_inicial = CASE WHEN @saldo_inicial IS NULL THEN saldo_inicial ELSE @saldo_inicial END
    WHERE id_cuenta = @id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Listar
    @id_usuario_consulta INT, @busqueda NVARCHAR(80) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar cuentas bancarias.', 1;
    SET @busqueda = NULLIF(LTRIM(RTRIM(@busqueda)), N'');
    SELECT cb.id_cuenta, cb.banco, cb.numero, cb.moneda, cb.estado, cb.id_cuenta_contable,
           cc.codigo AS cuenta_codigo, cc.nombre AS cuenta_nombre
    FROM dbo.CuentaBancaria cb
    LEFT JOIN dbo.CuentaContable cc ON cc.id_cuenta = cb.id_cuenta_contable
    WHERE @busqueda IS NULL OR CHARINDEX(@busqueda, cb.banco) > 0 OR CHARINDEX(@busqueda, cb.numero) > 0 OR CHARINDEX(@busqueda, cb.moneda) > 0
    ORDER BY cb.banco, cb.numero;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Eliminar
    @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_CuentaBancaria_Eliminar';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @lock INT;
    EXEC @lock = sys.sp_getapplock
        @Resource = N'MedioPago_CuentaBancaria',
        @LockMode = N'Exclusive',
        @LockOwner = N'Transaction',
        @LockTimeout = 10000;
    IF @lock < 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN;
        ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se pudo obtener el bloqueo para gestionar medios de pago y cuentas bancarias.', 1;
    END

    DECLARE @cb_estado NVARCHAR(20);
    SELECT @cb_estado = estado
    FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
    WHERE id_cuenta = @id_cuenta;
    IF @cb_estado IS NULL
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta bancaria no existe.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WITH (HOLDLOCK) WHERE id_cuenta_bancaria = @id_cuenta)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede eliminar: la cuenta bancaria tiene medios de pago asociados.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.MovimientoBancario WITH (HOLDLOCK)
               WHERE id_cuenta = @id_cuenta OR id_cuenta_origen = @id_cuenta OR id_cuenta_destino = @id_cuenta)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede eliminar: la cuenta bancaria tiene movimientos asociados.', 1;
    END

    DELETE FROM dbo.CuentaBancaria WHERE id_cuenta = @id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

-- ============ Movimientos bancarios ============
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Registrar
    @id_cuenta INT, @tipo NVARCHAR(15), @monto DECIMAL(14,2),
    @referencia NVARCHAR(60) = NULL, @fecha DATETIME2(0) = NULL,
    @id_sesion INT = NULL, @id_movimiento_caja INT = NULL, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF @tipo = N'Transferencia'
        THROW 50001, N'Use usp_MovimientoBancario_Transferencia para registrar transferencias entre cuentas propias.', 1;
    IF @tipo NOT IN (N'Depósito',N'Retiro',N'Comisión',N'Ajuste')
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

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Transferencia
    @id_cuenta_origen INT, @id_cuenta_destino INT, @monto DECIMAL(14,2),
    @id_usuario INT, @referencia NVARCHAR(60) = NULL, @fecha DATETIME2(0) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF @id_cuenta_origen IS NULL OR @id_cuenta_destino IS NULL OR @id_cuenta_origen = @id_cuenta_destino
        THROW 50001, N'Las transferencias requieren dos cuentas propias distintas.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @fecha IS NULL SET @fecha = SYSDATETIME();

    DECLARE @primero INT = CASE WHEN @id_cuenta_origen < @id_cuenta_destino THEN @id_cuenta_origen ELSE @id_cuenta_destino END;
    DECLARE @segundo INT = CASE WHEN @id_cuenta_origen < @id_cuenta_destino THEN @id_cuenta_destino ELSE @id_cuenta_origen END;
    DECLARE @est1 NVARCHAR(10), @mon1 NVARCHAR(3), @est2 NVARCHAR(10), @mon2 NVARCHAR(3);

    BEGIN TRAN;
        -- Orden determinista de bloqueo para evitar intercalaciones en transferencias opuestas.
        SELECT @est1 = estado, @mon1 = moneda FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE id_cuenta = @primero;
        SELECT @est2 = estado, @mon2 = moneda FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK) WHERE id_cuenta = @segundo;
        DECLARE @est_origen NVARCHAR(10) = CASE WHEN @id_cuenta_origen = @primero THEN @est1 ELSE @est2 END;
        DECLARE @est_destino NVARCHAR(10) = CASE WHEN @id_cuenta_destino = @primero THEN @est1 ELSE @est2 END;
        DECLARE @mon_origen NVARCHAR(3) = CASE WHEN @id_cuenta_origen = @primero THEN @mon1 ELSE @mon2 END;
        DECLARE @mon_destino NVARCHAR(3) = CASE WHEN @id_cuenta_destino = @primero THEN @mon1 ELSE @mon2 END;
        IF @est_origen IS NULL OR @est_destino IS NULL
            THROW 50001, N'La cuenta bancaria de origen o destino no existe.', 1;
        IF @est_origen <> N'Activa' OR @est_destino <> N'Activa'
            THROW 50001, N'Las cuentas de origen y destino deben estar activas.', 1;
        IF @mon_origen <> @mon_destino
            THROW 50001, N'Las transferencias entre cuentas de distinta moneda requieren una regla de cambio no definida.', 1;

        DECLARE @grupo UNIQUEIDENTIFIER = NEWID();
        DECLARE @ref NVARCHAR(60) = NULLIF(LTRIM(RTRIM(@referencia)), N'');

        INSERT dbo.MovimientoBancario(id_cuenta,fecha,tipo,monto,referencia,conciliado,estado,id_usuario_registro,id_cuenta_destino,id_grupo_transferencia)
        VALUES (@id_cuenta_origen,@fecha,N'Transferencia',@monto,@ref,0,N'Activo',@id_usuario,@id_cuenta_destino,@grupo);
        DECLARE @id_salida INT = SCOPE_IDENTITY();

        INSERT dbo.MovimientoBancario(id_cuenta,fecha,tipo,monto,referencia,conciliado,estado,id_usuario_registro,id_cuenta_origen,id_grupo_transferencia)
        VALUES (@id_cuenta_destino,@fecha,N'Transferencia',@monto,@ref,0,N'Activo',@id_usuario,@id_cuenta_origen,@grupo);
        DECLARE @id_entrada INT = SCOPE_IDENTITY();

        DECLARE @ref_historial NVARCHAR(36) = CONVERT(NVARCHAR(36), @grupo);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Transferencia bancaria registrada', @ref_historial;
    COMMIT;
    SELECT @id_salida AS id_salida, @id_entrada AS id_entrada, @grupo AS id_grupo_transferencia;
END;
GO

-- ============ Reporte diario: SQL estático (sin sp_executesql) ============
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

    ;WITH base AS (
        SELECT s.id_sesion, CAST(s.apertura AS DATE) AS dia, s.id_caja, c.nombre AS caja,
               s.id_usuario, u.nombre AS cajero, s.estado, s.saldo_inicial, s.saldo_final, s.diferencia
        FROM dbo.SesionCaja s
        JOIN dbo.Caja c ON c.id_caja = s.id_caja
        JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
        WHERE CAST(s.apertura AS DATE) BETWEEN @desde AND @hasta
          AND (@id_caja IS NULL OR s.id_caja = @id_caja)
          AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    ), movs AS (
        SELECT m.id_sesion,
               SUM(CASE WHEN m.tipo=N'Ingreso' AND m.estado=N'Activo' THEN m.monto ELSE 0 END) AS ingresos,
               SUM(CASE WHEN m.tipo=N'Egreso' AND m.estado=N'Activo' THEN m.monto ELSE 0 END) AS egresos
        FROM dbo.MovimientoCaja m
        JOIN base b ON b.id_sesion = m.id_sesion
        GROUP BY m.id_sesion
    )
    SELECT b.dia, b.id_caja, b.caja,
           COUNT(DISTINCT b.id_sesion) AS sesiones,
           COALESCE(SUM(ISNULL(m.ingresos,0)),0) AS ingresos,
           COALESCE(SUM(ISNULL(m.egresos,0)),0) AS egresos,
           COALESCE(SUM(CASE WHEN b.estado=N'Cerrada' THEN ISNULL(b.diferencia,0) ELSE 0 END),0) AS diferencias,
           COALESCE(SUM(CASE WHEN b.estado=N'Cerrada' THEN ISNULL(b.saldo_final,0) ELSE 0 END),0) AS saldo_cerrado
    FROM base b
    LEFT JOIN movs m ON m.id_sesion = b.id_sesion
    GROUP BY b.dia, b.id_caja, b.caja
    ORDER BY b.dia DESC, b.caja;

    ;WITH base AS (
        SELECT s.id_sesion, CAST(s.apertura AS DATE) AS dia, s.id_caja, c.nombre AS caja, s.id_usuario
        FROM dbo.SesionCaja s
        JOIN dbo.Caja c ON c.id_caja = s.id_caja
        WHERE CAST(s.apertura AS DATE) BETWEEN @desde AND @hasta
          AND (@id_caja IS NULL OR s.id_caja = @id_caja)
          AND (@es_gestor = 1 OR s.id_usuario = @id_usuario_consulta)
    ), cobros AS (
        SELECT cb.id_sesion, mp.id_medio, mp.nombre AS medio, mp.tipo AS tipo_medio,
               SUM(CASE WHEN v.estado <> N'Anulada' THEN cb.monto ELSE 0 END) AS total,
               SUM(CASE WHEN v.estado = N'Anulada' THEN cb.monto ELSE 0 END) AS total_anulado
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
    ORDER BY b.dia DESC, b.caja, cb.medio;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_DepositoDesdeCaja
    @id_cuenta INT, @id_sesion INT, @monto DECIMAL(14,2),
    @referencia NVARCHAR(60) = NULL, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        AND dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0
        THROW 50003, N'No tiene permiso para registrar depósitos desde caja.', 1;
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
    IF @ses_usuario IS NULL OR @ses_usuario <> @id_usuario
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La sesión de caja seleccionada pertenece a otro usuario.', 1;
    END

    DECLARE @saldo DECIMAL(14,2) = dbo.fn_SaldoEsperadoCaja(@id_sesion);
    IF @monto > @saldo
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El depósito supera el efectivo disponible en caja.', 1;
    END

    DECLARE @concepto NVARCHAR(200) = LEFT(CONCAT(N'Depósito bancario cuenta ', @id_cuenta, CASE WHEN NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THEN N'' ELSE CONCAT(N' ref ', LTRIM(RTRIM(@referencia))) END),200);
    DECLARE @id_mov_caja INT;
    INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto,id_usuario_registro,estado)
    VALUES (@id_sesion, N'Egreso', @monto, @concepto, @id_usuario, N'Activo');
    SET @id_mov_caja = SCOPE_IDENTITY();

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

    DECLARE @estado NVARCHAR(10), @id_mov_caja INT, @id_sesion INT, @grupo UNIQUEIDENTIFIER;
    SELECT @estado=estado, @id_mov_caja=id_movimiento_caja, @id_sesion=id_sesion, @grupo=id_grupo_transferencia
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
    IF @grupo IS NOT NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'Las transferencias no se anulan por separado; requieren una reversión autorizada.', 1;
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
        UPDATE dbo.MovimientoCaja
        SET estado=N'Anulado', anulado_por=@id_usuario, fecha_anulacion=SYSDATETIME(), motivo_anulacion=@motivo
        WHERE id_movimiento=@id_mov_caja AND (estado IS NULL OR estado=N'Activo');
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
    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MovBancario_Conciliar';
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    DECLARE @estado NVARCHAR(10);
    SELECT @estado=estado FROM dbo.MovimientoBancario WITH (UPDLOCK, HOLDLOCK) WHERE id_movimiento=@id_movimiento;
    IF @estado IS NULL
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El movimiento bancario no existe.', 1;
    END
    IF @estado = N'Anulado'
    BEGIN
        IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede conciliar un movimiento bancario anulado.', 1;
    END
    UPDATE dbo.MovimientoBancario SET conciliado = CASE WHEN @conciliar=1 THEN 1 ELSE 0 END WHERE id_movimiento=@id_movimiento;
    DECLARE @accion NVARCHAR(100) = CASE WHEN @conciliar=1 THEN N'Movimiento bancario conciliado' ELSE N'Movimiento bancario desconciliado' END;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', @accion, @id_movimiento;
    IF @tran_iniciada=1 COMMIT;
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
           mb.id_usuario_anulacion, ua.nombre AS usuario_anulacion, mb.fecha_anulacion, mb.motivo_anulacion,
           mb.id_cuenta_origen, mb.id_cuenta_destino, mb.id_grupo_transferencia, cb.saldo_inicial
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
    DECLARE @saldo_inicial DECIMAL(14,2);
    SELECT @saldo_inicial = saldo_inicial FROM dbo.CuentaBancaria WHERE id_cuenta=@id_cuenta;
    IF @saldo_inicial IS NULL THROW 50001, N'La cuenta bancaria no existe.', 1;
    SELECT @saldo_inicial + COALESCE(SUM(CASE
            WHEN tipo IN (N'Depósito',N'Ajuste') THEN monto
            WHEN tipo IN (N'Retiro',N'Comisión') THEN -monto
            WHEN tipo = N'Transferencia' THEN CASE
                WHEN id_cuenta_destino IS NOT NULL THEN -monto
                WHEN id_cuenta_origen IS NOT NULL THEN monto
                ELSE -monto END
            ELSE 0 END),0) AS saldo
    FROM dbo.MovimientoBancario
    WHERE id_cuenta=@id_cuenta AND estado=N'Activo';
END;
GO

-- ============ Panel de resumen financiero (un solo recordset) ============
CREATE OR ALTER PROCEDURE dbo.usp_ResumenFinanciero
    @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
        AND dbo.fn_TienePermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar el resumen financiero.', 1;

    SELECT N'Cuenta' AS tipo_registro,
           cb.id_cuenta AS id_registro,
           cb.banco AS nombre,
           cb.numero AS detalle,
           cb.moneda,
           cb.estado,
           cb.saldo_inicial,
           cb.saldo_inicial + COALESCE(SUM(CASE
               WHEN mb.tipo IN (N'Depósito',N'Ajuste') THEN mb.monto
               WHEN mb.tipo IN (N'Retiro',N'Comisión') THEN -mb.monto
               WHEN mb.tipo = N'Transferencia' THEN CASE
                   WHEN mb.id_cuenta_destino IS NOT NULL THEN -mb.monto
                   WHEN mb.id_cuenta_origen IS NOT NULL THEN mb.monto
                   ELSE -mb.monto END
               ELSE 0 END),0) AS saldo_actual,
           CAST(NULL AS DECIMAL(14,2)) AS saldo_esperado,
           COALESCE(SUM(CASE WHEN mb.conciliado=1 AND mb.estado=N'Activo' THEN 1 ELSE 0 END),0) AS movimientos_conciliados,
           SUM(CASE WHEN mb.estado=N'Activo' THEN 1 ELSE 0 END) AS movimientos_activos,
           CAST(NULL AS INT) AS id_sesion,
           CAST(NULL AS DATETIME2(0)) AS apertura,
           CAST(NULL AS DATETIME2(0)) AS cierre
    FROM dbo.CuentaBancaria cb
    LEFT JOIN dbo.MovimientoBancario mb ON mb.id_cuenta = cb.id_cuenta
    GROUP BY cb.id_cuenta, cb.banco, cb.numero, cb.moneda, cb.estado, cb.saldo_inicial

    UNION ALL

    SELECT N'Caja',
           c.id_caja,
           c.nombre,
           NULL,
           NULL,
           s.estado,
           s.saldo_inicial,
           NULL,
           dbo.fn_SaldoEsperadoCaja(s.id_sesion),
           NULL,
           NULL,
           s.id_sesion,
           s.apertura,
           s.cierre
    FROM dbo.Caja c
    LEFT JOIN dbo.SesionCaja s ON s.id_caja = c.id_caja AND s.estado = N'Abierta'
    WHERE c.estado = N'Activa'
    ORDER BY 1, 3;
END;
GO

-- ============ Reporte de diferencias: incluir cierre forzado ============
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
        WHERE ha.modulo = N'Caja' AND ha.accion IN (N'Diferencia de caja', N'Cierre forzado de caja')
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
