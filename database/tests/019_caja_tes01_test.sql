USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Prueba 019 — TES-01: Medios de pago y cuentas bancarias
    Ejecutar en: FarmaciaMaman_ensayo (copiar a temp y reemplazar USE).
    Casos:
      1. Registrar cuenta bancaria OK y duplicado (banco,numero) rechazado.
      2. Modificar cuenta bancaria OK, duplicado rechazado, cuenta contable bloqueada rechazada.
      3. Inactivar cuenta bancaria OK.
      4. Registrar medio pago OK; efectivo con cuenta bancaria rechazado; cuenta bancaria inactiva rechazada.
      5. Modificar medio pago nombre/cuenta contable OK; nombre duplicado rechazado.
      6. Habilitar/deshabilitar medio pago mantiene firma; listar incluye columnas nuevas al final.
      7. Compatibilidad: usp_MedioPago_Listar/usp_CuentaBancaria_Listar firmas existentes ejecutan.
    Todo en BEGIN TRAN ... ROLLBACK.
*/
SET NOCOUNT ON;
SET XACT_ABORT OFF;
GO

PRINT N'=== PRUEBA 019 TES-01 ===';

DECLARE @admin INT, @rol INT, @u INT;
DECLARE @cta_ok INT, @cta_ok2 INT, @cta_bloq INT;
DECLARE @cb INT, @cb2 INT, @mp INT, @mp2 INT, @n INT;

