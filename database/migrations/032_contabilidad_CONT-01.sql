USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- CONT-01: transacciones, bloqueos y configuración idempotente.
-- Solo se redefinen los procedimientos de este módulo; firmas intactas.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Bloquear @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @estado NVARCHAR(10), @ref NVARCHAR(20);
    BEGIN TRAN;
        IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
        SELECT @estado = estado FROM dbo.CuentaContable WITH (UPDLOCK,HOLDLOCK) WHERE id_cuenta = @id_cuenta;
        IF @estado IS NULL THROW 50001, N'La cuenta no existe.', 1;
        IF @estado = N'Bloqueada' THROW 50001, N'La cuenta ya está bloqueada.', 1;
        IF EXISTS (SELECT 1 FROM dbo.DetalleModeloContable d JOIN dbo.ModeloContable m ON m.id_modelo = d.id_modelo WHERE d.id_cuenta = @id_cuenta AND m.estado = N'Activo')
            THROW 50001, N'La cuenta la usa un modelo contable activo; cambie el modelo antes de bloquearla.', 1;
        UPDATE dbo.CuentaContable SET estado = N'Bloqueada' WHERE id_cuenta = @id_cuenta;
        SET @ref = CAST(@id_cuenta AS NVARCHAR(20));
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Cuenta contable bloqueada', @ref;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Configurar @tipo_operacion NVARCHAR(20), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo_operacion NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación inválido.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT NULL, lado CHAR(1) COLLATE DATABASE_DEFAULT, base NVARCHAR(12) COLLATE DATABASE_DEFAULT);
    INSERT #l SELECT id_cuenta, lado, base FROM OPENJSON(@lineas) WITH (id_cuenta INT '$.id_cuenta', lado CHAR(1) '$.lado', base NVARCHAR(12) '$.base');
    IF NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'D') OR NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'H') THROW 50001, N'El modelo debe tener al menos una línea al debe y una al haber.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE lado NOT IN ('D','H') OR base IS NULL) THROW 50001, N'Hay líneas con lado o base inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE NOT (
          (@tipo_operacion = N'Venta' AND base IN (N'COBRADO',N'CREDITO',N'TOTAL',N'COSTO'))
       OR (@tipo_operacion = N'Compra' AND base IN (N'MERCADERIA',N'DURABLE',N'OTROS',N'TOTAL'))
       OR (@tipo_operacion = N'PagoProveedor' AND base = N'MONTO') OR (@tipo_operacion = N'CobroCredito' AND base = N'MONTO')
       OR (@tipo_operacion = N'Gasto' AND base = N'IMPORTE') OR (@tipo_operacion = N'Depreciacion' AND base = N'DEPRECIACION')
       OR (@tipo_operacion IN (N'CostoTercero',N'CostoPropio') AND base = N'IMPORTE')))
        THROW 50001, N'Hay bases que no corresponden a este tipo de operación.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE id_cuenta IS NULL AND base NOT IN (N'COBRADO',N'MONTO',N'IMPORTE')) THROW 50001, N'Solo COBRADO, MONTO e IMPORTE pueden usar la cuenta del medio de pago.', 1;
    IF EXISTS (SELECT 1 FROM #l l LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta AND c.estado = N'Activa' WHERE l.id_cuenta IS NOT NULL AND c.id_cuenta IS NULL)
        THROW 50001, N'Hay cuentas inexistentes o bloqueadas en el modelo.', 1;
    DECLARE @id INT, @v INT;
    BEGIN TRAN;
        DECLARE @id_existente INT = NULL, @v_existente INT = NULL;
        SELECT TOP 1 @id_existente = m.id_modelo, @v_existente = m.version
        FROM dbo.ModeloContable m WITH (UPDLOCK,HOLDLOCK)
        WHERE m.tipo_operacion = @tipo_operacion AND m.estado = N'Activo'
          AND NOT EXISTS (
                SELECT 1 FROM
                (
                    SELECT d.id_cuenta, d.lado, d.base, COUNT(*) AS cant
                    FROM dbo.DetalleModeloContable d
                    WHERE d.id_modelo = m.id_modelo
                    GROUP BY d.id_cuenta, d.lado, d.base
                    EXCEPT
                    SELECT l.id_cuenta, l.lado, l.base, COUNT(*) AS cant
                    FROM #l l
                    GROUP BY l.id_cuenta, l.lado, l.base
                ) AS dif
          )
          AND NOT EXISTS (
                SELECT 1 FROM
                (
                    SELECT l.id_cuenta, l.lado, l.base, COUNT(*) AS cant
                    FROM #l l
                    GROUP BY l.id_cuenta, l.lado, l.base
                    EXCEPT
                    SELECT d.id_cuenta, d.lado, d.base, COUNT(*) AS cant
                    FROM dbo.DetalleModeloContable d
                    WHERE d.id_modelo = m.id_modelo
                    GROUP BY d.id_cuenta, d.lado, d.base
                ) AS dif
          )
        ORDER BY m.version DESC;
        IF @id_existente IS NOT NULL
        BEGIN
            COMMIT;
            SELECT @id_existente AS id_modelo, @v_existente AS version;
            RETURN;
        END
        SET @v = COALESCE((SELECT MAX(version) FROM dbo.ModeloContable WITH (UPDLOCK,HOLDLOCK) WHERE tipo_operacion = @tipo_operacion),0) + 1;
        INSERT dbo.ModeloContable(tipo_operacion,version,estado) VALUES (@tipo_operacion,@v,N'Inactivo');
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base) SELECT @id,id_cuenta,lado,base FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable configurado', @id;
    COMMIT;
    SELECT @id AS id_modelo, @v AS version;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Cerrar @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @id_periodo INT, @ref NVARCHAR(20);
    BEGIN TRAN;
        IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
        SELECT @id_periodo = id_periodo FROM dbo.PeriodoContable WITH (UPDLOCK,HOLDLOCK)
         WHERE anio = @anio AND mes = @mes AND estado = N'Abierto';
        IF @id_periodo IS NULL THROW 50001, N'El periodo no existe o ya está cerrado.', 1;
        IF EXISTS (SELECT 1 FROM dbo.vw_OperacionesSinAsiento WHERE YEAR(fecha) = @anio AND MONTH(fecha) = @mes)
            THROW 50001, N'Hay operaciones del periodo sin contabilizar. Ejecute usp_Asiento_GenerarPendientes antes de cerrar.', 1;
        UPDATE dbo.PeriodoContable SET estado = N'Cerrado' WHERE anio = @anio AND mes = @mes;
        SET @ref = CAST(@id_periodo AS NVARCHAR(20));
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo cerrado', @ref;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Reabrir @anio SMALLINT, @mes TINYINT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @id_periodo INT, @ref NVARCHAR(20);
    BEGIN TRAN;
        IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
        IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Reabrir un periodo exige indicar el motivo.', 1;
        SELECT @id_periodo = id_periodo FROM dbo.PeriodoContable WITH (UPDLOCK,HOLDLOCK)
         WHERE anio = @anio AND mes = @mes AND estado = N'Cerrado';
        IF @id_periodo IS NULL THROW 50001, N'El periodo no existe o ya está abierto.', 1;
        UPDATE dbo.PeriodoContable SET estado = N'Abierto' WHERE anio = @anio AND mes = @mes;
        SET @ref = CAST(@id_periodo AS NVARCHAR(20));
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo reabierto', @ref;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarInterno @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @tipo_origen NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación no contabilizable con este procedimiento.', 1;
    CREATE TABLE #base(base NVARCHAR(12) COLLATE DATABASE_DEFAULT, id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @fecha DATE, @glosa NVARCHAR(200), @total DECIMAL(14,2), @estado NVARCHAR(20), @fdt DATETIME2(0), @medio INT, @cuenta_medio INT;
    IF @tipo_origen = N'Venta'
    BEGIN
        SELECT @total = total, @estado = estado, @fdt = fecha FROM dbo.Venta WHERE id_venta = @id_origen;
        IF @estado IS NULL OR @estado <> N'Confirmada' THROW 50001, N'Solo se contabilizan ventas confirmadas.', 1;
        SET @fecha = CAST(@fdt AS DATE); SET @glosa = N'Venta ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        INSERT #base SELECT N'COSTO', NULL, SUM(d.cantidad * p.precio_costo) FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_origen;
        INSERT #base SELECT N'CREDITO', NULL, monto_original FROM dbo.CuentaPorCobrar WHERE id_venta = @id_origen;
        INSERT #base SELECT N'COBRADO', m.id_cuenta_contable, SUM(c.monto) FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
                     WHERE c.id_venta = @id_origen AND c.posterior = 0 GROUP BY m.id_cuenta_contable;
    END
    ELSE IF @tipo_origen = N'Compra'
    BEGIN
        SELECT @total = total, @estado = estado, @fecha = fecha FROM dbo.Compra WHERE id_compra = @id_origen;
        IF @estado IS NULL OR @estado = N'Anulada' THROW 50001, N'La compra no existe o está anulada.', 1;
        SET @glosa = N'Compra ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        -- la mercadería entra al inventario por su factura más lo que cobra el mismo proveedor (flete incluido en su factura); los costos de terceros y propios tienen su propio asiento
        INSERT #base SELECT N'MERCADERIA', NULL, COALESCE(SUM(cantidad * costo_unitario),0) + COALESCE((SELECT SUM(importe) FROM dbo.CostoAdicional WHERE id_compra = @id_origen AND cobrado_por = N'Proveedor'),0)
                     FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'Mercaderia';
        INSERT #base SELECT N'DURABLE', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'BienDurable';
        INSERT #base SELECT N'OTROS', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino IN (N'Suministro',N'Gasto');
    END
    ELSE IF @tipo_origen = N'PagoProveedor'
    BEGIN
        SELECT @total = monto, @fecha = fecha, @medio = id_medio FROM dbo.PagoProveedor WHERE id_pago = @id_origen;
        IF @total IS NULL THROW 50001, N'El pago no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Pago a proveedor ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'Gasto'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.Gasto WHERE id_gasto = @id_origen;
        IF @total IS NULL THROW 50001, N'El gasto no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Gasto ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'CostoTercero'
    BEGIN
        SELECT @total = importe, @fecha = fecha FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Tercero';
        IF @total IS NULL THROW 50001, N'El costo adicional de un tercero no existe.', 1;
        SET @glosa = N'Costo adicional (tercero) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total);
    END
    ELSE IF @tipo_origen = N'CostoPropio'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Propio';
        IF @total IS NULL THROW 50001, N'El costo adicional pagado por la farmacia no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Costo adicional (propio) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE
    BEGIN
        SELECT @total = monto, @fdt = fecha, @medio = id_medio FROM dbo.Cobro WHERE id_cobro = @id_origen AND posterior = 1;
        IF @total IS NULL THROW 50001, N'El cobro de crédito no existe.', 1;
        SET @fecha = CAST(@fdt AS DATE);
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Cobro de crédito ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    EXEC dbo.usp_Asiento_Construir @tipo_origen, @id_origen, @fecha, @glosa, @id_usuario, @devolver;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarPendientes @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    CREATE TABLE #pend(n INT IDENTITY(1,1), tipo_origen NVARCHAR(20) COLLATE DATABASE_DEFAULT, id_origen INT);
    CREATE TABLE #err(tipo_origen NVARCHAR(20) COLLATE DATABASE_DEFAULT, id_origen INT, mensaje NVARCHAR(400) COLLATE DATABASE_DEFAULT);
    INSERT #pend(tipo_origen,id_origen) SELECT tipo_origen, id_origen FROM dbo.vw_OperacionesSinAsiento ORDER BY fecha, tipo_origen, id_origen;
    DECLARE @i INT = 1, @max INT = (SELECT COALESCE(MAX(n),0) FROM #pend), @t NVARCHAR(20), @id INT, @ok INT = 0;
    WHILE @i <= @max
    BEGIN
        SELECT @t = tipo_origen, @id = id_origen FROM #pend WHERE n = @i;
        BEGIN TRY
            EXEC dbo.usp_Asiento_GenerarInterno @t, @id, @id_usuario, 0;
            SET @ok += 1;
        END TRY
        BEGIN CATCH
            IF XACT_STATE() <> 0 ROLLBACK TRAN;
            INSERT #err VALUES (@t, @id, LEFT(ERROR_MESSAGE(),400));
        END CATCH
        SET @i += 1;
    END
    SELECT @ok AS asientos_generados, (SELECT COUNT(*) FROM #err) AS con_error;
    SELECT tipo_origen, id_origen, mensaje FROM #err;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Revertir @id_asiento INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0 THROW 50003, N'No tiene permiso para revertir asientos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @tipo NVARCHAR(20), @estado NVARCHAR(15), @debe DECIMAL(14,2);
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE), @anio SMALLINT = YEAR(SYSDATETIME()), @mes TINYINT = MONTH(SYSDATETIME()), @per INT, @est NVARCHAR(10), @id INT;
    SELECT @per = id_periodo, @est = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    BEGIN TRAN;
        SELECT @tipo = tipo_origen, @estado = estado, @debe = total_debe FROM dbo.Asiento WITH (UPDLOCK) WHERE id_asiento = @id_asiento;
        IF @tipo IS NULL THROW 50001, N'El asiento no existe.', 1;
        IF @estado <> N'Contabilizado' OR @tipo = N'Reversion' THROW 50001, N'Solo se puede revertir un asiento contabilizado que no sea una reversión.', 1;
        IF @per IS NULL BEGIN INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio); SET @per = SCOPE_IDENTITY(); SET @est = N'Abierto'; END
        IF @est = N'Cerrado' THROW 50005, N'El periodo contable actual está cerrado.', 1;
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo,id_asiento_revierte)
        VALUES (@hoy,@debe,@debe,N'Reversion',@id_asiento,LEFT(N'Reversión del asiento ' + CAST(@id_asiento AS NVARCHAR(10)) + N': ' + @motivo,200),@per,@id_asiento);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id, id_cuenta, haber, debe FROM dbo.DetalleAsiento WHERE id_asiento = @id_asiento;
        UPDATE dbo.Asiento SET estado = N'Revertido' WHERE id_asiento = @id_asiento;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento revertido', @id_asiento;
    COMMIT;
    SELECT @id AS id_asiento_reversion;
