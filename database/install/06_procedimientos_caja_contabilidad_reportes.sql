/* =====================================================================
   FARMACIA MAMAN - Script 06: Caja y tesorería (CU-47..51), Contabilidad (CU-52..59)
   y Reportes operativos (CU-60..62)
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ================= CAJA Y TESORERÍA ================= */
CREATE OR ALTER FUNCTION dbo.fn_SaldoEsperadoCaja(@id_sesion INT)
RETURNS DECIMAL(14,2) AS
BEGIN
    RETURN (SELECT s.saldo_inicial
        + COALESCE((SELECT SUM(c.monto) FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = s.id_sesion AND v.estado <> N'Anulada'),0)
        + COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Ingreso'),0)
        - COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Egreso'),0)
        FROM dbo.SesionCaja s WHERE s.id_sesion = @id_sesion);
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Registrar @nombre NVARCHAR(50), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para registrar cajas.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Caja WHERE nombre = @nombre) THROW 50001, N'Ya existe una caja con ese nombre.', 1;
    INSERT dbo.Caja(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_caja;
END;
GO
-- CU-47
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Abrir @id_caja INT, @saldo_inicial DECIMAL(14,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_inicial IS NULL OR @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja = @id_caja AND estado = N'Activa') THROW 50001, N'La caja no existe o está inactiva.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_caja = @id_caja AND estado = N'Abierta') THROW 50001, N'La caja ya tiene una sesión abierta.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'Ya tiene una caja abierta; ciérrela antes de abrir otra.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@id_caja,@id_usuario,@saldo_inicial);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja abierta', @id;
    SELECT @id AS id_sesion;
END;
GO
-- CU-48
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Registrar @id_sesion INT, @tipo NVARCHAR(10), @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @tipo NOT IN (N'Ingreso',N'Egreso') THROW 50001, N'El tipo debe ser Ingreso o Egreso.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF NULLIF(LTRIM(RTRIM(@concepto)),N'') IS NULL THROW 50001, N'El concepto es obligatorio.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'No tiene esa caja abierta.', 1;
    IF @tipo = N'Egreso' AND @monto > dbo.fn_SaldoEsperadoCaja(@id_sesion) THROW 50001, N'El egreso supera el efectivo disponible en caja.', 1;
    INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,@tipo,@monto,@concepto);
    SELECT SCOPE_IDENTITY() AS id_movimiento, dbo.fn_SaldoEsperadoCaja(@id_sesion) AS saldo_esperado;
END;
GO
-- CU-49: la diferencia se registra sin alterar los movimientos
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Cerrar @id_sesion INT, @saldo_contado DECIMAL(14,2), @explicacion NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_contado IS NULL OR @saldo_contado < 0 THROW 50001, N'El efectivo contado no puede ser negativo.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'No tiene esa caja abierta.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Venta WHERE id_sesion = @id_sesion AND estado = N'Pendiente') THROW 50001, N'Hay ventas pendientes en esta caja; confírmelas antes de cerrar.', 1;
    DECLARE @esperado DECIMAL(14,2) = dbo.fn_SaldoEsperadoCaja(@id_sesion), @dif DECIMAL(14,2);
    SET @dif = @saldo_contado - @esperado;
    IF @dif <> 0 AND NULLIF(LTRIM(RTRIM(@explicacion)),N'') IS NULL THROW 50001, N'Hay diferencia en caja: indique la explicación.', 1;
    BEGIN TRAN;
        UPDATE dbo.SesionCaja SET cierre = SYSDATETIME(), saldo_final = @saldo_contado, diferencia = @dif, estado = N'Cerrada' WHERE id_sesion = @id_sesion;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja cerrada', @id_sesion;
        IF @dif <> 0 EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Diferencia de caja', @explicacion;
    COMMIT;
    SELECT @esperado AS saldo_esperado, @saldo_contado AS saldo_contado, @dif AS diferencia;
