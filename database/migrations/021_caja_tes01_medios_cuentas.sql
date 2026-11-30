USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Migración 021 — TES-01: Medios de pago y cuentas bancarias
    - CuentaBancaria: Registrar, Modificar, Inactivar, Habilitar, Eliminar
    - MedioPago: Registrar, Modificar, Habilitar, Eliminar
    - Serialización: sp_getapplock común MedioPago_CuentaBancaria y bloqueo
      UPDLOCK, HOLDLOCK sobre la fila de CuentaBancaria antes de validar.
    - Inactivar rechaza la cuenta si tiene medios Habilitados asociados; así
      ninguna intercalación puede dejar un medio habilitado con cuenta inactiva.
    - Las firmas existentes no cambian; MedioPago_Modificar añade al final
      @id_cuenta_bancaria INT = NULL (NULL conserva la cuenta actual).
    - Listados mantienen misma firma; columnas nuevas solo al final.
    Idempotente: CREATE OR ALTER / IF NOT EXISTS.
*/

-- ================= CUENTA BANCARIA =================
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Registrar
    @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3),
    @id_cuenta_contable INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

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

    INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable)
    VALUES (@banco,@numero,@moneda,@id_cuenta_contable);
    SELECT SCOPE_IDENTITY() AS id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Modificar
    @id_cuenta INT, @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3),
    @id_cuenta_contable INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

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
    SET banco = @banco, numero = @numero, moneda = @moneda, id_cuenta_contable = @id_cuenta_contable
    WHERE id_cuenta = @id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Inactivar
    @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_CuentaBancaria_Inactivar';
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
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK)
               WHERE id_cuenta_bancaria = @id_cuenta AND estado = N'Habilitado')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede inactivar la cuenta bancaria: tiene medios de pago habilitados asociados.', 1;
    END

    UPDATE dbo.CuentaBancaria SET estado = N'Inactiva' WHERE id_cuenta = @id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Habilitar
    @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_CuentaBancaria_Habilitar';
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

    UPDATE dbo.CuentaBancaria SET estado = N'Activa' WHERE id_cuenta = @id_cuenta;

    IF @tran_iniciada = 1 COMMIT;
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

    DELETE FROM dbo.CuentaBancaria WHERE id_cuenta = @id_cuenta;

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
    WHERE @busqueda IS NULL OR cb.banco LIKE N'%' + @busqueda + N'%' OR cb.numero LIKE N'%' + @busqueda + N'%' OR cb.moneda LIKE N'%' + @busqueda + N'%'
    ORDER BY cb.banco, cb.numero;
END;
GO

