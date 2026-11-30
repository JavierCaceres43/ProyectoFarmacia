USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Prueba 021 — TES-01: Medios de pago y cuentas bancarias
    Ejecutar en: FarmaciaMaman_ensayo (copiar a temp y reemplazar USE).
    Casos:
      1. Registrar cuenta bancaria OK y duplicado (banco,numero) rechazado.
      2. Modificar cuenta bancaria OK, duplicado rechazado, cuenta contable bloqueada rechazada.
      3. Inactivar cuenta bancaria OK.
      4. Registrar medio pago OK; efectivo con cuenta bancaria rechazado; cuenta bancaria inactiva rechazada.
      5. Modificar medio pago nombre/cuenta contable OK; nombre duplicado rechazado.
      6. Habilitar/deshabilitar medio pago mantiene firma; listar incluye columnas nuevas al final.
      7. Compatibilidad: usp_MedioPago_Listar/usp_CuentaBancaria_Listar firmas existentes ejecutan.
      8. Búsqueda opcional por medio de pago y cuenta bancaria.
      9. Habilitar cuenta bancaria.
      10. Regla del último medio Efectivo habilitado (alta, baja y eliminación).
      11. Eliminar cuenta bancaria: con FK asociada rechaza, sin uso elimina.
      12. Invariante TES-01 C: cuenta con medio habilitado no se inactiva; medio
         con cuenta inactiva no se habilita ni se reasigna.
    Todo en BEGIN TRAN ... ROLLBACK.
*/
SET NOCOUNT ON;
SET XACT_ABORT OFF;
GO

PRINT N'=== PRUEBA 021 TES-01 ===';

DECLARE @admin INT, @rol INT, @u INT;
DECLARE @cta_ok INT, @cta_ok2 INT, @cta_bloq INT;
DECLARE @cb INT, @cb2 INT, @mp INT, @mp2 INT, @n INT;