END;
GO
-- CU-50
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Consultar @id_caja INT = NULL, @id_usuario INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
    BEGIN
        -- quien solo opera caja ve únicamente sus propias sesiones
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para consultar las cajas.', 1;
        SET @id_usuario = @id_usuario_consulta;
    END
    SELECT s.id_sesion, c.nombre AS caja, u.usuario, s.apertura, s.cierre, s.saldo_inicial,
           CASE WHEN s.estado = N'Abierta' THEN dbo.fn_SaldoEsperadoCaja(s.id_sesion) ELSE s.saldo_final - s.diferencia END AS saldo_esperado,
           s.saldo_final, s.diferencia, s.estado
    FROM dbo.SesionCaja s JOIN dbo.Caja c ON c.id_caja = s.id_caja JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
    WHERE (@id_caja IS NULL OR s.id_caja = @id_caja) AND (@id_usuario IS NULL OR s.id_usuario = @id_usuario)
      AND (@desde IS NULL OR s.apertura >= @desde) AND (@hasta IS NULL OR s.apertura < DATEADD(DAY,1,@hasta))
    ORDER BY s.apertura DESC;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Consultar @id_sesion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para consultar las cajas.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario_consulta) THROW 50003, N'Solo puede consultar sus propias sesiones de caja.', 1;
    END
    SELECT id_movimiento, fecha, tipo, monto, concepto FROM dbo.MovimientoCaja WHERE id_sesion = @id_sesion ORDER BY fecha;
    SELECT c.id_cobro, c.fecha, c.id_venta, c.monto, c.posterior AS cobro_de_credito
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = @id_sesion AND v.estado <> N'Anulada' ORDER BY c.fecha;
END;
GO
-- CU-51
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Registrar @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3), @id_cuenta_contable INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @moneda NOT IN (N'BOB',N'USD') THROW 50001, N'La moneda debe ser BOB o USD.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE banco = @banco AND numero = @numero) THROW 50001, N'Esa cuenta bancaria ya está registrada.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa') THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable) VALUES (@banco,@numero,@moneda,@id_cuenta_contable);
    SELECT SCOPE_IDENTITY() AS id_cuenta;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar cuentas bancarias.', 1; SELECT id_cuenta, banco, numero, moneda, estado, id_cuenta_contable FROM dbo.CuentaBancaria ORDER BY banco, numero; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Registrar
    @nombre NVARCHAR(50), @tipo NVARCHAR(12), @exige_referencia BIT, @id_cuenta_contable INT, @id_cuenta_bancaria INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @tipo NOT IN (N'Efectivo',N'NoEfectivo') THROW 50001, N'El tipo debe ser Efectivo o NoEfectivo.', 1;
    IF @tipo = N'Efectivo' AND @id_cuenta_bancaria IS NOT NULL THROW 50001, N'El efectivo no tiene cuenta bancaria de destino.', 1;
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WHERE nombre = @nombre) THROW 50001, N'Ya existe un medio de pago con ese nombre.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa') THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    INSERT dbo.MedioPago(nombre,tipo,exige_referencia,id_cuenta_contable,id_cuenta_bancaria) VALUES (@nombre,@tipo,COALESCE(@exige_referencia,0),@id_cuenta_contable,@id_cuenta_bancaria);
    SELECT SCOPE_IDENTITY() AS id_medio;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Habilitar @id_medio INT, @habilitar BIT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    UPDATE dbo.MedioPago SET estado = CASE WHEN @habilitar = 1 THEN N'Habilitado' ELSE N'Deshabilitado' END WHERE id_medio = @id_medio;
    IF @@ROWCOUNT = 0 THROW 50001, N'El medio de pago no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Listar @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CAJA_OPERAR', N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar los medios de pago.', 1; SELECT id_medio, nombre, tipo, exige_referencia, estado, id_cuenta_bancaria FROM dbo.MedioPago WHERE @solo_habilitados = 0 OR estado = N'Habilitado' ORDER BY nombre; END;
GO

