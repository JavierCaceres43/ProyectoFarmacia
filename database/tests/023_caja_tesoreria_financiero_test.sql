/* =====================================================================
   FARMACIA MAMAN - Prueba 023: CAJA/TESORERÍA consistencia financiera
   Casos:
     1. Saldo inicial de cuenta bancaria y saldo actual correcto.
     2. Saldo inicial negativo rechazado (mensaje verificado).
     3. Transferencia entre cuentas propias: dos piernas, saldos y sin asiento.
     4. Transferencias inválidas: misma cuenta, distinta moneda, inactiva,
        alta directa con tipo Transferencia.
     5. No se puede anular una pierna de transferencia.
     6. Conciliar/desconciliar en transacción; anulado no concilia.
     7. fn_SaldoEsperadoCaja cuenta solo efectivo (excluye QR).
     8. Depósito desde caja valida dueño de la sesión.
     9. Motivo del cierre forzado visible en reporte de diferencias.
    10. Resumen financiero devuelve saldos por cuenta y cajas abiertas.
   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   SET XACT_ABORT OFF; CATCH internos capturan número/mensaje sin ROLLBACK;
   cada caso con XACT_ABORT ON se aísla con BEGIN TRAN y se revierte fuera
   del CATCH. CATCH exterior hace ROLLBACK y THROW.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

BEGIN TRY
    DECLARE @admin INT, @rol INT, @cta INT;
    DECLARE @cb1 INT, @cb2 INT, @cb3 INT, @cb4 INT, @cb5 INT, @cb6 INT;
    DECLARE @id1 INT, @id2 INT, @grupo UNIQUEIDENTIFIER;
    DECLARE @n INT, @msg NVARCHAR(4000), @saldo DECIMAL(14,2);
    DECLARE @caja INT, @ses INT, @venta INT, @medio_efectivo INT, @medio_qr INT, @otro INT;
    DECLARE @desde DATE = DATEADD(DAY,-1,CAST(GETDATE() AS DATE));
    DECLARE @hasta DATE = DATEADD(DAY, 1,CAST(GETDATE() AS DATE));

    SET @admin = (SELECT TOP 1 u.id_usuario FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol=u.id_rol
                  WHERE r.nombre IN (N'Administradora',N'Administrador') AND u.estado=N'Habilitado'
                  ORDER BY u.id_usuario);
    IF @admin IS NULL THROW 51000, N'FALLO 023: no existe usuario administrador.', 1;
    SET @rol = (SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@admin);
    SET @cta = (SELECT TOP 1 id_cuenta FROM dbo.CuentaContable WHERE estado=N'Activa' ORDER BY id_cuenta);
    IF @cta IS NULL THROW 51000, N'FALLO 023: falta cuenta contable activa.', 1;

    /* ---------- 1. Saldo inicial y saldo actual ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0001', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=100.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE banco=N'023 Banco' AND numero=N'023-0001';
        IF @cb1 IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE id_cuenta=@cb1 AND saldo_inicial=100.00)
            THROW 51000, N'FALLO 023 1a: saldo inicial no persistió.', 1;

        EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb1, @tipo=N'Depósito', @monto=50.00,
             @referencia=N'023DEP', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@admin;
        EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb1, @tipo=N'Retiro', @monto=20.00,
             @referencia=N'023RET', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@admin;

        CREATE TABLE #saldo1 (saldo DECIMAL(14,2));
        INSERT #saldo1 EXEC dbo.usp_MovimientoBancario_Saldo @id_cuenta=@cb1, @id_usuario_consulta=@admin;
        SELECT @saldo=saldo FROM #saldo1;
        DROP TABLE #saldo1;
        IF @saldo <> 130.00 THROW 51000, N'FALLO 023 1b: saldo actual incorrecto.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 2. Saldo inicial negativo ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0002', @moneda=N'BOB',
                 @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=-1.00;
            THROW 51000, N'FALLO 023 2: saldo inicial negativo aceptado.', 1;
        END TRY
        BEGIN CATCH
            SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'saldo inicial no puede ser negativo',@msg)=0
            THROW 51000, N'FALLO 023 2: mensaje de saldo negativo incorrecto.', 1;

    /* ---------- 3. Transferencia con contrapartida ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0003', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=200.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0003';
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0004', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=50.00;
        SELECT @cb2=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0004';

        CREATE TABLE #tr (id_salida INT, id_entrada INT, id_grupo_transferencia UNIQUEIDENTIFIER);
        INSERT #tr EXEC dbo.usp_MovimientoBancario_Transferencia
             @id_cuenta_origen=@cb1, @id_cuenta_destino=@cb2, @monto=40.00,
             @id_usuario=@admin, @referencia=N'023TR', @fecha=NULL;
        SELECT @id1=id_salida, @id2=id_entrada, @grupo=id_grupo_transferencia FROM #tr;
        DROP TABLE #tr;

        IF @id1 IS NULL OR @id2 IS NULL OR @grupo IS NULL
            THROW 51000, N'FALLO 023 3a: transferencia no devolvió sus dos piernas.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoBancario WHERE id_grupo_transferencia=@grupo AND estado=N'Activo') <> 2
            THROW 51000, N'FALLO 023 3b: número de piernas incorrecto.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoBancario WHERE id_movimiento=@id1 AND id_cuenta=@cb1 AND id_cuenta_destino=@cb2 AND monto=40.00)
           OR NOT EXISTS (SELECT 1 FROM dbo.MovimientoBancario WHERE id_movimiento=@id2 AND id_cuenta=@cb2 AND id_cuenta_origen=@cb1 AND monto=40.00)
            THROW 51000, N'FALLO 023 3c: piernas de transferencia inconsistentes.', 1;

        CREATE TABLE #s1 (saldo DECIMAL(14,2));
        INSERT #s1 EXEC dbo.usp_MovimientoBancario_Saldo @id_cuenta=@cb1, @id_usuario_consulta=@admin;
        SELECT @saldo=saldo FROM #s1;
        IF @saldo <> 160.00 THROW 51000, N'FALLO 023 3d: saldo origen incorrecto.', 1;
        TRUNCATE TABLE #s1;
        INSERT #s1 EXEC dbo.usp_MovimientoBancario_Saldo @id_cuenta=@cb2, @id_usuario_consulta=@admin;
        SELECT @saldo=saldo FROM #s1;
        DROP TABLE #s1;
        IF @saldo <> 90.00 THROW 51000, N'FALLO 023 3e: saldo destino incorrecto.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen=N'Transferencia')
            THROW 51000, N'FALLO 023 3f: no se inventaron modelos contables para transferencias.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 4a. Misma cuenta ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Transferencia @id_cuenta_origen=@cb1, @id_cuenta_destino=@cb1,
                 @monto=1.00, @id_usuario=@admin;
            THROW 51000, N'FALLO 023 4a: misma cuenta aceptada.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'dos cuentas propias distintas',@msg)=0
            THROW 51000, N'FALLO 023 4a: mensaje incorrecto.', 1;

    /* ---------- 4b. Distinta moneda ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco USD', @numero=N'023-0005', @moneda=N'USD',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb3=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0005';
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0006', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb4=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0006';
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Transferencia @id_cuenta_origen=@cb3, @id_cuenta_destino=@cb4,
                 @monto=1.00, @id_usuario=@admin;
            THROW 51000, N'FALLO 023 4b: distinta moneda aceptada.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'distinta moneda',@msg)=0
            THROW 51000, N'FALLO 023 4b: mensaje incorrecto.', 1;

    /* ---------- 4c. Cuenta inactiva ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0007', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb5=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0007';
        EXEC dbo.usp_CuentaBancaria_Inactivar @id_cuenta=@cb5, @id_usuario=@admin;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0007-dest', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb2=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0007-dest';
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Transferencia @id_cuenta_origen=@cb5, @id_cuenta_destino=@cb2,
                 @monto=1.00, @id_usuario=@admin;
            THROW 51000, N'FALLO 023 4c: cuenta inactiva aceptada.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'deben estar activas',@msg)=0
            THROW 51000, N'FALLO 023 4c: mensaje incorrecto.', 1;

    /* ---------- 4d. Alta directa con tipo Transferencia ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0008', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb6=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0008';
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb6, @tipo=N'Transferencia', @monto=1.00,
                 @referencia=NULL, @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@admin;
            THROW 51000, N'FALLO 023 4d: transferencia suelta aceptada.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'usp_MovimientoBancario_Transferencia',@msg)=0
            THROW 51000, N'FALLO 023 4d: mensaje incorrecto.', 1;

    /* ---------- 5. No anular pierna de transferencia ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0009', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=30.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0009';
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0010', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=30.00;
        SELECT @cb2=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0010';
        CREATE TABLE #tr2 (id_salida INT, id_entrada INT, id_grupo_transferencia UNIQUEIDENTIFIER);
        INSERT #tr2 EXEC dbo.usp_MovimientoBancario_Transferencia @id_cuenta_origen=@cb1, @id_cuenta_destino=@cb2,
             @monto=5.00, @id_usuario=@admin, @referencia=N'023TR2', @fecha=NULL;
        SELECT @id1=id_salida FROM #tr2;
        DROP TABLE #tr2;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Anular @id_movimiento=@id1, @motivo=N'023 anula pierna', @id_usuario=@admin;
            THROW 51000, N'FALLO 023 5: pierna de transferencia anulada.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'no se anulan por separado',@msg)=0
            THROW 51000, N'FALLO 023 5: mensaje incorrecto.', 1;

    /* ---------- 6. Conciliación transaccional ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0011', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=10.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0011';
        EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb1, @tipo=N'Depósito', @monto=25.00,
             @referencia=N'023CONC', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@admin;
        SELECT @id1=id_movimiento FROM dbo.MovimientoBancario WHERE referencia=N'023CONC' AND id_cuenta=@cb1;
        EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id1, @conciliar=1, @id_usuario=@admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoBancario WHERE id_movimiento=@id1 AND conciliado=1)
            THROW 51000, N'FALLO 023 6a: no concilió.', 1;
        EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id1, @conciliar=0, @id_usuario=@admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoBancario WHERE id_movimiento=@id1 AND conciliado=0)
            THROW 51000, N'FALLO 023 6b: no desconcilió.', 1;
        EXEC dbo.usp_MovimientoBancario_Anular @id_movimiento=@id1, @motivo=N'023 anula', @id_usuario=@admin;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_Conciliar @id_movimiento=@id1, @conciliar=1, @id_usuario=@admin;
            THROW 51000, N'FALLO 023 6c: concilió movimiento anulado.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'anulado',@msg)=0
            THROW 51000, N'FALLO 023 6: mensaje incorrecto.', 1;

    /* ---------- 7. Saldo esperado solo efectivo ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'023 caja arqueo');
        SET @caja=SCOPE_IDENTITY();
        -- La sesión real de @admin puede estar abierta: se cierra dentro de esta
        -- transacción y el ROLLBACK la restaura.
        UPDATE dbo.SesionCaja
        SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
        WHERE id_usuario=@admin AND estado=N'Abierta';
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,100.00,N'Abierta');
        SET @ses=SCOPE_IDENTITY();
        SET @medio_efectivo = (SELECT TOP 1 id_medio FROM dbo.MedioPago WHERE tipo=N'Efectivo' AND estado=N'Habilitado' ORDER BY id_medio);
        IF @medio_efectivo IS NULL THROW 51000, N'FALLO 023 7a: falta medio Efectivo.', 1;
        EXEC dbo.usp_MedioPago_Registrar @nombre=N'023 QR', @tipo=N'NoEfectivo', @exige_referencia=1,
             @id_cuenta_contable=@cta, @id_cuenta_bancaria=NULL, @id_usuario=@admin;
        SELECT @medio_qr=id_medio FROM dbo.MedioPago WHERE nombre=N'023 QR';
        INSERT dbo.Venta(total,id_usuario,id_sesion) VALUES (100.00,@admin,@ses);
        SET @venta=SCOPE_IDENTITY();
        INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia) VALUES (@venta,@medio_efectivo,@ses,30.00,N'023EF');
        INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia) VALUES (@venta,@medio_qr,@ses,70.00,N'023QR');
        SET @saldo=dbo.fn_SaldoEsperadoCaja(@ses);
        IF @saldo <> 130.00 THROW 51000, N'FALLO 023 7b: el saldo esperado incluyó cobro QR.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 8. Depósito desde caja valida dueño de sesión ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'023 caja depósito');
        SET @caja=SCOPE_IDENTITY();
        -- La sesión real de @admin puede estar abierta: se cierra dentro de esta
        -- transacción y el ROLLBACK la restaura.
        UPDATE dbo.SesionCaja
        SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
        WHERE id_usuario=@admin AND estado=N'Abierta';
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,100.00,N'Abierta');
        SET @ses=SCOPE_IDENTITY();
        INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,estado,id_rol)
        VALUES (N'023 otro', CONCAT(N'023_otro_',RIGHT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),N'-',N''),12)), N'023HASH', N'Habilitado', @rol);
        SET @otro=SCOPE_IDENTITY();
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0012', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=0.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0012';
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja @id_cuenta=@cb1, @id_sesion=@ses, @monto=10.00,
                 @referencia=N'023DEPOTRO', @id_usuario=@otro;
            THROW 51000, N'FALLO 023 8a: otro usuario debitó sesión ajena.', 1;
        END TRY BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 OR CHARINDEX(N'pertenece a otro usuario',@msg)=0
            THROW 51000, N'FALLO 023 8: mensaje incorrecto.', 1;

    IF XACT_STATE() = 0 BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'023 caja depósito propio');
        SET @caja=SCOPE_IDENTITY();
        -- La sesión real de @admin puede estar abierta: se cierra dentro de esta
        -- transacción y el ROLLBACK la restaura.
        UPDATE dbo.SesionCaja
        SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
        WHERE id_usuario=@admin AND estado=N'Abierta';
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,100.00,N'Abierta');
        SET @ses=SCOPE_IDENTITY();
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco', @numero=N'023-0013', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=0.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0013';
        EXEC dbo.usp_MovimientoBancario_DepositoDesdeCaja @id_cuenta=@cb1, @id_sesion=@ses, @monto=10.00,
             @referencia=N'023DEPPROPIO', @id_usuario=@admin;
        IF (SELECT COUNT(*) FROM dbo.MovimientoCaja WHERE id_sesion=@ses AND tipo=N'Egreso' AND monto=10.00) <> 1
            THROW 51000, N'FALLO 023 8b: depósito propio no generó egreso.', 1;
        IF (SELECT COUNT(*) FROM dbo.MovimientoBancario WHERE id_cuenta=@cb1 AND referencia=N'023DEPPROPIO' AND tipo=N'Depósito') <> 1
            THROW 51000, N'FALLO 023 8c: depósito propio no generó movimiento bancario.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 9. Cierre forzado visible en reporte ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'023 caja forzado');
        SET @caja=SCOPE_IDENTITY();
        -- La sesión real de @admin puede estar abierta: el ROLLBACK la restaura.
        UPDATE dbo.SesionCaja
        SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
        WHERE id_usuario=@admin AND estado=N'Abierta';
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,10.00,N'Abierta');
        SET @ses=SCOPE_IDENTITY();
        EXEC dbo.usp_SesionCaja_CerrarForzado @id_sesion=@ses, @saldo_contado=8.00,
             @motivo=N'023 motivo forzado', @id_usuario=@admin;
        CREATE TABLE #dif (
            id_sesion INT, id_caja INT, caja NVARCHAR(50) COLLATE DATABASE_DEFAULT,
            id_usuario INT, cajero NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            apertura DATETIME2(0), cierre DATETIME2(0),
            saldo_inicial DECIMAL(14,2), saldo_final DECIMAL(14,2), diferencia DECIMAL(14,2),
            saldo_esperado DECIMAL(14,2), explicacion NVARCHAR(200) COLLATE DATABASE_DEFAULT
        );
        INSERT #dif
        EXEC dbo.usp_Reporte_DiferenciasCaja @desde=@desde, @hasta=@hasta, @id_usuario=NULL, @id_usuario_consulta=@admin;
        IF NOT EXISTS (SELECT 1 FROM #dif WHERE id_sesion=@ses AND CHARINDEX(N'023 motivo forzado',explicacion)>0)
            THROW 51000, N'FALLO 023 9: motivo del cierre forzado no visible en reporte.', 1;
        DROP TABLE #dif;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 10. Resumen financiero ---------- */
    IF XACT_STATE() = 0 BEGIN TRAN;
        EXEC dbo.usp_CuentaBancaria_Registrar @banco=N'023 Banco Resumen', @numero=N'023-0014', @moneda=N'BOB',
             @id_cuenta_contable=@cta, @id_usuario=@admin, @saldo_inicial=100.00;
        SELECT @cb1=id_cuenta FROM dbo.CuentaBancaria WHERE numero=N'023-0014';
        EXEC dbo.usp_MovimientoBancario_Registrar @id_cuenta=@cb1, @tipo=N'Depósito', @monto=20.00,
             @referencia=N'023RES', @fecha=NULL, @id_sesion=NULL, @id_movimiento_caja=NULL, @id_usuario=@admin;
        CREATE TABLE #res (
            tipo_registro NVARCHAR(20) COLLATE DATABASE_DEFAULT,
            id_registro INT,
            nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
            detalle NVARCHAR(30) COLLATE DATABASE_DEFAULT,
            moneda NVARCHAR(3) COLLATE DATABASE_DEFAULT,
            estado NVARCHAR(10) COLLATE DATABASE_DEFAULT,
            saldo_inicial DECIMAL(14,2),
            saldo_actual DECIMAL(14,2),
            saldo_esperado DECIMAL(14,2),
            movimientos_conciliados INT,
            movimientos_activos INT,
            id_sesion INT,
            apertura DATETIME2(0),
            cierre DATETIME2(0)
        );
        INSERT #res
        EXEC dbo.usp_ResumenFinanciero @id_usuario_consulta=@admin;
        IF NOT EXISTS (SELECT 1 FROM #res WHERE tipo_registro=N'Cuenta' AND id_registro=@cb1 AND saldo_actual=120.00)
            THROW 51000, N'FALLO 023 10: resumen financiero incorrecto.', 1;
        DROP TABLE #res;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'023_FINANCIERO_OK';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRAN;
    PRINT CONCAT(N'023_FINANCIERO_FAIL ERR ', ERROR_NUMBER(), N' L', ERROR_LINE(), N': ', ERROR_MESSAGE());
    THROW;
END CATCH;
GO
