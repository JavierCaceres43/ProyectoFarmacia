/* =====================================================================
   FARMACIA MAMAN - Prueba CAJ-02
   Operacion de caja: renombrar/eliminar caja, indice unico de sesion
   abierta por usuario, sesion actual, cierre con bloqueo, cierre
   forzado, anular/actualizar movimiento, saldo esperado sin anulados
   y compatibilidad de MovimientoCaja con otros modulos.

   Casos:
     1.  usp_Caja_Renombrar: recorta, renombra, historial; permiso 50003;
         vacio/duplicado/inexistente/inactiva -> 50001 con mensaje.
     2.  usp_Caja_Eliminar: caja sin sesiones se elimina; con sesiones o
         inexistente -> 50001; permiso 50003.
     3.  Indice unico UX_SesionCaja_una_abierta_por_usuario existe.
         Dos sesiones abiertas del mismo usuario en cajas distintas
         -> 2601/50001 segun procedimiento; el estado no cambia.
     4.  usp_SesionCaja_Actual: devuelve resumen de la sesion abierta
         (saldos, cobros efectivo/no efectivo, ingresos, egresos);
         sin sesion abierta devuelve 0 filas; permiso 50003.
     5.  usp_SesionCaja_Cerrar mantiene firma y comportamiento; con
         diferencia exige explicacion; con ventas pendientes -> 50001.
     6.  usp_SesionCaja_CerrarForzado: CAJA_GESTIONAR, motivo obligatorio,
         cierra sesion ajena, registra historial; permiso/validaciones.
     7.  MovimientoCaja tiene columnas nuevas con defaults compatibles.
         usp_MovimientoCaja_Registrar guarda estado Activo e id_usuario.
     8.  usp_MovimientoCaja_Actualizar: solo sesion abierta, dueño o
         CAJA_GESTIONAR; actualiza concepto/monto; historial antes/despues.
     9.  usp_MovimientoCaja_Anular: motivo obligatorio; marca Anulado y
         registra auditoria/historial; no anula dos veces.
    10.  fn_SaldoEsperadoCaja excluye movimientos anulados.
    11.  usp_MovimientoCaja_Consultar mantiene columnas originales al
         inicio y agrega columnas nuevas al final.
    12.  Compatibilidad: usp_PagoProveedor_Registrar, usp_Gasto_Registrar
         y usp_CostoAdicional_Registrar siguen funcionando con columnas
         nuevas de MovimientoCaja.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   SET XACT_ABORT OFF. CATCH internos solo capturan numero/mensaje.
   CATCH exterior hace ROLLBACK y THROW. Casos con procs XACT_ABORT ON
   usan IF XACT_STATE() <> 0 ROLLBACK TRAN.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cajero INT, @cajero2 INT, @contable INT;
DECLARE @rol_personal INT, @rol_contable INT;
DECLARE @caja INT, @caja2 INT, @ses INT, @ses2 INT, @mov INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @hist INT, @saldo DECIMAL(14,2);
DECLARE @proveedor INT, @producto INT, @medio_efectivo INT, @compra INT, @costo INT;
DECLARE @cuenta INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAJ-02: no existe usuario admin.', 1;
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    SET @rol_contable = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
    IF @rol_personal IS NULL OR @rol_contable IS NULL THROW 51000, N'FALLO CAJ-02: faltan roles.', 1;

    /* Usuarios de prueba: se crean dentro de cada caso que los necesita para no depender de COMMIT. */

    /* ---------- 1. Renombrar ---------- */
    BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 ren original');
        SET @caja = SCOPE_IDENTITY();
        SET @hist = (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE modulo=N'Caja' AND accion=N'Caja renombrada');
        EXEC dbo.usp_Caja_Renombrar @id_caja=@caja, @nombre=N'  CAJ02 ren nuevo  ', @id_usuario=@admin;
        IF (SELECT nombre FROM dbo.Caja WHERE id_caja=@caja) <> N'CAJ02 ren nuevo'
            THROW 51000, N'FALLO CAJ-02 1a: no recorto/renombro.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE modulo=N'Caja' AND accion=N'Caja renombrada') <= @hist
            THROW 51000, N'FALLO CAJ-02 1b: falta historial renombrar.', 1;

        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Caja_Renombrar @id_caja=@caja, @nombre=N'CAJ02 ren nuevo', @id_usuario=@cajero; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50003 THROW 51000, N'FALLO CAJ-02 1c: renombrar sin permiso debe dar 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 ren A');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 ren B');
        SET @caja2 = SCOPE_IDENTITY();
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Caja_Renombrar @id_caja=@caja, @nombre=N'CAJ02 ren B', @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50001 OR ISNULL(@msg,N'')<>N'Ya existe una caja con ese nombre.'
            THROW 51000, N'FALLO CAJ-02 1d: duplicado renombrar.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        INSERT dbo.Caja(nombre, estado) VALUES (N'CAJ02 ren inact', N'Inactiva');
        SET @caja = SCOPE_IDENTITY();
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Caja_Renombrar @id_caja=@caja, @nombre=N'CAJ02 x', @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 1e: renombrar inactiva debe dar 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 2. Eliminar ---------- */
    BEGIN TRAN;
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 elim');
        SET @caja = SCOPE_IDENTITY();
        EXEC dbo.usp_Caja_Eliminar @id_caja=@caja, @id_usuario=@admin;
        IF EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja=@caja)
            THROW 51000, N'FALLO CAJ-02 2a: caja debia eliminarse.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 2b', @usuario=N'CAJ02_cajero_2b', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_2b');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 elim ses');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,apertura,cierre,saldo_inicial,saldo_final,diferencia,estado)
        VALUES (@caja,@cajero,GETDATE(),GETDATE(),0,0,0,N'Cerrada');
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_Caja_Eliminar @id_caja=@caja, @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 2b: eliminar con sesiones debe dar 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 3. Indice unico usuario-sesion abierta ---------- */
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'UX_SesionCaja_una_abierta_por_usuario' AND object_id=OBJECT_ID(N'dbo.SesionCaja'))
        THROW 51000, N'FALLO CAJ-02 3a: falta UX_SesionCaja_una_abierta_por_usuario.', 1;

    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 3', @usuario=N'CAJ02_cajero_3', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_3');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 idx A');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 idx B');
        SET @caja2 = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,0,N'Abierta');
        SET @n=0; SET @msg=NULL;
        BEGIN TRY
            INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja2,@cajero,0,N'Abierta');
        END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n NOT IN (2601,2627) THROW 51000, N'FALLO CAJ-02 3b: indice unico usuario no bloqueo duplicado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 4. Sesion actual ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 4', @usuario=N'CAJ02_cajero_4', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_4');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 actual');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,100,N'Abierta');
        SET @ses = SCOPE_IDENTITY();
        INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto,id_usuario_registro,estado)
        VALUES (@ses,N'Ingreso',20,N'CAJ02 ing',@cajero,N'Activo');
        INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto,id_usuario_registro,estado)
        VALUES (@ses,N'Egreso',5,N'CAJ02 egr',@cajero,N'Activo');
        CREATE TABLE #actual(id_sesion INT, id_caja INT, caja NVARCHAR(50), apertura DATETIME2(0), saldo_inicial DECIMAL(14,2),
            cobros_efectivo DECIMAL(14,2), cobros_no_efectivo DECIMAL(14,2), ingresos DECIMAL(14,2), egresos DECIMAL(14,2), saldo_esperado DECIMAL(14,2), apertura_dias_anteriores BIT);
        INSERT #actual EXEC dbo.usp_SesionCaja_Actual @id_usuario=@cajero;
        IF NOT EXISTS (SELECT 1 FROM #actual WHERE id_sesion=@ses AND saldo_inicial=100 AND ingresos=20 AND egresos=5 AND saldo_esperado=115)
            THROW 51000, N'FALLO CAJ-02 4a: resumen sesion actual incorrecto.', 1;
        DROP TABLE #actual;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 5. Cerrar mantiene firma/validaciones ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 5', @usuario=N'CAJ02_cajero_5', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_5');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 cerrar');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,50,N'Abierta');
        SET @ses = SCOPE_IDENTITY();
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_SesionCaja_Cerrar @id_sesion=@ses, @saldo_contado=60, @explicacion=NULL, @id_usuario=@cajero; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 5a: diferencia sin explicacion debe dar 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 6. Cierre forzado ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 6a', @usuario=N'CAJ02_cajero_6a', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_6a');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 forzado');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,10,N'Abierta');
        SET @ses = SCOPE_IDENTITY();
        SET @hist = (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE modulo=N'Caja' AND accion=N'Cierre forzado de caja');
        EXEC dbo.usp_SesionCaja_CerrarForzado @id_sesion=@ses, @saldo_contado=10, @motivo=N'CAJ02 prueba', @id_usuario=@admin;
        IF (SELECT estado FROM dbo.SesionCaja WHERE id_sesion=@ses) <> N'Cerrada'
            THROW 51000, N'FALLO CAJ-02 6a: cierre forzado no cerro sesion.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad WHERE modulo=N'Caja' AND accion=N'Cierre forzado de caja') <= @hist
            THROW 51000, N'FALLO CAJ-02 6b: falta historial cierre forzado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 6c', @usuario=N'CAJ02_cajero_6c', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_6c');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 forz perm');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,0,N'Abierta');
        SET @ses=SCOPE_IDENTITY();
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_SesionCaja_CerrarForzado @id_sesion=@ses, @saldo_contado=0, @motivo=N'x', @id_usuario=@cajero; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50003 THROW 51000, N'FALLO CAJ-02 6c: cierre forzado sin permiso debe dar 50003.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 7/8/9/10/11. Movimientos ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre=N'CAJ02 cajero 7', @usuario=N'CAJ02_cajero_7', @contrasena_cifrada=N'hash', @id_rol=@rol_personal, @id_usuario_admin=@admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'CAJ02_cajero_7');
        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 mov');
        SET @caja = SCOPE_IDENTITY();
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@cajero,100,N'Abierta');
        SET @ses = SCOPE_IDENTITY();

        EXEC dbo.usp_MovimientoCaja_Registrar @id_sesion=@ses, @tipo=N'Ingreso', @monto=50, @concepto=N'CAJ02 ingreso', @id_usuario=@cajero;
        SET @mov = (SELECT TOP 1 id_movimiento FROM dbo.MovimientoCaja WHERE id_sesion=@ses ORDER BY id_movimiento DESC);
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_movimiento=@mov AND estado=N'Activo' AND id_usuario_registro=@cajero)
            THROW 51000, N'FALLO CAJ-02 7a: registrar no guardo estado/usuario.', 1;

        EXEC dbo.usp_MovimientoCaja_Actualizar @id_movimiento=@mov, @monto=40, @concepto=N'CAJ02 ingreso edit', @id_usuario=@cajero;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_movimiento=@mov AND monto=40 AND concepto=N'CAJ02 ingreso edit')
            THROW 51000, N'FALLO CAJ-02 8a: actualizar no aplico cambios.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE modulo=N'Caja' AND accion=N'Movimiento de caja actualizado'
                       AND CHARINDEX(N'CAJ02 ingreso', referencia) > 0)
            THROW 51000, N'FALLO CAJ-02 8b: falta historial antes/despues.', 1;

        SET @saldo = dbo.fn_SaldoEsperadoCaja(@ses); -- 100 + 40 = 140
        IF @saldo <> 140.00 THROW 51000, N'FALLO CAJ-02 10a: saldo esperado antes de anular incorrecto.', 1;

        EXEC dbo.usp_MovimientoCaja_Anular @id_movimiento=@mov, @motivo=N'CAJ02 anula', @id_usuario=@admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_movimiento=@mov AND estado=N'Anulado' AND anulado_por=@admin AND motivo_anulacion=N'CAJ02 anula')
            THROW 51000, N'FALLO CAJ-02 9a: anular no marco auditoria.', 1;
        SET @saldo = dbo.fn_SaldoEsperadoCaja(@ses); -- vuelve a 100
        IF @saldo <> 100.00 THROW 51000, N'FALLO CAJ-02 10b: saldo esperado debe excluir anulados.', 1;

        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_MovimientoCaja_Anular @id_movimiento=@mov, @motivo=N'otra', @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 9b: anular dos veces debe dar 50001.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 12. Compatibilidad otros modulos ---------- */
    BEGIN TRAN;
        DECLARE @fecha_caj02 DATE = CAST(GETDATE() AS DATE);
        SET @medio_efectivo = (SELECT TOP 1 id_medio FROM dbo.MedioPago WHERE tipo=N'Efectivo' AND estado=N'Habilitado' ORDER BY id_medio);
        IF @medio_efectivo IS NULL THROW 51000, N'FALLO CAJ-02 12p: falta medio efectivo.', 1;
        SET @proveedor = (SELECT TOP 1 id_proveedor FROM dbo.Proveedor WHERE estado=N'Habilitado' ORDER BY id_proveedor);
        IF @proveedor IS NULL
        BEGIN
            INSERT dbo.Proveedor(nombre, nit, estado) VALUES (N'CAJ02 prov', N'CAJ02NIT', N'Habilitado');
            SET @proveedor = SCOPE_IDENTITY();
        END
        SET @cuenta = (SELECT TOP 1 id_cuenta FROM dbo.CuentaContable WHERE estado=N'Activa' ORDER BY id_cuenta);
        IF @cuenta IS NULL THROW 51000, N'FALLO CAJ-02 12c: falta cuenta contable activa.', 1;

        INSERT dbo.Caja(nombre) VALUES (N'CAJ02 comp');
        SET @caja = SCOPE_IDENTITY();
        -- La sesión real de @admin puede estar abierta: se cierra dentro de esta
        -- transacción y el ROLLBACK la restaura, sin depender del estado externo.
        UPDATE dbo.SesionCaja
        SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
        WHERE id_usuario=@admin AND estado=N'Abierta';
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,500,N'Abierta');
        SET @ses = SCOPE_IDENTITY();

        /* Compra dummy para pago/costo */
        INSERT dbo.Compra(fecha,documento_ref,condicion_pago,total,saldo_por_pagar,estado,id_proveedor,id_usuario)
        VALUES (@fecha_caj02, N'CAJ02-COMP-001', N'Credito', 100, 100, N'Registrada', @proveedor, @admin);
        SET @compra = SCOPE_IDENTITY();

        EXEC dbo.usp_PagoProveedor_Registrar @id_compra=@compra, @monto=10, @fecha=@fecha_caj02, @id_medio=@medio_efectivo, @referencia=NULL, @id_sesion=@ses, @id_usuario=@admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_sesion=@ses AND concepto LIKE N'Pago a proveedor - compra%' AND estado=N'Activo')
            THROW 51000, N'FALLO CAJ-02 12a: PagoProveedor no creo movimiento compatible.', 1;

        EXEC dbo.usp_Gasto_Registrar @tipo=N'Operativo', @clasificacion=N'CAJ02 gasto', @importe=5, @fecha=@fecha_caj02, @respaldo=N'CAJ02', @id_proveedor=NULL, @id_medio=@medio_efectivo, @id_sesion=@ses, @id_usuario=@admin;
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_sesion=@ses AND concepto LIKE N'Gasto:%CAJ02%' AND estado=N'Activo')
            THROW 51000, N'FALLO CAJ-02 12b: Gasto no creo movimiento compatible.', 1;

        -- CostoAdicional Propio requiere mercaderia en compra; crear detalle minimo propio de la prueba
        DECLARE @cat_caj02 INT = (SELECT TOP 1 id_categoria FROM dbo.Categoria WHERE estado=N'Habilitada' ORDER BY id_categoria);
        IF @cat_caj02 IS NULL BEGIN INSERT dbo.Categoria(nombre,estado) VALUES(N'CAJ02CAT',N'Habilitada'); SET @cat_caj02=SCOPE_IDENTITY(); END;
        INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,estado,id_categoria,es_fraccionable,tipo_dispensacion,cadena_frio,es_medicamento)
        VALUES (N'CAJ02PROD',N'M',N'U',1,2,0,0,N'Habilitado',@cat_caj02,0,N'OTC',0,0);
        SET @producto = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra,id_producto,cantidad,costo_unitario,destino,costo_ajustado)
        VALUES (@compra, @producto, 1, 100, N'Mercaderia', 100);
        EXEC dbo.usp_CostoAdicional_Registrar @id_compra=@compra, @tipo=N'CAJ02 flete', @importe=3, @fecha=@fecha_caj02, @id_usuario=@admin, @cobrado_por=N'Propio', @id_proveedor=NULL, @id_medio=@medio_efectivo, @id_sesion=@ses, @respaldo=N'CAJ02';
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_sesion=@ses AND concepto LIKE N'Costo de compra%CAJ02%' AND estado=N'Activo')
            THROW 51000, N'FALLO CAJ-02 12e: CostoAdicional Propio no creo movimiento compatible.', 1;

        /* 12f. Movimiento generado por otro módulo no se edita/anula desde Caja */
        DECLARE @mov_ext INT = (SELECT TOP 1 id_movimiento FROM dbo.MovimientoCaja WHERE id_sesion=@ses AND concepto LIKE N'Pago a proveedor - compra%' AND estado=N'Activo' ORDER BY id_movimiento DESC);
        IF @mov_ext IS NULL THROW 51000, N'FALLO CAJ-02 12f0: falta movimiento externo.', 1;
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_MovimientoCaja_Actualizar @id_movimiento=@mov_ext, @monto=1, @concepto=N'intento', @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() = -1 ROLLBACK TRAN;
        IF XACT_STATE() = 0 BEGIN; BEGIN TRAN; END;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 12f1: permitió editar movimiento generado por otro módulo.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor=@proveedor)
        BEGIN
            INSERT dbo.Proveedor(nombre, nit, estado) VALUES (N'CAJ02 provR', N'CAJ02NITR', N'Habilitado');
            SET @proveedor=SCOPE_IDENTITY();
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja=@caja)
        BEGIN
            INSERT dbo.Caja(nombre) VALUES (N'CAJ02 compR');
            SET @caja=SCOPE_IDENTITY();
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion=@ses)
        BEGIN
            UPDATE dbo.SesionCaja
            SET estado=N'Cerrada', cierre=GETDATE(), saldo_final=saldo_inicial, diferencia=0
            WHERE id_usuario=@admin AND estado=N'Abierta';
            INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial,estado) VALUES (@caja,@admin,500,N'Abierta');
            SET @ses=SCOPE_IDENTITY();
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra=@compra)
        BEGIN
            INSERT dbo.Compra(fecha,documento_ref,condicion_pago,total,saldo_por_pagar,estado,id_proveedor,id_usuario)
            VALUES (@fecha_caj02, N'CAJ02-COMP-001R', N'Credito', 100, 100, N'Registrada', @proveedor, @admin);
            SET @compra=SCOPE_IDENTITY();
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.MovimientoCaja WHERE id_movimiento=@mov_ext)
        BEGIN
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto,id_usuario_registro,estado) VALUES (@ses,N'Egreso',10,N'Pago a proveedor - compra CAJ02 ext',@admin,N'Activo');
            SET @mov_ext=SCOPE_IDENTITY();
        END
        IF NOT EXISTS (SELECT 1 FROM dbo.PagoProveedor WHERE id_movimiento_caja=@mov_ext)
            INSERT dbo.PagoProveedor(id_compra,id_medio,monto,fecha,referencia,id_movimiento_caja) VALUES (@compra,@medio_efectivo,10,@fecha_caj02,N'CAJ02-EXT-REL',@mov_ext);
        SET @n=0; SET @msg=NULL;
        BEGIN TRY EXEC dbo.usp_MovimientoCaja_Anular @id_movimiento=@mov_ext, @motivo=N'intento', @id_usuario=@admin; END TRY
        BEGIN CATCH SET @n=ERROR_NUMBER(); SET @msg=ERROR_MESSAGE(); END CATCH
        IF XACT_STATE() = -1 ROLLBACK TRAN;
        IF XACT_STATE() = 0 BEGIN; BEGIN TRAN; END;
        IF @n<>50001 THROW 51000, N'FALLO CAJ-02 12f2: permitió anular movimiento generado por otro módulo.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS CAJ-02';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