/* ================= CONTABILIDAD ================= */
-- CU-52
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Registrar @codigo NVARCHAR(20), @nombre NVARCHAR(100), @tipo NVARCHAR(12), @naturaleza NVARCHAR(10), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo NOT IN (N'Activo',N'Pasivo',N'Patrimonio',N'Ingreso',N'Gasto') OR @naturaleza NOT IN (N'Deudora',N'Acreedora') THROW 50001, N'Tipo o naturaleza inválidos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE codigo = @codigo) THROW 50001, N'Ya existe una cuenta con ese código.', 1;
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (@codigo,@nombre,@tipo,@naturaleza);
    SELECT SCOPE_IDENTITY() AS id_cuenta;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Bloquear @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DetalleModeloContable d JOIN dbo.ModeloContable m ON m.id_modelo = d.id_modelo WHERE d.id_cuenta = @id_cuenta AND m.estado = N'Activo')
        THROW 50001, N'La cuenta la usa un modelo contable activo; cambie el modelo antes de bloquearla.', 1;
    UPDATE dbo.CuentaContable SET estado = N'Bloqueada' WHERE id_cuenta = @id_cuenta;
    IF @@ROWCOUNT = 0 THROW 50001, N'La cuenta no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Listar @solo_activas BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR', N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar el plan de cuentas.', 1; SELECT id_cuenta, codigo, nombre, tipo, naturaleza, estado FROM dbo.CuentaContable WHERE @solo_activas = 0 OR estado = N'Activa' ORDER BY codigo; END;
GO
-- CU-53: crea una nueva versión (inactiva) del modelo. Líneas (JSON): [{"id_cuenta":1,"lado":"D","base":"TOTAL"}]
-- id_cuenta puede omitirse solo con base COBRADO, MONTO o IMPORTE (se usa la cuenta del medio de pago).
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Configurar @tipo_operacion NVARCHAR(20), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo_operacion NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación inválido.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT NULL, lado CHAR(1), base NVARCHAR(12));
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
    DECLARE @v INT = COALESCE((SELECT MAX(version) FROM dbo.ModeloContable WHERE tipo_operacion = @tipo_operacion),0) + 1, @id INT;
    BEGIN TRAN;
        INSERT dbo.ModeloContable(tipo_operacion,version,estado) VALUES (@tipo_operacion,@v,N'Inactivo');
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base) SELECT @id,id_cuenta,lado,base FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable configurado', @id;
    COMMIT;
    SELECT @id AS id_modelo, @v AS version;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Activar @id_modelo INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    DECLARE @tipo NVARCHAR(20) = (SELECT tipo_operacion FROM dbo.ModeloContable WHERE id_modelo = @id_modelo);
    IF @tipo IS NULL THROW 50001, N'El modelo no existe.', 1;
    BEGIN TRAN;
        UPDATE dbo.ModeloContable SET estado = N'Inactivo' WHERE tipo_operacion = @tipo AND estado = N'Activo';
        UPDATE dbo.ModeloContable SET estado = N'Activo' WHERE id_modelo = @id_modelo;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable activado', @id_modelo;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Listar @tipo_operacion NVARCHAR(20) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT m.id_modelo, m.tipo_operacion, m.version, m.estado, d.lado, d.base, COALESCE(c.codigo + N' ' + c.nombre, N'(cuenta del medio de pago)') AS cuenta
    FROM dbo.ModeloContable m JOIN dbo.DetalleModeloContable d ON d.id_modelo = m.id_modelo LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE @tipo_operacion IS NULL OR m.tipo_operacion = @tipo_operacion ORDER BY m.tipo_operacion, m.version DESC, d.lado DESC, d.id_detalle;
