USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- CAJ-07: idempotencia para transferencia bancaria y depósito
-- desde caja. No modifica database/install/. Las firmas anteriores
-- se conservan: solo se agrega un parámetro opcional al final.
-- ============================================================
IF OBJECT_ID(N'dbo.MovimientoBancarioIdempotencia', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MovimientoBancarioIdempotencia (
        clave NVARCHAR(100) NOT NULL CONSTRAINT PK_MovBancarioIdempotencia PRIMARY KEY,
        tipo_operacion NVARCHAR(30) NOT NULL,
        id_movimiento INT NULL CONSTRAINT FK_MovBancIdem_Mov FOREIGN KEY REFERENCES dbo.MovimientoBancario(id_movimiento),
        id_movimiento_caja INT NULL CONSTRAINT FK_MovBancIdem_MovCaja FOREIGN KEY REFERENCES dbo.MovimientoCaja(id_movimiento),
        id_entrada INT NULL CONSTRAINT FK_MovBancIdem_Entrada FOREIGN KEY REFERENCES dbo.MovimientoBancario(id_movimiento),
        id_grupo UNIQUEIDENTIFIER NULL,
        fecha_registro DATETIME2(0) NOT NULL CONSTRAINT DF_MovBancIdem_fecha DEFAULT SYSDATETIME(),
        id_usuario INT NOT NULL CONSTRAINT FK_MovBancIdem_Usuario FOREIGN KEY REFERENCES dbo.Usuario(id_usuario)
    );
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_Transferencia
    @id_cuenta_origen INT, @id_cuenta_destino INT, @monto DECIMAL(14,2),
    @id_usuario INT, @referencia NVARCHAR(60) = NULL, @fecha DATETIME2(0) = NULL,
    @clave_idempotencia NVARCHAR(100) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar movimientos bancarios.', 1;
    IF @id_cuenta_origen IS NULL OR @id_cuenta_destino IS NULL OR @id_cuenta_origen = @id_cuenta_destino
        THROW 50001, N'Las transferencias requieren dos cuentas propias distintas.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @clave_idempotencia IS NOT NULL AND LEN(LTRIM(RTRIM(@clave_idempotencia))) = 0
        THROW 50001, N'La clave de idempotencia no puede estar vacía.', 1;
    IF @clave_idempotencia IS NOT NULL AND LEN(@clave_idempotencia) > 100
        THROW 50001, N'La clave de idempotencia no puede superar 100 caracteres.', 1;
    SET @clave_idempotencia = NULLIF(LTRIM(RTRIM(@clave_idempotencia)), N'');
    IF @fecha IS NULL SET @fecha = SYSDATETIME();

    DECLARE @primero INT = CASE WHEN @id_cuenta_origen < @id_cuenta_destino THEN @id_cuenta_origen ELSE @id_cuenta_destino END;
    DECLARE @segundo INT = CASE WHEN @id_cuenta_origen < @id_cuenta_destino THEN @id_cuenta_destino ELSE @id_cuenta_origen END;
    DECLARE @est1 NVARCHAR(10), @mon1 NVARCHAR(3), @est2 NVARCHAR(10), @mon2 NVARCHAR(3);
    DECLARE @op_existente NVARCHAR(30), @salida_existente INT, @entrada_existente INT, @grupo_existente UNIQUEIDENTIFIER;

    BEGIN TRAN;
        IF @clave_idempotencia IS NOT NULL
        BEGIN
            SELECT @op_existente = tipo_operacion, @salida_existente = id_movimiento,
                   @entrada_existente = id_entrada, @grupo_existente = id_grupo
            FROM dbo.MovimientoBancarioIdempotencia WITH (UPDLOCK, HOLDLOCK)
            WHERE clave = @clave_idempotencia;
            IF @op_existente IS NOT NULL
            BEGIN
                IF @op_existente <> N'Transferencia'
                    THROW 50001, N'La clave de idempotencia ya se usó para otra operación.', 1;
                COMMIT;
                SELECT @salida_existente AS id_salida, @entrada_existente AS id_entrada,
                       @grupo_existente AS id_grupo_transferencia, CAST(1 AS BIT) AS reutilizado;
                RETURN;
            END
        END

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

        IF @clave_idempotencia IS NOT NULL
            INSERT dbo.MovimientoBancarioIdempotencia(clave,tipo_operacion,id_movimiento,id_entrada,id_grupo,id_usuario)
            VALUES (@clave_idempotencia,N'Transferencia',@id_salida,@id_entrada,@grupo,@id_usuario);

        DECLARE @ref_historial NVARCHAR(36) = CONVERT(NVARCHAR(36), @grupo);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Transferencia bancaria registrada', @ref_historial;
    COMMIT;
    -- Sin clave se conserva el resultset histórico de 3 columnas (INSERT ... EXEC existentes).
    IF @clave_idempotencia IS NULL
        SELECT @id_salida AS id_salida, @id_entrada AS id_entrada, @grupo AS id_grupo_transferencia;
    ELSE
        SELECT @id_salida AS id_salida, @id_entrada AS id_entrada,
               @grupo AS id_grupo_transferencia, CAST(0 AS BIT) AS reutilizado;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MovimientoBancario_DepositoDesdeCaja
    @id_cuenta INT, @id_sesion INT, @monto DECIMAL(14,2),
    @referencia NVARCHAR(60) = NULL, @id_usuario INT,
    @clave_idempotencia NVARCHAR(100) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        AND dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0
        THROW 50003, N'No tiene permiso para registrar depósitos desde caja.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @clave_idempotencia IS NOT NULL AND LEN(LTRIM(RTRIM(@clave_idempotencia))) = 0
        THROW 50001, N'La clave de idempotencia no puede estar vacía.', 1;
    IF @clave_idempotencia IS NOT NULL AND LEN(@clave_idempotencia) > 100
        THROW 50001, N'La clave de idempotencia no puede superar 100 caracteres.', 1;
    SET @clave_idempotencia = NULLIF(LTRIM(RTRIM(@clave_idempotencia)), N'');

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MovBancario_DepCaja';
    DECLARE @op_existente NVARCHAR(30), @mov_existente INT, @mov_caja_existente INT;
    IF @@TRANCOUNT = 0 BEGIN BEGIN TRAN; SET @tran_iniciada = 1; END
    ELSE SAVE TRAN @sp;

    IF @clave_idempotencia IS NOT NULL
    BEGIN
        SELECT @op_existente = tipo_operacion, @mov_existente = id_movimiento,
               @mov_caja_existente = id_movimiento_caja
        FROM dbo.MovimientoBancarioIdempotencia WITH (UPDLOCK, HOLDLOCK)
        WHERE clave = @clave_idempotencia;
        IF @op_existente IS NOT NULL
        BEGIN
            IF @op_existente <> N'Depósito'
            BEGIN
                IF @tran_iniciada=1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
                THROW 50001, N'La clave de idempotencia ya se usó para otra operación.', 1;
            END
            IF @tran_iniciada = 1 COMMIT;
            SELECT @mov_existente AS id_movimiento, @mov_caja_existente AS id_movimiento_caja,
                   CAST(1 AS BIT) AS reutilizado;
            RETURN;
        END
    END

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

    IF @clave_idempotencia IS NOT NULL
        INSERT dbo.MovimientoBancarioIdempotencia(clave,tipo_operacion,id_movimiento,id_movimiento_caja,id_usuario)
        VALUES (@clave_idempotencia,N'Depósito',@id_mov_banc,@id_mov_caja,@id_usuario);

    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Depósito bancario desde caja', @id_mov_banc;
    IF @tran_iniciada = 1 COMMIT;
    -- Sin clave se conserva el resultset histórico de 2 columnas (INSERT ... EXEC existentes).
    IF @clave_idempotencia IS NULL
        SELECT @id_mov_banc AS id_movimiento, @id_mov_caja AS id_movimiento_caja;
    ELSE
        SELECT @id_mov_banc AS id_movimiento, @id_mov_caja AS id_movimiento_caja,
               CAST(0 AS BIT) AS reutilizado;
END;
GO