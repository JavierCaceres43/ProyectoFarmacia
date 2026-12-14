/* =====================================================================
   FARMACIA MAMAN - Prueba REP-02
   Libro Mayor con saldo anterior.

   Caso 1: cuenta Deudora, previo +100/-30, rango +50/-20 ->
           «Saldo anterior» 70, luego saldos 120 y 100.
   Caso 2: cuenta Acreedora, previo +80/-10, rango haber 5 ->
           «Saldo anterior» 70, luego 75.
   Caso 3: sin previos -> no aparece la fila «Saldo anterior».
   Caso 4: solo previos -> una fila «Saldo anterior».
   Caso 5: cuenta inexistente -> 50001.
   Caso 6: sin CONTABILIDAD_CONSULTAR -> 50003.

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
    fecha DATE,
    id_asiento INT,
    glosa NVARCHAR(200) COLLATE DATABASE_DEFAULT,
    debe DECIMAL(14,2),
    haber DECIMAL(14,2),
    saldo DECIMAL(38,2)
);

BEGIN TRY
    BEGIN TRAN;

    DECLARE @u INT=(SELECT id_usuario FROM dbo.Usuario WHERE usuario=N'admin');
    IF @u IS NULL SET @u=(SELECT TOP(1) id_usuario FROM dbo.Usuario ORDER BY id_usuario);
    IF @u IS NULL THROW 51000, N'FALLÓ REP-02: no existe usuario.', 1;

    DECLARE @periodo INT;
    DECLARE @anio SMALLINT=2090, @mes TINYINT=1;
    DECLARE @a INT, @b INT, @c INT, @d INT, @e INT;
    DECLARE @asiento INT;
    DECLARE @origen INT=(SELECT COALESCE(MAX(id_origen),0)+1 FROM dbo.Asiento WHERE tipo_origen=N'Ajuste');
    DECLARE @numero INT=0;
    DECLARE @mensaje NVARCHAR(4000)=N'';

    WHILE EXISTS (SELECT 1 FROM dbo.PeriodoContable WHERE anio=@anio AND mes=@mes)
        SET @mes += 1;
    INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio);
    SET @periodo=SCOPE_IDENTITY();

    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (N'REP02-A',N'REP02 A',N'Activo',N'Deudora');
    SET @a=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (N'REP02-B',N'REP02 B',N'Pasivo',N'Acreedora');
    SET @b=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (N'REP02-C',N'REP02 C',N'Activo',N'Deudora');
    SET @c=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (N'REP02-D',N'REP02 D',N'Activo',N'Deudora');
    SET @d=SCOPE_IDENTITY();
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (N'REP02-E',N'REP02 E',N'Activo',N'Deudora');
    SET @e=SCOPE_IDENTITY();

    /* ---------- Caso 1: Deudora con saldo previo ---------- */
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-01-10',130,130,N'Ajuste',@origen,N'REP02 previo A',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@a,100,0),(@asiento,@c,0,100),(@asiento,@a,0,30),(@asiento,@c,30,0);

    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-02-05',70,70,N'Ajuste',@origen,N'REP02 rango A',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@a,50,0),(@asiento,@c,0,50),(@asiento,@a,0,20),(@asiento,@c,20,0);

    INSERT #resultados EXEC dbo.usp_Reporte_Mayor
        @id_cuenta=@a,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    IF (SELECT COUNT(*) FROM #resultados) <> 3
        THROW 51000, N'FALLÓ REP-02 1a: cantidad de filas de A.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM #resultados
        WHERE glosa=N'Saldo anterior' AND saldo=70 AND debe IS NULL AND haber IS NULL AND id_asiento IS NULL
    ) THROW 51000, N'FALLÓ REP-02 1b: saldo anterior de A incorrecto.', 1;
    IF (SELECT MAX(saldo) FROM #resultados) <> 120
        THROW 51000, N'FALLÓ REP-02 1c: saldo acumulado de A incorrecto.', 1;
    IF (SELECT saldo FROM #resultados WHERE debe=0 AND haber=20) <> 100
        THROW 51000, N'FALLÓ REP-02 1d: saldo final de A incorrecto.', 1;
    PRINT 'CASO 1 OK';

    /* ---------- Caso 2: Acreedora con saldo previo ---------- */
    DELETE FROM #resultados;
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-01-11',90,90,N'Ajuste',@origen,N'REP02 previo B',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@b,0,80),(@asiento,@c,80,0),(@asiento,@b,10,0),(@asiento,@c,0,10);

    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-02-06',5,5,N'Ajuste',@origen,N'REP02 rango B',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@b,0,5),(@asiento,@c,5,0);

    INSERT #resultados EXEC dbo.usp_Reporte_Mayor
        @id_cuenta=@b,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    IF (SELECT COUNT(*) FROM #resultados) <> 2
        THROW 51000, N'FALLÓ REP-02 2a: cantidad de filas de B.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE glosa=N'Saldo anterior' AND saldo=70)
        THROW 51000, N'FALLÓ REP-02 2b: saldo anterior de B incorrecto.', 1;
    IF (SELECT saldo FROM #resultados WHERE haber=5) <> 75
        THROW 51000, N'FALLÓ REP-02 2c: saldo final de B incorrecto.', 1;
    PRINT 'CASO 2 OK';

    /* ---------- Caso 3: sin previos ---------- */
    DELETE FROM #resultados;
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-02-10',40,40,N'Ajuste',@origen,N'REP02 rango D',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@d,40,0),(@asiento,@c,0,40);

    INSERT #resultados EXEC dbo.usp_Reporte_Mayor
        @id_cuenta=@d,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    IF EXISTS (SELECT 1 FROM #resultados WHERE glosa=N'Saldo anterior')
        THROW 51000, N'FALLÓ REP-02 3a: aparece saldo anterior sin previos.', 1;
    IF (SELECT saldo FROM #resultados) <> 40
        THROW 51000, N'FALLÓ REP-02 3b: saldo sin previos incorrecto.', 1;
    PRINT 'CASO 3 OK';

    /* ---------- Caso 4: solo previos ---------- */
    DELETE FROM #resultados;
    INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo)
    VALUES ('2090-01-15',25,25,N'Ajuste',@origen,N'REP02 previo E',@periodo);
    SET @asiento=SCOPE_IDENTITY(); SET @origen+=1;
    INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) VALUES
        (@asiento,@e,25,0),(@asiento,@c,0,25);

    INSERT #resultados EXEC dbo.usp_Reporte_Mayor
        @id_cuenta=@e,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    IF (SELECT COUNT(*) FROM #resultados) <> 1
        THROW 51000, N'FALLÓ REP-02 4a: debía quedar solo el saldo anterior.', 1;
    IF NOT EXISTS (SELECT 1 FROM #resultados WHERE glosa=N'Saldo anterior' AND saldo=25)
        THROW 51000, N'FALLÓ REP-02 4b: saldo anterior de E incorrecto.', 1;
    PRINT 'CASO 4 OK';

    /* ---------- Caso 5: cuenta inexistente ---------- */
    BEGIN TRY
        EXEC dbo.usp_Reporte_Mayor @id_cuenta=999999,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50001 THROW 51000, N'FALLÓ REP-02 5a: número incorrecto.', 1;
    IF @mensaje <> N'La cuenta no existe.' THROW 51000, N'FALLÓ REP-02 5b: mensaje incorrecto.', 1;
    PRINT 'CASO 5 OK';

    /* ---------- Caso 6: sin permiso ---------- */
    DECLARE @p_contabilidad INT=(SELECT id_permiso FROM dbo.Permiso WHERE nombre=N'CONTABILIDAD_CONSULTAR');
    DECLARE @rol INT=(SELECT id_rol FROM dbo.Usuario WHERE id_usuario=@u);
    IF @p_contabilidad IS NOT NULL AND @rol IS NOT NULL
        DELETE FROM dbo.RolPermiso WHERE id_rol=@rol AND id_permiso=@p_contabilidad;
    SET @numero=0; SET @mensaje=N'';
    BEGIN TRY
        EXEC dbo.usp_Reporte_Mayor @id_cuenta=@a,@desde='2090-02-01',@hasta='2090-02-28',@id_usuario=@u;
    END TRY
    BEGIN CATCH
        SET @numero=ERROR_NUMBER(); SET @mensaje=ERROR_MESSAGE();
    END CATCH;
    IF @numero <> 50003 THROW 51000, N'FALLÓ REP-02 6a: número incorrecto.', 1;
    IF @mensaje <> N'No tiene permiso para consultar la contabilidad.' THROW 51000, N'FALLÓ REP-02 6b: mensaje incorrecto.', 1;
    PRINT 'CASO 6 OK';

    PRINT 'PRUEBAS COMPLETADAS REP-02';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;

DROP TABLE #resultados;
GO