END;
GO
/* ---------- Periodos (CU-57) ---------- */
CREATE OR ALTER VIEW dbo.vw_OperacionesSinAsiento AS
    SELECT N'Venta' AS tipo_origen, v.id_venta AS id_origen, CAST(v.fecha AS DATE) AS fecha FROM dbo.Venta v
        WHERE v.estado = N'Confirmada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Venta' AND a.id_origen = v.id_venta)
    UNION ALL SELECT N'Compra', c.id_compra, c.fecha FROM dbo.Compra c
        WHERE c.estado <> N'Anulada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Compra' AND a.id_origen = c.id_compra)
    UNION ALL SELECT N'PagoProveedor', p.id_pago, p.fecha FROM dbo.PagoProveedor p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'PagoProveedor' AND a.id_origen = p.id_pago)
    UNION ALL SELECT N'Gasto', g.id_gasto, g.fecha FROM dbo.Gasto g
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Gasto' AND a.id_origen = g.id_gasto)
    UNION ALL SELECT N'CobroCredito', c.id_cobro, CAST(c.fecha AS DATE) FROM dbo.Cobro c
        WHERE c.posterior = 1 AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CobroCredito' AND a.id_origen = c.id_cobro)
    UNION ALL SELECT N'CostoTercero', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Tercero' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoTercero' AND a.id_origen = x.id_costo)
    UNION ALL SELECT N'CostoPropio', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Propio' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoPropio' AND a.id_origen = x.id_costo);
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Cerrar @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes AND estado = N'Abierto') THROW 50001, N'El periodo no existe o ya está cerrado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.vw_OperacionesSinAsiento WHERE YEAR(fecha) = @anio AND MONTH(fecha) = @mes)
        THROW 50001, N'Hay operaciones del periodo sin contabilizar. Ejecute usp_Asiento_GenerarPendientes antes de cerrar.', 1;
    UPDATE dbo.PeriodoContable SET estado = N'Cerrado' WHERE anio = @anio AND mes = @mes;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo cerrado', @anio;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Reabrir @anio SMALLINT, @mes TINYINT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Reabrir un periodo exige indicar el motivo.', 1;
    UPDATE dbo.PeriodoContable SET estado = N'Abierto' WHERE anio = @anio AND mes = @mes AND estado = N'Cerrado';
    IF @@ROWCOUNT = 0 THROW 50001, N'El periodo no existe o ya está abierto.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo reabierto', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Listar @anio SMALLINT = NULL, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1; SELECT id_periodo, anio, mes, estado FROM dbo.PeriodoContable WHERE @anio IS NULL OR anio = @anio ORDER BY anio, mes; END;