BEGIN TRY
    BEGIN TRAN;

    SELECT @admin = id_usuario FROM dbo.Usuario WHERE usuario = N'admin';
    IF @admin IS NULL THROW 51000, N'FALLO 019: no existe admin.', 1;
    SELECT TOP 1 @rol = id_rol FROM dbo.Rol WHERE nombre LIKE N'Personal%atenci%' ORDER BY id_rol;
    IF @rol IS NULL THROW 51000, N'FALLO 019: no existe rol.', 1;

    -- cuentas contables de prueba
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza,estado) VALUES (N'T019A',N'T019A',N'Activo',N'Deudora',N'Activa');
    SET @cta_ok = SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza,estado) VALUES (N'T019B',N'T019B',N'Activo',N'Deudora',N'Activa');
    SET @cta_ok2 = SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza,estado) VALUES (N'T019C',N'T019C',N'Activo',N'Deudora',N'Bloqueada');
    SET @cta_bloq = SCOPE_IDENTITY();

    -- usuario con permiso MEDIOS_PAGO_GESTIONAR via rol? usar admin para simplicidad (admin tiene permisos por semilla)
    SET @u = @admin;

    /* 1. Cuenta bancaria registrar/duplicado */
    EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019',@numero=N'001-019',@moneda=N'bob',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
    SELECT @cb = id_cuenta FROM dbo.CuentaBancaria WHERE banco=N'Banco019' AND numero=N'001-019';
    IF @cb IS NULL THROW 51000, N'FALLO 019 1a: no registró cuenta bancaria.', 1;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
        THROW 51000, N'FALLO 019 1b: duplicado no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (50001,2601,2627) BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;

    /* 2. Modificar cuenta bancaria */
    EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019B',@numero=N'002-019',@moneda=N'USD',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
    SELECT @cb2 = id_cuenta FROM dbo.CuentaBancaria WHERE banco=N'Banco019B' AND numero=N'002-019';
    EXEC dbo.usp_CuentaBancaria_Modificar @id_cuenta=@cb2,@banco=N'Banco019B2',@numero=N'002-019X',@moneda=N'BOB',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb2 AND banco=N'Banco019B2' AND numero=N'002-019X' AND moneda=N'BOB' AND id_cuenta_contable=@cta_ok2)
        THROW 51000, N'FALLO 019 2a: modificar no persistió.', 1;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Modificar @id_cuenta=@cb2,@banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
        THROW 51000, N'FALLO 019 2b: duplicado modificar no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Modificar @id_cuenta=@cb,@banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_bloq,@id_usuario=@u;
        THROW 51000, N'FALLO 019 2c: cuenta contable bloqueada no rechazada.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;

    /* 3. Inactivar */
    EXEC dbo.usp_CuentaBancaria_Inactivar @id_cuenta=@cb2,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb2 AND estado=N'Inactiva')
        THROW 51000, N'FALLO 019 3a: inactivar no persistió.', 1;

    /* 4. Medio pago registrar */
    EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 Efectivo',@tipo=N'Efectivo',@exige_referencia=0,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=NULL,@id_usuario=@u;
    SELECT @mp = id_medio FROM dbo.MedioPago WHERE nombre=N'MP019 Efectivo';
    IF @mp IS NULL THROW 51000, N'FALLO 019 4a: no registró medio pago.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 BadEf',@tipo=N'Efectivo',@exige_referencia=0,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb,@id_usuario=@u;
        THROW 51000, N'FALLO 019 4b: efectivo con banco no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 BadInact',@tipo=N'NoEfectivo',@exige_referencia=1,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb2,@id_usuario=@u;
        THROW 51000, N'FALLO 019 4c: cuenta bancaria inactiva no rechazada.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;
    EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 QR',@tipo=N'NoEfectivo',@exige_referencia=1,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb,@id_usuario=@u;
    SELECT @mp2 = id_medio FROM dbo.MedioPago WHERE nombre=N'MP019 QR';

    /* 5. Modificar medio pago */
    EXEC dbo.usp_MedioPago_Modificar @id_medio=@mp2,@nombre=N'MP019 QR2',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp2 AND nombre=N'MP019 QR2' AND id_cuenta_contable=@cta_ok2)
        THROW 51000, N'FALLO 019 5a: modificar medio pago no persistió.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Modificar @id_medio=@mp2,@nombre=N'MP019 Efectivo',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
        THROW 51000, N'FALLO 019 5b: duplicado nombre no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;

    /* 6. Habilitar/deshabilitar firma y listar */
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp2,@habilitar=0,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp2 AND estado=N'Deshabilitado')
        THROW 51000, N'FALLO 019 6a: deshabilitar falló.', 1;
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp2,@habilitar=1,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp2 AND estado=N'Habilitado')
        THROW 51000, N'FALLO 019 6b: habilitar falló.', 1;
    CREATE TABLE #mpl (id_medio INT,nombre NVARCHAR(50),tipo NVARCHAR(12),exige_referencia BIT,estado NVARCHAR(15),id_cuenta_bancaria INT,id_cuenta_contable INT,cuenta_codigo NVARCHAR(20),cuenta_nombre NVARCHAR(100),banco NVARCHAR(80),cuenta_bancaria_numero NVARCHAR(30));
    INSERT #mpl EXEC dbo.usp_MedioPago_Listar @solo_habilitados=0,@id_usuario_consulta=@u;
    IF NOT EXISTS (SELECT 1 FROM #mpl WHERE id_medio=@mp2 AND cuenta_codigo=N'T019B')
        THROW 51000, N'FALLO 019 6c: listar medios no devolvió columnas nuevas.', 1;
    DROP TABLE #mpl;
    CREATE TABLE #cbl (id_cuenta INT,banco NVARCHAR(80),numero NVARCHAR(30),moneda NVARCHAR(3),estado NVARCHAR(10),id_cuenta_contable INT,cuenta_codigo NVARCHAR(20),cuenta_nombre NVARCHAR(100));
    INSERT #cbl EXEC dbo.usp_CuentaBancaria_Listar @id_usuario_consulta=@u;
    IF NOT EXISTS (SELECT 1 FROM #cbl WHERE id_cuenta=@cb AND cuenta_codigo=N'T019A')
        THROW 51000, N'FALLO 019 6d: listar cuentas no devolvió columnas nuevas.', 1;
    DROP TABLE #cbl;

    /* 7. firmas existentes */
    EXEC dbo.usp_MedioPago_Listar @solo_habilitados=1,@id_usuario_consulta=@u;
    EXEC dbo.usp_CuentaBancaria_Listar @id_usuario_consulta=@u;

    ROLLBACK TRAN;
    PRINT N'PRUEBAS COMPLETADAS TES-01';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRAN;
    DECLARE @msg NVARCHAR(4000)=ERROR_MESSAGE(), @num INT=ERROR_NUMBER(), @sev INT=ERROR_SEVERITY(), @st INT=ERROR_STATE();
    PRINT N'FAIL 019: ' + CAST(@num AS NVARCHAR(20)) + N' ' + @msg;
    THROW;
END CATCH;
GO