-- ================= MEDIO PAGO =================
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Registrar
    @nombre NVARCHAR(50), @tipo NVARCHAR(12), @exige_referencia BIT,
    @id_cuenta_contable INT, @id_cuenta_bancaria INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MedioPago_Registrar';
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

    IF NULLIF(LTRIM(RTRIM(@nombre)), N'') IS NULL OR LEN(LTRIM(RTRIM(@nombre))) > 50
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El nombre es obligatorio y no debe exceder 50 caracteres.', 1;
    END
    SET @nombre = LTRIM(RTRIM(@nombre));
    IF @tipo NOT IN (N'Efectivo',N'NoEfectivo')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El tipo debe ser Efectivo o NoEfectivo.', 1;
    END
    IF @tipo = N'Efectivo' AND @id_cuenta_bancaria IS NOT NULL
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El efectivo no tiene cuenta bancaria de destino.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK) WHERE nombre = @nombre)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'Ya existe un medio de pago con ese nombre.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WITH (HOLDLOCK) WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    END
    IF @id_cuenta_bancaria IS NOT NULL
    BEGIN
        DECLARE @cb_estado_reg NVARCHAR(20);
        SELECT @cb_estado_reg = estado
        FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
        WHERE id_cuenta = @id_cuenta_bancaria;
        IF @cb_estado_reg IS NULL OR @cb_estado_reg <> N'Activa'
        BEGIN
            IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
            THROW 50001, N'La cuenta bancaria no existe o está inactiva.', 1;
        END
    END

    INSERT dbo.MedioPago(nombre,tipo,exige_referencia,id_cuenta_contable,id_cuenta_bancaria)
    VALUES (@nombre,@tipo,COALESCE(@exige_referencia,0),@id_cuenta_contable,@id_cuenta_bancaria);
    SELECT SCOPE_IDENTITY() AS id_medio;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Modificar
    @id_medio INT, @nombre NVARCHAR(50), @id_cuenta_contable INT, @id_usuario INT,
    @id_cuenta_bancaria INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MedioPago_Modificar';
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

    DECLARE @id_cuenta_actual INT = NULL;
    SELECT @id_cuenta_actual = id_cuenta_bancaria
    FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK)
    WHERE id_medio = @id_medio;
    IF @@ROWCOUNT = 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El medio de pago no existe.', 1;
    END
    IF NULLIF(LTRIM(RTRIM(@nombre)), N'') IS NULL OR LEN(LTRIM(RTRIM(@nombre))) > 50
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El nombre es obligatorio y no debe exceder 50 caracteres.', 1;
    END
    SET @nombre = LTRIM(RTRIM(@nombre));
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK) WHERE nombre = @nombre AND id_medio <> @id_medio)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'Ya existe un medio de pago con ese nombre.', 1;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WITH (HOLDLOCK) WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa')
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    END
    DECLARE @id_cuenta_destino INT = COALESCE(@id_cuenta_bancaria, @id_cuenta_actual);
    IF @id_cuenta_bancaria IS NOT NULL
    BEGIN
        DECLARE @cb_estado_mod NVARCHAR(20);
        SELECT @cb_estado_mod = estado
        FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
        WHERE id_cuenta = @id_cuenta_bancaria;
        IF @cb_estado_mod IS NULL OR @cb_estado_mod <> N'Activa'
        BEGIN
            IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
            THROW 50001, N'No se puede modificar el medio de pago: la cuenta bancaria destino no existe o está inactiva.', 1;
        END
    END

    UPDATE dbo.MedioPago
    SET nombre = @nombre, id_cuenta_contable = @id_cuenta_contable, id_cuenta_bancaria = @id_cuenta_destino
    WHERE id_medio = @id_medio;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Habilitar
    @id_medio INT, @habilitar BIT, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MedioPago_Habilitar';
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

    DECLARE @tipo NVARCHAR(12), @estado NVARCHAR(15), @id_cuenta_bancaria INT = NULL;
    SELECT @tipo = mp.tipo, @estado = mp.estado, @id_cuenta_bancaria = mp.id_cuenta_bancaria
    FROM dbo.MedioPago mp WITH (UPDLOCK, HOLDLOCK)
    WHERE mp.id_medio = @id_medio;
    IF @@ROWCOUNT = 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El medio de pago no existe.', 1;
    END

    IF @id_cuenta_bancaria IS NOT NULL
    BEGIN
        DECLARE @cb_estado_hab NVARCHAR(20);
        SELECT @cb_estado_hab = estado
        FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
        WHERE id_cuenta = @id_cuenta_bancaria;
        IF @cb_estado_hab IS NULL OR @cb_estado_hab <> N'Activa'
        BEGIN
            IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
            THROW 50001, N'No se puede habilitar el medio de pago: la cuenta bancaria asociada no existe o está inactiva.', 1;
        END
    END

    DECLARE @lock_ef INT;
    EXEC @lock_ef = sys.sp_getapplock
        @Resource = N'MedioPago_Efectivo',
        @LockMode = N'Exclusive',
        @LockOwner = N'Transaction',
        @LockTimeout = 10000;
    IF @lock_ef < 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN;
        ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se pudo obtener el bloqueo para validar medios de pago Efectivo.', 1;
    END

    IF @habilitar = 0 AND @tipo = N'Efectivo' AND @estado = N'Habilitado'
       AND NOT EXISTS (SELECT 1 FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK) WHERE tipo = N'Efectivo' AND estado = N'Habilitado' AND id_medio <> @id_medio)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede deshabilitar el último medio de pago de tipo Efectivo habilitado.', 1;
    END

    UPDATE dbo.MedioPago
    SET estado = CASE WHEN @habilitar = 1 THEN N'Habilitado' ELSE N'Deshabilitado' END
    WHERE id_medio = @id_medio;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Eliminar
    @id_medio INT, @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;

    DECLARE @tran_iniciada BIT = 0;
    DECLARE @sp SYSNAME = N'sp_MedioPago_Eliminar';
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

    DECLARE @tipo NVARCHAR(12), @estado NVARCHAR(15), @id_cuenta_bancaria INT = NULL;
    SELECT @tipo = mp.tipo, @estado = mp.estado, @id_cuenta_bancaria = mp.id_cuenta_bancaria
    FROM dbo.MedioPago mp WITH (UPDLOCK, HOLDLOCK)
    WHERE mp.id_medio = @id_medio;
    IF @@ROWCOUNT = 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'El medio de pago no existe.', 1;
    END
    IF @id_cuenta_bancaria IS NOT NULL
    BEGIN
        DECLARE @cb_estado_del NVARCHAR(20);
        SELECT @cb_estado_del = estado
        FROM dbo.CuentaBancaria WITH (UPDLOCK, HOLDLOCK)
        WHERE id_cuenta = @id_cuenta_bancaria;
        IF @cb_estado_del IS NULL
        BEGIN
            IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
            THROW 50001, N'La cuenta bancaria asociada al medio de pago no existe.', 1;
        END
    END

    DECLARE @lock_ef INT;
    EXEC @lock_ef = sys.sp_getapplock
        @Resource = N'MedioPago_Efectivo',
        @LockMode = N'Exclusive',
        @LockOwner = N'Transaction',
        @LockTimeout = 10000;
    IF @lock_ef < 0
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN;
        ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se pudo obtener el bloqueo para validar medios de pago Efectivo.', 1;
    END

    IF @tipo = N'Efectivo' AND @estado = N'Habilitado'
       AND NOT EXISTS (SELECT 1 FROM dbo.MedioPago WITH (UPDLOCK, HOLDLOCK) WHERE tipo = N'Efectivo' AND estado = N'Habilitado' AND id_medio <> @id_medio)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede eliminar el último medio de pago de tipo Efectivo habilitado.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.Cobro WITH (HOLDLOCK) WHERE id_medio = @id_medio)
        OR EXISTS (SELECT 1 FROM dbo.PagoProveedor WITH (HOLDLOCK) WHERE id_medio = @id_medio)
        OR EXISTS (SELECT 1 FROM dbo.Gasto WITH (HOLDLOCK) WHERE id_medio = @id_medio)
        OR EXISTS (SELECT 1 FROM dbo.CostoAdicional WITH (HOLDLOCK) WHERE id_medio = @id_medio)
    BEGIN
        IF @tran_iniciada = 1 ROLLBACK TRAN; ELSE BEGIN ROLLBACK TRAN @sp; SET XACT_ABORT OFF; END;
        THROW 50001, N'No se puede eliminar: el medio de pago ya fue utilizado.', 1;
    END

    DELETE FROM dbo.MedioPago WHERE id_medio = @id_medio;

    IF @tran_iniciada = 1 COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Listar
    @solo_habilitados BIT = 1, @id_usuario_consulta INT, @busqueda NVARCHAR(50) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CAJA_OPERAR', N'MEDIOS_PAGO_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar los medios de pago.', 1;
    SET @busqueda = NULLIF(LTRIM(RTRIM(@busqueda)), N'');
    SELECT mp.id_medio, mp.nombre, mp.tipo, mp.exige_referencia, mp.estado, mp.id_cuenta_bancaria, mp.id_cuenta_contable,
           cc.codigo AS cuenta_codigo, cc.nombre AS cuenta_nombre,
           cb.banco AS banco, cb.numero AS cuenta_bancaria_numero
    FROM dbo.MedioPago mp
    LEFT JOIN dbo.CuentaContable cc ON cc.id_cuenta = mp.id_cuenta_contable
    LEFT JOIN dbo.CuentaBancaria cb ON cb.id_cuenta = mp.id_cuenta_bancaria
    WHERE (@solo_habilitados = 0 OR mp.estado = N'Habilitado')
      AND (@busqueda IS NULL OR mp.nombre LIKE N'%' + @busqueda + N'%' OR mp.tipo LIKE N'%' + @busqueda + N'%')
    ORDER BY mp.nombre;
END;
GO