GO
/* ---------- Motor de asientos (CU-54) ----------
   usp_Asiento_Construir lo usan los demás procedimientos: espera una tabla temporal #base(base, id_cuenta, valor) creada por quien lo llama.
   id_cuenta NULL en #base = importe para líneas del modelo con cuenta fija; con valor = importe para líneas que usan la cuenta del medio de pago. */
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Construir
    @tipo_operacion NVARCHAR(20), @id_origen INT, @fecha DATE, @glosa NVARCHAR(200), @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = @tipo_operacion AND id_origen = @id_origen) THROW 50001, N'La operación ya fue contabilizada.', 1;
    DECLARE @modelo INT = (SELECT id_modelo FROM dbo.ModeloContable WHERE tipo_operacion = @tipo_operacion AND estado = N'Activo');
    IF @modelo IS NULL THROW 50001, N'No hay un modelo contable activo para esta operación.', 1;
    CREATE TABLE #lin(id_cuenta INT, debe DECIMAL(14,2), haber DECIMAL(14,2));
    INSERT #lin
    SELECT COALESCE(m.id_cuenta, b.id_cuenta), CASE WHEN m.lado = 'D' THEN b.valor ELSE 0 END, CASE WHEN m.lado = 'H' THEN b.valor ELSE 0 END
    FROM dbo.DetalleModeloContable m
    JOIN #base b ON b.base = m.base AND ((m.id_cuenta IS NOT NULL AND b.id_cuenta IS NULL) OR (m.id_cuenta IS NULL AND b.id_cuenta IS NOT NULL))
    WHERE m.id_modelo = @modelo AND b.valor > 0;
    IF NOT EXISTS (SELECT 1 FROM #lin) THROW 50001, N'La operación no genera importes contables con el modelo activo.', 1;
    IF EXISTS (SELECT 1 FROM #lin l JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta WHERE c.estado <> N'Activa') THROW 50001, N'El modelo usa una cuenta contable bloqueada.', 1;
    DECLARE @debe DECIMAL(14,2) = (SELECT SUM(debe) FROM #lin), @haber DECIMAL(14,2) = (SELECT SUM(haber) FROM #lin);
    IF @debe <> @haber
    BEGIN
        DECLARE @m NVARCHAR(300) = N'El asiento no cuadra (debe ' + CAST(@debe AS NVARCHAR(30)) + N', haber ' + CAST(@haber AS NVARCHAR(30)) + N'). Revise el modelo contable.';
        THROW 50001, @m, 1;
    END
    DECLARE @anio SMALLINT = YEAR(@fecha), @mes TINYINT = MONTH(@fecha), @per INT, @estado NVARCHAR(10);
    SELECT @per = id_periodo, @estado = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    DECLARE @id INT;
    BEGIN TRAN;
        IF @per IS NULL
        BEGIN
            INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio);
            SET @per = SCOPE_IDENTITY(); SET @estado = N'Abierto';
        END
        IF @estado = N'Cerrado' THROW 50005, N'El periodo contable está cerrado.', 1;
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo,id_modelo) VALUES (@fecha,@debe,@haber,@tipo_operacion,@id_origen,@glosa,@per,@modelo);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id,id_cuenta,debe,haber FROM #lin;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento generado', @id;
    COMMIT;
    IF @devolver = 1 SELECT @id AS id_asiento, @debe AS total;
END;
GO
-- CU-54: genera el asiento de una operación confirmada (Venta, Compra, PagoProveedor, Gasto, CobroCredito)
-- Versión interna: NO comprueba permisos. Solo debe llamarse desde otros procedimientos (contabilización automática y pendientes);
-- la aplicación debe usar usp_Asiento_Generar, que sí los exige. Ver el script 08 para restringirla.
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarInterno @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @tipo_origen NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación no contabilizable con este procedimiento.', 1;
    CREATE TABLE #base(base NVARCHAR(12), id_cuenta INT NULL, valor DECIMAL(14,2));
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
-- Contabiliza una operación a pedido de una persona con permiso (uso manual)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Generar @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen, @id_origen, @id_usuario, @devolver;
END;
GO
-- Contabilización automática: la llaman las operaciones (venta, pago, gasto, cobro de crédito, recepción) después de confirmarse.
-- No exige permisos contables a quien opera, y un fallo (falta de modelo activo, periodo cerrado) NO bloquea la operación:
-- queda anotado en el historial y la operación sigue en vw_OperacionesSinAsiento para que usp_Asiento_GenerarPendientes la reintente.
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_ContabilizarAuto @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    -- si quien llama ya tiene una transacción abierta, un error aquí la dejaría inutilizable: se deja pendiente
    IF @@TRANCOUNT > 0 RETURN;
    BEGIN TRY
        EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen, @id_origen, @id_usuario, 0;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        DECLARE @ref NVARCHAR(200) = LEFT(@tipo_origen + N' ' + CAST(@id_origen AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento pendiente de contabilizar', @ref;
    END CATCH
END;
GO
-- Contabiliza todas las operaciones pendientes; informa cuáles fallaron y por qué (por ejemplo, periodo cerrado)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarPendientes @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    CREATE TABLE #pend(n INT IDENTITY(1,1), tipo_origen NVARCHAR(20), id_origen INT);
    CREATE TABLE #err(tipo_origen NVARCHAR(20), id_origen INT, mensaje NVARCHAR(400));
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
-- CU-55
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Consultar @id_asiento INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @tipo_origen NVARCHAR(20) = NULL, @id_cuenta INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT a.id_asiento, a.fecha, a.tipo_origen, a.id_origen, a.glosa, a.total_debe, a.total_haber, a.estado, a.id_asiento_revierte
    FROM dbo.Asiento a
    WHERE (@id_asiento IS NULL OR a.id_asiento = @id_asiento) AND (@desde IS NULL OR a.fecha >= @desde) AND (@hasta IS NULL OR a.fecha <= @hasta)
      AND (@tipo_origen IS NULL OR a.tipo_origen = @tipo_origen)
      AND (@id_cuenta IS NULL OR EXISTS (SELECT 1 FROM dbo.DetalleAsiento d WHERE d.id_asiento = a.id_asiento AND d.id_cuenta = @id_cuenta))
    ORDER BY a.fecha DESC, a.id_asiento DESC;
    IF @id_asiento IS NOT NULL
        SELECT d.id_detalle, c.codigo, c.nombre AS cuenta, d.debe, d.haber FROM dbo.DetalleAsiento d JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta WHERE d.id_asiento = @id_asiento ORDER BY d.id_detalle;
END;
GO
-- CU-56: reversión (asiento inverso vinculado al original, que nunca se edita ni se borra)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Revertir @id_asiento INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0 THROW 50003, N'No tiene permiso para revertir asientos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @tipo NVARCHAR(20), @estado NVARCHAR(15), @debe DECIMAL(14,2);
    SELECT @tipo = tipo_origen, @estado = estado, @debe = total_debe FROM dbo.Asiento WITH (UPDLOCK) WHERE id_asiento = @id_asiento;
    IF @tipo IS NULL THROW 50001, N'El asiento no existe.', 1;
    IF @estado <> N'Contabilizado' OR @tipo = N'Reversion' THROW 50001, N'Solo se puede revertir un asiento contabilizado que no sea una reversión.', 1;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE), @anio SMALLINT = YEAR(SYSDATETIME()), @mes TINYINT = MONTH(SYSDATETIME()), @per INT, @est NVARCHAR(10), @id INT;
    SELECT @per = id_periodo, @est = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    BEGIN TRAN;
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
-- CU-56: ajuste manual. Líneas (JSON): [{"id_cuenta":1,"debe":100,"haber":0},{"id_cuenta":2,"debe":0,"haber":100}]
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
/* ---------- Activos fijos (CU-58) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_Registrar
    @descripcion NVARCHAR(150), @costo DECIMAL(14,2), @fecha_adquisicion DATE, @vida_util_meses INT, @id_detalle_compra INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF @costo IS NULL OR @costo <= 0 OR @vida_util_meses IS NULL OR @vida_util_meses <= 0 THROW 50001, N'El costo y la vida útil deben ser mayores que cero.', 1;
    IF @id_detalle_compra IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.DetalleCompra WHERE id_detalle = @id_detalle_compra AND destino = N'BienDurable')
        THROW 50001, N'La línea de compra indicada no existe o no está clasificada como bien durable.', 1;
    INSERT dbo.ActivoFijo(descripcion,costo,fecha_adquisicion,vida_util,id_detalle_compra) VALUES (@descripcion,@costo,@fecha_adquisicion,@vida_util_meses,@id_detalle_compra);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Activo fijo registrado', @id;
    SELECT @id AS id_activo;
END;
GO
-- Depreciación en línea recta del mes indicado: actualiza cada activo y genera un asiento único del mes
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_CalcularDepreciacion @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF @mes NOT BETWEEN 1 AND 12 THROW 50001, N'Mes inválido.', 1;
    DECLARE @origen INT = @anio * 100 + @mes, @fin DATE = EOMONTH(DATEFROMPARTS(@anio,@mes,1));
    IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Depreciacion' AND id_origen = @origen) THROW 50001, N'La depreciación de ese mes ya fue calculada.', 1;
    CREATE TABLE #base(base NVARCHAR(12), id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @total DECIMAL(14,2), @cant INT;
    BEGIN TRAN;
        SELECT id_activo, CASE WHEN ROUND(costo / vida_util, 2) > costo - depreciacion_acumulada THEN costo - depreciacion_acumulada ELSE ROUND(costo / vida_util, 2) END AS cuota
        INTO #cuotas FROM dbo.ActivoFijo WHERE estado = N'EnUso' AND fecha_adquisicion <= @fin AND depreciacion_acumulada < costo;
        SELECT @total = COALESCE(SUM(cuota),0), @cant = COUNT(*) FROM #cuotas;
        IF @total <= 0 THROW 50001, N'No hay activos con depreciación pendiente en ese mes.', 1;
        UPDATE a SET depreciacion_acumulada = a.depreciacion_acumulada + c.cuota FROM dbo.ActivoFijo a JOIN #cuotas c ON c.id_activo = a.id_activo;
        INSERT #base VALUES (N'DEPRECIACION', NULL, @total);
        EXEC dbo.usp_Asiento_Construir N'Depreciacion', @origen, @fin, N'Depreciación de activos fijos', @id_usuario;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_DarDeBaja @id_activo INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.ActivoFijo SET estado = N'DadoDeBaja' WHERE id_activo = @id_activo AND estado = N'EnUso';
    IF @@ROWCOUNT = 0 THROW 50001, N'El activo no existe o ya fue dado de baja.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Activo fijo dado de baja', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_Listar @solo_en_uso BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'ACTIVOS_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar los activos fijos.', 1;
    SELECT id_activo, descripcion, costo, fecha_adquisicion, vida_util AS vida_util_meses, depreciacion_acumulada, costo - depreciacion_acumulada AS valor_en_libros, estado
    FROM dbo.ActivoFijo WHERE @solo_en_uso = 0 OR estado = N'EnUso' ORDER BY fecha_adquisicion;
END;
GO
/* ---------- Reportes contables (CU-59) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_LibroDiario @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT a.fecha, a.id_asiento, a.glosa, c.codigo, c.nombre AS cuenta, d.debe, d.haber
    FROM dbo.Asiento a JOIN dbo.DetalleAsiento d ON d.id_asiento = a.id_asiento JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE a.fecha BETWEEN @desde AND @hasta ORDER BY a.fecha, a.id_asiento, d.id_detalle;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Mayor @id_cuenta INT, @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    DECLARE @nat NVARCHAR(10) = (SELECT naturaleza FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta);
    IF @nat IS NULL THROW 50001, N'La cuenta no existe.', 1;
    SELECT a.fecha, a.id_asiento, a.glosa, d.debe, d.haber,
           SUM(CASE WHEN @nat = N'Deudora' THEN d.debe - d.haber ELSE d.haber - d.debe END) OVER (ORDER BY a.fecha, a.id_asiento, d.id_detalle ROWS UNBOUNDED PRECEDING) AS saldo
    FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento
    WHERE d.id_cuenta = @id_cuenta AND a.fecha BETWEEN @desde AND @hasta ORDER BY a.fecha, a.id_asiento, d.id_detalle;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_BalanceComprobacion @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT c.codigo, c.nombre, c.tipo, SUM(d.debe) AS total_debe, SUM(d.haber) AS total_haber,
           CASE WHEN SUM(d.debe) >= SUM(d.haber) THEN SUM(d.debe) - SUM(d.haber) ELSE 0 END AS saldo_deudor,
           CASE WHEN SUM(d.haber) > SUM(d.debe) THEN SUM(d.haber) - SUM(d.debe) ELSE 0 END AS saldo_acreedor
    FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE a.fecha BETWEEN @desde AND @hasta GROUP BY c.codigo, c.nombre, c.tipo ORDER BY c.codigo;
END;
GO

/* ================= REPORTES OPERATIVOS ================= */
-- CU-60: ventas confirmadas por día, por producto y por medio de pago
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Ventas @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT CAST(v.fecha AS DATE) AS dia, COUNT(*) AS ventas, SUM(v.total) AS total, SUM(v.descuento_total) AS descuentos
    FROM dbo.Venta v WHERE v.estado = N'Confirmada' AND v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY CAST(v.fecha AS DATE) ORDER BY dia;
    SELECT p.nombre AS producto, SUM(d.cantidad) AS unidades, SUM(d.subtotal) AS importe
    FROM dbo.DetalleVenta d JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY p.nombre ORDER BY importe DESC;
    SELECT m.nombre AS medio_pago, COUNT(*) AS cobros, SUM(c.monto) AS importe
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta AND v.estado <> N'Anulada' JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.fecha >= @desde AND c.fecha < DATEADD(DAY,1,@hasta) GROUP BY m.nombre ORDER BY importe DESC;
END;
GO
-- CU-61
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Compras @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT pv.nombre AS proveedor, COUNT(*) AS compras, SUM(c.total) AS total_comprado, SUM(c.saldo_por_pagar) AS saldo_por_pagar
    FROM dbo.Compra c JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor WHERE c.estado <> N'Anulada' AND c.fecha BETWEEN @desde AND @hasta GROUP BY pv.nombre ORDER BY total_comprado DESC;
    SELECT p.nombre AS producto, SUM(d.cantidad) AS unidades, SUM(d.cantidad * d.costo_unitario) AS costo_factura, SUM(d.cantidad * COALESCE(d.costo_ajustado,d.costo_unitario)) AS costo_ajustado
    FROM dbo.DetalleCompra d JOIN dbo.Compra c ON c.id_compra = d.id_compra AND c.estado <> N'Anulada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE c.fecha BETWEEN @desde AND @hasta GROUP BY p.nombre ORDER BY costo_ajustado DESC;
END;
GO
-- CU-62
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Inventario @dias_vencimiento INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT p.nombre AS producto, SUM(l.cantidad) AS unidades, SUM(l.cantidad * p.precio_costo) AS valor_al_costo
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto WHERE l.cantidad > 0 GROUP BY p.nombre ORDER BY valor_al_costo DESC;
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias_vencimiento, @id_usuario;
END;
GO