END;
GO

-- #l de usp_Asiento_RegistrarAjuste solo tiene columnas INT/DECIMAL: no hay columnas de texto a las que aplicar COLLATE.
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_RegistrarAjuste @fecha DATE, @glosa NVARCHAR(200), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para registrar ajustes.', 1;
    IF NULLIF(LTRIM(RTRIM(@glosa)),N'') IS NULL THROW 50001, N'La glosa es obligatoria.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT, debe DECIMAL(14,2), haber DECIMAL(14,2));
    INSERT #l SELECT id_cuenta, COALESCE(debe,0), COALESCE(haber,0) FROM OPENJSON(@lineas) WITH (id_cuenta INT '$.id_cuenta', debe DECIMAL(14,2) '$.debe', haber DECIMAL(14,2) '$.haber');
    IF (SELECT COUNT(*) FROM #l) < 2 THROW 50001, N'Un ajuste necesita al menos dos líneas.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE NOT ((debe > 0 AND haber = 0) OR (debe = 0 AND haber > 0))) THROW 50001, N'Cada línea debe tener importe solo en el debe o solo en el haber.', 1;
    IF EXISTS (SELECT 1 FROM #l l LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta AND c.estado = N'Activa' WHERE c.id_cuenta IS NULL) THROW 50001, N'Hay cuentas inexistentes o bloqueadas.', 1;
    DECLARE @debe DECIMAL(14,2) = (SELECT SUM(debe) FROM #l), @haber DECIMAL(14,2) = (SELECT SUM(haber) FROM #l);
    IF @debe <> @haber THROW 50001, N'El ajuste no cuadra: el debe debe ser igual al haber.', 1;
    DECLARE @anio SMALLINT = YEAR(@fecha), @mes TINYINT = MONTH(@fecha), @per INT, @est NVARCHAR(10), @id INT, @n INT;
    SELECT @per = id_periodo, @est = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    BEGIN TRAN;
        IF @per IS NULL BEGIN INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio); SET @per = SCOPE_IDENTITY(); SET @est = N'Abierto'; END
        IF @est = N'Cerrado' THROW 50005, N'El periodo contable está cerrado.', 1;
        SELECT @n = COALESCE(MAX(id_origen),0) + 1 FROM dbo.Asiento WITH (UPDLOCK, HOLDLOCK) WHERE tipo_origen = N'Ajuste';
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo) VALUES (@fecha,@debe,@haber,N'Ajuste',@n,@glosa,@per);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id,id_cuenta,debe,haber FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Ajuste contable registrado', @id;
    COMMIT;
    SELECT @id AS id_asiento;
END;
GO