BEGIN TRY
    BEGIN TRAN;

    SELECT @admin = id_usuario FROM dbo.Usuario WHERE usuario = N'admin';
    IF @admin IS NULL THROW 51000, N'FALLO 021: no existe admin.', 1;
    SELECT TOP 1 @rol = id_rol FROM dbo.Rol WHERE nombre LIKE N'Personal%atenci%' ORDER BY id_rol;
    IF @rol IS NULL THROW 51000, N'FALLO 021: no existe rol.', 1;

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
    IF @cb IS NULL THROW 51000, N'FALLO 021 1a: no registró cuenta bancaria.', 1;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
        THROW 51000, N'FALLO 021 1b: duplicado no rechazado.', 1;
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
        THROW 51000, N'FALLO 021 2a: modificar no persistió.', 1;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Modificar @id_cuenta=@cb2,@banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
        THROW 51000, N'FALLO 021 2b: duplicado modificar no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Modificar @id_cuenta=@cb,@banco=N'Banco019',@numero=N'001-019',@moneda=N'BOB',@id_cuenta_contable=@cta_bloq,@id_usuario=@u;
        THROW 51000, N'FALLO 021 2c: cuenta contable bloqueada no rechazada.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;

    /* 3. Inactivar */
    EXEC dbo.usp_CuentaBancaria_Inactivar @id_cuenta=@cb2,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb2 AND estado=N'Inactiva')
        THROW 51000, N'FALLO 021 3a: inactivar no persistió.', 1;

    /* 4. Medio pago registrar */
    EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 Efectivo',@tipo=N'Efectivo',@exige_referencia=0,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=NULL,@id_usuario=@u;
    SELECT @mp = id_medio FROM dbo.MedioPago WHERE nombre=N'MP019 Efectivo';
    IF @mp IS NULL THROW 51000, N'FALLO 021 4a: no registró medio pago.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 BadEf',@tipo=N'Efectivo',@exige_referencia=0,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb,@id_usuario=@u;
        THROW 51000, N'FALLO 021 4b: efectivo con banco no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 BadInact',@tipo=N'NoEfectivo',@exige_referencia=1,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb2,@id_usuario=@u;
        THROW 51000, N'FALLO 021 4c: cuenta bancaria inactiva no rechazada.', 1;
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
        THROW 51000, N'FALLO 021 5a: modificar medio pago no persistió.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Modificar @id_medio=@mp2,@nombre=N'MP019 Efectivo',@id_cuenta_contable=@cta_ok2,@id_usuario=@u;
        THROW 51000, N'FALLO 021 5b: duplicado nombre no rechazado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u = @admin;

    /* 6. Habilitar/deshabilitar firma y listar */
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp2,@habilitar=0,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp2 AND estado=N'Deshabilitado')
        THROW 51000, N'FALLO 021 6a: deshabilitar falló.', 1;
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp2,@habilitar=1,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp2 AND estado=N'Habilitado')
        THROW 51000, N'FALLO 021 6b: habilitar falló.', 1;
    CREATE TABLE #mpl (id_medio INT,nombre NVARCHAR(50) COLLATE DATABASE_DEFAULT,tipo NVARCHAR(12) COLLATE DATABASE_DEFAULT,exige_referencia BIT,estado NVARCHAR(15) COLLATE DATABASE_DEFAULT,id_cuenta_bancaria INT,id_cuenta_contable INT,cuenta_codigo NVARCHAR(20) COLLATE DATABASE_DEFAULT,cuenta_nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,banco NVARCHAR(80) COLLATE DATABASE_DEFAULT,cuenta_bancaria_numero NVARCHAR(30) COLLATE DATABASE_DEFAULT);
    INSERT #mpl EXEC dbo.usp_MedioPago_Listar @solo_habilitados=0,@id_usuario_consulta=@u;
    IF NOT EXISTS (SELECT 1 FROM #mpl WHERE id_medio=@mp2 AND cuenta_codigo=N'T019B')
        THROW 51000, N'FALLO 021 6c: listar medios no devolvió columnas nuevas.', 1;
    DROP TABLE #mpl;
    CREATE TABLE #cbl (id_cuenta INT,banco NVARCHAR(80) COLLATE DATABASE_DEFAULT,numero NVARCHAR(30) COLLATE DATABASE_DEFAULT,moneda NVARCHAR(3) COLLATE DATABASE_DEFAULT,estado NVARCHAR(10) COLLATE DATABASE_DEFAULT,id_cuenta_contable INT,cuenta_codigo NVARCHAR(20) COLLATE DATABASE_DEFAULT,cuenta_nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT);
    INSERT #cbl EXEC dbo.usp_CuentaBancaria_Listar @id_usuario_consulta=@u;
    IF NOT EXISTS (SELECT 1 FROM #cbl WHERE id_cuenta=@cb AND cuenta_codigo=N'T019A')
        THROW 51000, N'FALLO 021 6d: listar cuentas no devolvió columnas nuevas.', 1;
    DROP TABLE #cbl;

    /* 7. firmas existentes */
    EXEC dbo.usp_MedioPago_Listar @solo_habilitados=1,@id_usuario_consulta=@u;
    EXEC dbo.usp_CuentaBancaria_Listar @id_usuario_consulta=@u;

    /* 8. Búsqueda opcional */
    CREATE TABLE #mpb (id_medio INT,nombre NVARCHAR(50) COLLATE DATABASE_DEFAULT,tipo NVARCHAR(12) COLLATE DATABASE_DEFAULT,exige_referencia BIT,estado NVARCHAR(15) COLLATE DATABASE_DEFAULT,id_cuenta_bancaria INT,id_cuenta_contable INT,cuenta_codigo NVARCHAR(20) COLLATE DATABASE_DEFAULT,cuenta_nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,banco NVARCHAR(80) COLLATE DATABASE_DEFAULT,cuenta_bancaria_numero NVARCHAR(30) COLLATE DATABASE_DEFAULT);
    INSERT #mpb EXEC dbo.usp_MedioPago_Listar @solo_habilitados=0,@id_usuario_consulta=@u,@busqueda=N'QR2';
    IF NOT EXISTS (SELECT 1 FROM #mpb WHERE id_medio=@mp2) THROW 51000, N'FALLO 021 8a: busqueda medio pago.', 1;
    DROP TABLE #mpb;
    CREATE TABLE #cbb (id_cuenta INT,banco NVARCHAR(80) COLLATE DATABASE_DEFAULT,numero NVARCHAR(30) COLLATE DATABASE_DEFAULT,moneda NVARCHAR(3) COLLATE DATABASE_DEFAULT,estado NVARCHAR(10) COLLATE DATABASE_DEFAULT,id_cuenta_contable INT,cuenta_codigo NVARCHAR(20) COLLATE DATABASE_DEFAULT,cuenta_nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT);
    INSERT #cbb EXEC dbo.usp_CuentaBancaria_Listar @id_usuario_consulta=@u,@busqueda=N'001-019';
    IF NOT EXISTS (SELECT 1 FROM #cbb WHERE id_cuenta=@cb) THROW 51000, N'FALLO 021 8b: busqueda cuenta bancaria.', 1;
    DROP TABLE #cbb;

    /* 9. Habilitar cuenta bancaria */
    EXEC dbo.usp_CuentaBancaria_Habilitar @id_cuenta=@cb2,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb2 AND estado=N'Activa')
        THROW 51000, N'FALLO 021 9a: habilitar cuenta bancaria.', 1;

    /* 10. Regla último Efectivo habilitado */
    DECLARE @mpEf2 INT;
    -- Aislar: deshabilitar otros Efectivo habilitados para probar regla determinísticamente
    UPDATE dbo.MedioPago SET estado=N'Deshabilitado' WHERE tipo=N'Efectivo' AND estado=N'Habilitado' AND nombre NOT IN (N'MP019 Efectivo');
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp,@habilitar=1,@id_usuario=@u;
    EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 Efectivo2',@tipo=N'Efectivo',@exige_referencia=0,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=NULL,@id_usuario=@u;
    SELECT @mpEf2=id_medio FROM dbo.MedioPago WHERE nombre=N'MP019 Efectivo2';
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp,@habilitar=0,@id_usuario=@u; -- deshabilitar uno de dos OK
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mpEf2,@habilitar=0,@id_usuario=@u; -- último efectivo habilitado
        THROW 51000, N'FALLO 021 10a: permitió deshabilitar último efectivo.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Eliminar @id_medio=@mpEf2,@id_usuario=@u;
        THROW 51000, N'FALLO 021 10b: permitió eliminar último efectivo habilitado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;
    -- habilitar el otro y eliminar el deshabilitado OK
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp,@habilitar=1,@id_usuario=@u;
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mpEf2,@habilitar=0,@id_usuario=@u;
    EXEC dbo.usp_MedioPago_Eliminar @id_medio=@mpEf2,@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mpEf2) THROW 51000, N'FALLO 021 10c: no eliminó medio pago no usado.', 1;

    /* 11. Eliminar cuenta bancaria: con FK asociada rechaza, sin uso elimina */
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Eliminar @id_cuenta=@cb,@id_usuario=@u; -- cb usada por mp2
        THROW 51000, N'FALLO 021 11a: permitió eliminar cuenta con medio asociado.', 1;
    END TRY BEGIN CATCH
        IF ERROR_NUMBER() <> 50001 BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;
    DECLARE @cb3 INT;
    EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019C',@numero=N'003-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
    SELECT @cb3=id_cuenta FROM dbo.CuentaBancaria WHERE banco=N'Banco019C' AND numero=N'003-019';
    EXEC dbo.usp_CuentaBancaria_Eliminar @id_cuenta=@cb3,@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb3) THROW 51000, N'FALLO 021 11b: no eliminó cuenta bancaria sin uso.', 1;

    /* 12. Invariante cuenta inactiva vs medio habilitado (TES-01 C/C2/C3) */
    DECLARE @cb4 INT, @mp3 INT, @errMsg NVARCHAR(4000);
    EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'Banco019D',@numero=N'004-019',@moneda=N'BOB',@id_cuenta_contable=@cta_ok,@id_usuario=@u;
    SELECT @cb4=id_cuenta FROM dbo.CuentaBancaria WHERE banco=N'Banco019D' AND numero=N'004-019';
    EXEC dbo.usp_MedioPago_Registrar @nombre=N'MP019 CuentaD',@tipo=N'NoEfectivo',@exige_referencia=1,@id_cuenta_contable=@cta_ok,@id_cuenta_bancaria=@cb4,@id_usuario=@u;
    SELECT @mp3=id_medio FROM dbo.MedioPago WHERE nombre=N'MP019 CuentaD';
    IF @mp3 IS NULL THROW 51000, N'FALLO 021 12a: no registró medio con cuenta activa.', 1;
    BEGIN TRY
        EXEC dbo.usp_CuentaBancaria_Inactivar @id_cuenta=@cb4,@id_usuario=@u;
        THROW 51000, N'FALLO 021 12b: inactivó cuenta con medio habilitado.', 1;
    END TRY BEGIN CATCH
        SET @errMsg=ERROR_MESSAGE();
        IF ERROR_NUMBER() <> 50001 OR CHARINDEX(N'medios de pago habilitados',@errMsg) = 0
        BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb4 AND estado=N'Activa')
        THROW 51000, N'FALLO 021 12c: la cuenta no sigue activa tras el rechazo.', 1;
    EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp3,@habilitar=0,@id_usuario=@u;
    EXEC dbo.usp_CuentaBancaria_Inactivar @id_cuenta=@cb4,@id_usuario=@u;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb4 AND estado=N'Inactiva')
        THROW 51000, N'FALLO 021 12d: no inactivó cuenta sin medios habilitados.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Habilitar @id_medio=@mp3,@habilitar=1,@id_usuario=@u;
        THROW 51000, N'FALLO 021 12e: habilitó medio con cuenta inactiva.', 1;
    END TRY BEGIN CATCH
        SET @errMsg=ERROR_MESSAGE();
        IF ERROR_NUMBER() <> 50001 OR CHARINDEX(N'cuenta bancaria asociada no existe o está inactiva',@errMsg) = 0
        BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;
    IF NOT EXISTS (SELECT 1 FROM dbo.MedioPago WHERE id_medio=@mp3 AND estado=N'Deshabilitado')
        THROW 51000, N'FALLO 021 12f: el medio no quedó deshabilitado.', 1;
    BEGIN TRY
        EXEC dbo.usp_MedioPago_Modificar @id_medio=@mp3,@nombre=N'MP019 CuentaD',@id_cuenta_contable=@cta_ok,@id_usuario=@u,@id_cuenta_bancaria=@cb4;
        THROW 51000, N'FALLO 021 12g: reasignó medio a cuenta inactiva.', 1;
    END TRY BEGIN CATCH
        SET @errMsg=ERROR_MESSAGE();
        IF ERROR_NUMBER() <> 50001 OR CHARINDEX(N'cuenta bancaria destino no existe o está inactiva',@errMsg) = 0
        BEGIN IF XACT_STATE() <> 0 ROLLBACK TRAN; THROW; END
        IF XACT_STATE() = -1 ROLLBACK TRAN;
    END CATCH;
    IF XACT_STATE() = 0 BEGIN TRAN;
    SET @u=@admin;

    ROLLBACK TRAN;
    PRINT N'PRUEBAS COMPLETADAS TES-01';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRAN;
    DECLARE @msg NVARCHAR(4000)=ERROR_MESSAGE(), @num INT=ERROR_NUMBER(), @sev INT=ERROR_SEVERITY(), @st INT=ERROR_STATE();
    PRINT N'FAIL 021: ' + CAST(@num AS NVARCHAR(20)) + N' ' + @msg;
    THROW;
END CATCH;
GO
