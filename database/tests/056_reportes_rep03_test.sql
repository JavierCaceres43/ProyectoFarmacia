/* =====================================================================
   FARMACIA MAMAN - Prueba REP-03
   Balance de comprobación: totales, cuadre, acumulado, sin movimiento.

   Casos:
     1. Rango simple.
     2. @acumulado=1 desde el inicio.
     3. @incluir_sin_movimiento=1.
     4. Sin permiso CONTABILIDAD_CONSULTAR -> 50003 + mensaje.
     5. Rango sin movimientos -> TOTAL en cero, cuadra=1.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK; no deja datos.
   CATCH interno solo captura ERROR_NUMBER/ERROR_MESSAGE sin ROLLBACK.
   CATCH externo hace ROLLBACK y THROW. XACT_ABORT OFF.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

CREATE TABLE #resultados (
    codigo NVARCHAR(20) COLLATE DATABASE_DEFAULT,
    nombre NVARCHAR(100) COLLATE DATABASE_DEFAULT,
    tipo NVARCHAR(12) COLLATE DATABASE_DEFAULT,
    total_debe DECIMAL(14,2),
    total_haber DECIMAL(14,2),
    saldo_deudor DECIMAL(14,2),
    saldo_acreedor DECIMAL(14,2),
    cuadra BIT
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-03: no existe usuario.', 1;

    DECLARE @a INT, @b INT, @c INT, @d INT, @periodo INT, @asiento1 INT, @asiento2 INT;
    DECLARE @desde DATE='2026-02-01', @hasta DATE='2026-02-28';
    DECLARE @anio SMALLINT=2026, @mes TINYINT=1;
    DECLARE @id_origen_base INT=(SELECT COALESCE(MAX(id_origen),0)+1 FROM dbo.Asiento WHERE tipo_origen=N'Ajuste');

    WHILE EXISTS (SELECT 1 FROM dbo.PeriodoContable WHERE anio=@anio AND mes=@mes)
    BEGIN
        SET @anio += 1;
    END;
    INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio);
    SET @periodo=SCOPE_IDENTITY();

    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza)
    VALUES (N'REP03-A',N'REP03 Cuenta A',N'Activo',N'Deudora');
    SET @a=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza)
    VALUES (N'REP03-B',N'REP03 Cuenta B',N'Pasivo',N'Acreedora');
    SET @b=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza)
    VALUES (N'REP03-C',N'REP03 Cuenta C',N'Ingreso',N'Acreedora');
    SET @c=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza)
    VALUES (N'REP03-D',N'REP03 Cuenta D',N'Pasivo',N'Acreedora');
    SET @d=SCOPE_IDENTITY();

    /* Asiento previo 2026-01-10: A 100 / B 100. */
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2026-01-10',100,100,N'Ajuste',@id_origen_base,N'REP03 previo',@periodo);
    SET @asiento1=SCOPE_IDENTITY();
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES (@asiento1,@a,100,0);
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES (@asiento1,@b,0,100);

    /* Asiento rango 2026-02-05: A 50 / D 20 + B 30. */
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2026-02-05',50,50,N'Ajuste',@id_origen_base+1,N'REP03 rango',@periodo);
    SET @asiento2=SCOPE_IDENTITY();
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES (@asiento2,@a,50,0);
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES (@asiento2,@d,0,20);
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES (@asiento2,@b,0,30);

    /* Caso 1 */
    INSERT #resultados EXEC dbo.usp_Reporte_BalanceComprobacion
        @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE codigo=N'REP03-A' AND total_debe=50 AND total_haber=0 AND saldo_deudor=50 AND saldo_acreedor=0
    ) THROW 51000, N'FALLÓ REP-03 1a: cuenta A incorrecta.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-B' AND total_haber=30 AND saldo_acreedor=30)
        THROW 51000, N'FALLÓ REP-03 1b: cuenta B incorrecta.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-D' AND total_haber=20)
        THROW 51000, N'FALLÓ REP-03 1c: cuenta D incorrecta.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-C')
        THROW 51000, N'FALLÓ REP-03 1d: aparece cuenta sin movimiento.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE codigo=N'TOTAL' AND nombre=N'Total general' AND tipo IS NULL
          AND total_debe=50 AND total_haber=50 AND saldo_deudor=50 AND saldo_acreedor=50
    ) THROW 51000, N'FALLÓ REP-03 1e: total incorrecto.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'TOTAL' AND cuadra=1)
        THROW 51000, N'FALLÓ REP-03 1f: no indica cuadre.', 1;
    IF EXISTS (SELECT 1 FROM #resultados WHERE codigo <> N'TOTAL' AND cuadra IS NOT NULL)
        THROW 51000, N'FALLÓ REP-03 1g: cuadra solo debe tener valor en TOTAL.', 1;
    PRINT 'CASO 1 OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_BalanceComprobacion
        @desde=@desde,@hasta=@hasta,@id_usuario=@u,@acumulado=1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-A' AND total_debe=150 AND saldo_deudor=150)
        THROW 51000, N'FALLÓ REP-03 2a: cuenta A acumulada incorrecta.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-B' AND total_haber=130 AND saldo_acreedor=130)
        THROW 51000, N'FALLÓ REP-03 2b: cuenta B acumulada incorrecta.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'TOTAL' AND total_debe=150 AND total_haber=150 AND cuadra=1)
        THROW 51000, N'FALLÓ REP-03 2c: total acumulado incorrecto.', 1;
    PRINT 'CASO 2 OK';

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_BalanceComprobacion
        @desde=@desde,@hasta=@hasta,@id_usuario=@u,@incluir_sin_movimiento=1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE codigo=N'REP03-C' AND total_debe=0 AND total_haber=0 AND saldo_deudor=0 AND saldo_acreedor=0)
        THROW 51000, N'FALLÓ REP-03 3a: cuenta sin movimiento ausente.', 1;
    PRINT 'CASO 3 OK';

    DECLARE @p_contabilidad INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'CONTABILIDAD_CONSULTAR');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_contabilidad IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_contabilidad;
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_BalanceComprobacion @desde=@desde,@hasta=@hasta,@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-03 4a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para consultar la contabilidad.'
        THROW 51000, N'FALLÓ REP-03 4b: mensaje incorrecto.', 1;
    PRINT 'CASO 4 OK';

    IF @p_contabilidad IS NOT NULL AND @rol IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_contabilidad)
        INSERT dbo.RolPermiso(id_rol,id_permiso) VALUES (@rol,@p_contabilidad);

    DELETE FROM #resultados;
    INSERT #resultados EXEC dbo.usp_Reporte_BalanceComprobacion
        @desde='2200-01-01',@hasta='2200-01-02',@id_usuario=@u;
    IF (SELECT COUNT(*) FROM #resultados) <> 1
        THROW 51000, N'FALLÓ REP-03 5a: sin movimientos debe devolver solo TOTAL.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE codigo=N'TOTAL' AND total_debe=0 AND total_haber=0 AND saldo_deudor=0 AND saldo_acreedor=0 AND cuadra=1
    ) THROW 51000, N'FALLÓ REP-03 5b: TOTAL vacío incorrecto.', 1;
    PRINT 'CASO 5 OK';

    PRINT 'PRUEBAS COMPLETADAS REP-03';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
