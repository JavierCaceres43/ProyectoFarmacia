USE FarmaciaMaman;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/*
    Prueba 022 - TES-02: reportes de caja y movimientos bancarios
    Ejecutar en: FarmaciaMaman_ensayo (copiar a temp y reemplazar USE).
    Casos:
      1. usp_Reporte_CajaDiario/Diferencias/ResumenMediosPago ejecutan, validan permisos y rango.
      2. Registrar movimiento bancario OK; cuenta deshabilitada rechaza.
      3. Depósito desde caja crea egreso en sesión Abierta + movimiento bancario en una transacción.
      4. Anular movimiento bancario marca anulado y no borra; doble anulación rechazada.
      5. Conciliar/desconciliar OK; conciliar anulado rechazado.
      6. Listar/saldo devuelven datos coherentes.
    Todo en BEGIN TRAN ... ROLLBACK.
*/
SET NOCOUNT ON;
SET XACT_ABORT OFF;
GO

PRINT N'=== PRUEBA 022 TES-02 ===';

DECLARE @admin INT, @rol INT, @u INT, @u2 INT;
DECLARE @cta INT, @cb INT, @caja INT, @sesion INT;
DECLARE @id_mb INT, @id_mb2 INT, @id_dep INT, @id_dep_mc INT;
DECLARE @n INT, @saldo DECIMAL(14,2), @saldo2 DECIMAL(14,2);

BEGIN TRY
    BEGIN TRAN;

    IF OBJECT_ID(N'dbo.UsuarioRol',N'U') IS NOT NULL
        EXEC sp_executesql N'SELECT TOP 1 @admin_out=u.id_usuario, @rol_out=u.id_rol FROM dbo.Usuario u JOIN dbo.UsuarioRol ur ON ur.id_usuario=u.id_usuario AND ur.id_rol=u.id_rol WHERE u.estado=N''Habilitado'' AND ur.estado=N''Habilitado'' AND u.id_rol IS NOT NULL ORDER BY u.id_usuario',
            N'@admin_out INT OUTPUT,@rol_out INT OUTPUT', @admin_out=@admin OUTPUT, @rol_out=@rol OUTPUT;
    IF @admin IS NULL
        SELECT TOP 1 @admin=u.id_usuario, @rol=u.id_rol FROM dbo.Usuario u WHERE u.estado=N'Habilitado' AND u.id_rol IS NOT NULL ORDER BY u.id_usuario;
    IF @admin IS NULL THROW 50001, N'No hay usuario admin.', 1;

    SELECT TOP 1 @cta = id_cuenta FROM dbo.CuentaContable WHERE estado=N'Activa' ORDER BY id_cuenta;
    IF @cta IS NULL THROW 50001, N'No hay cuenta contable activa.', 1;

    -- Usuarios de prueba con permisos
    INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, id_rol)
    VALUES (N'TES02 User', CONCAT(N'tes02_',RIGHT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),'-',''),20)), 0x00, N'Habilitado', @rol);
    SET @u = SCOPE_IDENTITY();
    IF OBJECT_ID(N'dbo.UsuarioRol',N'U') IS NOT NULL
        EXEC sp_executesql N'INSERT dbo.UsuarioRol(id_usuario,id_rol,estado) VALUES (@u,@rol,N''Habilitado'')', N'@u INT,@rol INT', @u=@u,@rol=@rol;
    INSERT dbo.RolPermiso(id_rol,id_permiso)
    SELECT @rol, p.id_permiso FROM dbo.Permiso p
    WHERE p.nombre IN (N'CAJA_CONSULTAR',N'CAJA_GESTIONAR',N'CAJA_OPERAR',N'MEDIOS_PAGO_GESTIONAR')
      AND NOT EXISTS (SELECT 1 FROM dbo.RolPermiso rp WHERE rp.id_rol=@rol AND rp.id_permiso=p.id_permiso);

    INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, id_rol)
    VALUES (N'TES02 SinPerm', CONCAT(N'tes02np_',RIGHT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),'-',''),18)), 0x00, N'Habilitado', @rol);
    SET @u2 = SCOPE_IDENTITY();
    IF OBJECT_ID(N'dbo.UsuarioRol',N'U') IS NOT NULL
        EXEC sp_executesql N'INSERT dbo.UsuarioRol(id_usuario,id_rol,estado) VALUES (@u,@rol,N''Habilitado'')', N'@u INT,@rol INT', @u=@u2,@rol=@rol;

    -- Datos base
    INSERT dbo.Caja(nombre, estado) VALUES (CONCAT(N'TES02_Caja_',RIGHT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),'-',''),8)), N'Activa');
    SET @caja = SCOPE_IDENTITY();
    INSERT dbo.CuentaBancaria(banco, numero, moneda, id_cuenta_contable, estado)
    VALUES (N'BancoTES02', CONCAT(N'CTA-',RIGHT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),'-',''),10)), N'BOB', @cta, N'Activa');
    SET @cb = SCOPE_IDENTITY();

    -- Caso 1: reportes ejecutan y validan
    EXEC dbo.usp_Reporte_CajaDiario @desde='2026-01-01', @hasta='2026-12-31', @id_caja=NULL, @id_usuario_consulta=@u;
    EXEC dbo.usp_Reporte_DiferenciasCaja @desde='2026-01-01', @hasta='2026-12-31', @id_usuario=NULL, @id_usuario_consulta=@u;
    EXEC dbo.usp_Reporte_ResumenMediosPago @desde='2026-01-01', @hasta='2026-12-31', @id_usuario_consulta=@u;
    BEGIN TRY
        EXEC dbo.usp_Reporte_CajaDiario @desde='2026-12-31', @hasta='2026-01-01', @id_caja=NULL, @id_usuario_consulta=@u;
        PRINT N'FALLO: rango inválido diario';
    END TRY
    BEGIN CATCH
        IF ERROR_MESSAGE() NOT LIKE N'%fecha desde%' PRINT N'FALLO rango diario: ' + ERROR_MESSAGE(); ELSE PRINT N'OK rango inválido diario';
    END CATCH
    BEGIN TRY
        EXEC dbo.usp_Reporte_CajaDiario @desde='2026-01-01', @hasta='2026-01-02', @id_caja=NULL, @id_usuario_consulta=@u2;
        PRINT N'FALLO: permiso diario';
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 50003 PRINT N'FALLO permiso diario: ' + ERROR_MESSAGE(); ELSE PRINT N'OK permiso diario';
    END CATCH

    -- Caso 2: registrar movimiento bancario y cuenta deshabilitada
    EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb, @tipo=N'Depósito', @monto=100.00, @referencia=N'REF1', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@u;
    SELECT TOP 1 @id_mb=id_movimiento FROM dbo.MovimientoBancario WHERE id_cuenta=@cb AND referencia=N'REF1' ORDER BY id_movimiento DESC;
    IF @id_mb IS NULL THROW 50001, N'FALLO registro movimiento bancario', 1;
    PRINT N'OK registrar movimiento bancario';

    DECLARE @sql_cb NVARCHAR(200)=N'UPDATE dbo.CuentaBancaria SET estado=N''Inactiva'' WHERE id_cuenta=@id'; EXEC sp_executesql @sql_cb,N'@id INT',@id=@cb;
    BEGIN TRY
        EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb, @tipo=N'Retiro', @monto=10.00, @referencia=N'REF2', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@u;
        PRINT N'FALLO: cuenta deshabilitada aceptó movimiento';
    END TRY
    BEGIN CATCH
        IF ERROR_MESSAGE() NOT LIKE N'%deshabilitada%no admite%' PRINT N'FALLO msg cuenta deshabilitada: ' + ERROR_MESSAGE(); ELSE PRINT N'OK cuenta deshabilitada rechaza movimiento';
    END CATCH
    SET @sql_cb=N'UPDATE dbo.CuentaBancaria SET estado=N''Activa'' WHERE id_cuenta=@id'; EXEC sp_executesql @sql_cb,N'@id INT',@id=@cb;

    -- Caso 3: depósito desde caja crea egreso + movimiento bancario en una transacción
    EXEC dbo.usp_SesionCaja_Abrir @id_caja=@caja, @saldo_inicial=500.00, @id_usuario=@u;
    SELECT TOP 1 @sesion=id_sesion FROM dbo.SesionCaja WHERE id_caja=@caja AND id_usuario=@u AND estado=N'Abierta' ORDER BY id_sesion DESC;
    IF @sesion IS NULL THROW 50001, N'FALLO abrir sesión', 1;

    EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja @id_cuenta=@cb, @id_sesion=@sesion, @monto=120.00, @referencia=N'DEP1', @id_usuario=@u;
    SELECT TOP 1 @id_dep=id_movimiento, @id_dep_mc=id_movimiento_caja FROM dbo.MovimientoBancario WHERE id_cuenta=@cb AND referencia=N'DEP1' ORDER BY id_movimiento DESC;
    IF @id_dep IS NULL OR @id_dep_mc IS NULL THROW 50001, N'FALLO depósito no creó movimiento bancario', 1;
    SELECT @n=COUNT(*) FROM dbo.MovimientoCaja WHERE id_movimiento=@id_dep_mc AND id_sesion=@sesion AND tipo=N'Egreso' AND monto=120.00;
    IF @n <> 1 THROW 50001, N'FALLO depósito no creó egreso en caja', 1;
    PRINT N'OK depósito desde caja crea egreso y movimiento bancario';

    -- Caso 4: anular y doble anulación
    EXEC dbo.usp_MovimientoBancario_Anular @id_movimiento=@id_dep, @motivo=N'Prueba anulación', @id_usuario=@u;
    SELECT @n=COUNT(*) FROM dbo.MovimientoBancario WHERE id_movimiento=@id_dep AND estado=N'Anulado';
    IF @n <> 1 THROW 50001, N'FALLO anulación movimiento bancario', 1;
    IF COL_LENGTH(N'dbo.MovimientoCaja',N'estado') IS NOT NULL
    BEGIN
        DECLARE @sql_chk NVARCHAR(MAX)=N'SELECT @n_out=COUNT(*) FROM dbo.MovimientoCaja WHERE id_movimiento=@id AND estado=N''Anulado''';
        EXEC sp_executesql @sql_chk, N'@id INT, @n_out INT OUTPUT', @id=@id_dep_mc, @n_out=@n OUTPUT;
        IF @n <> 1 THROW 50001, N'FALLO anulación egreso asociado', 1;
    END
    BEGIN TRY
        EXEC dbo.usp_MovimientoBancario_Anular @id_movimiento=@id_dep, @motivo=N'Otra vez', @id_usuario=@u;
        PRINT N'FALLO: doble anulación aceptada';
    END TRY
    BEGIN CATCH
        IF ERROR_MESSAGE() NOT LIKE N'%ya está anulado%' PRINT N'FALLO doble anulación: ' + ERROR_MESSAGE(); ELSE PRINT N'OK doble anulación rechazada';
    END CATCH

    -- Caso 5: conciliar/desconciliar y anulado no concilia
    EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id_mb, @conciliar=1, @id_usuario=@u;
    SELECT @n=COUNT(*) FROM dbo.MovimientoBancario WHERE id_movimiento=@id_mb AND conciliado=1;
    IF @n <> 1 THROW 50001, N'FALLO conciliar', 1;
    EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id_mb, @conciliar=0, @id_usuario=@u;
    SELECT @n=COUNT(*) FROM dbo.MovimientoBancario WHERE id_movimiento=@id_mb AND conciliado=0;
    IF @n <> 1 THROW 50001, N'FALLO desconciliar', 1;
    BEGIN TRY
        EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id_dep, @conciliar=1, @id_usuario=@u;
        PRINT N'FALLO: conciliar anulado';
    END TRY
    BEGIN CATCH
        IF ERROR_MESSAGE() NOT LIKE N'%anulado%' PRINT N'FALLO conciliar anulado: ' + ERROR_MESSAGE(); ELSE PRINT N'OK conciliar anulado rechazado';
    END CATCH

    -- Caso 6: listar/saldo
    EXEC dbo.usp_MovimientoBancario_Listar @id_cuenta=@cb, @desde=NULL, @hasta=NULL, @tipo=NULL, @estado=NULL, @conciliado=NULL, @id_usuario_consulta=@u;
    EXEC dbo.usp_MovimientoBancario_Saldo @id_cuenta=@cb, @id_usuario_consulta=@u;
    PRINT N'OK listar y saldo';

    ROLLBACK TRAN;
    PRINT N'022_TES02_OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRAN;
    PRINT N'022_TES02_FAIL';
    PRINT CONCAT(N'ERR ', ERROR_NUMBER(), N' L', ERROR_LINE(), N': ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO
