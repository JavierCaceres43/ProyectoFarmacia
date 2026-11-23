USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 009: PRO-04 - Historial completo en Promociones.
-- ============================================================

CREATE OR ALTER PROCEDURE dbo.usp_Campana_Registrar @nombre NVARCHAR(100), @tipo NVARCHAR(40), @fecha_inicio DATE, @fecha_fin DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @fecha_fin < @fecha_inicio THROW 50001, N'La fecha de fin no puede ser anterior a la de inicio.', 1;
    DECLARE @id_campana INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Campana(nombre,tipo,fecha_inicio,fecha_fin) VALUES (@nombre,@tipo,@fecha_inicio,@fecha_fin);
        SET @id_campana = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Campaña ', @id_campana, N': ', @nombre, N', ', @tipo, N', ', CONVERT(NVARCHAR(10), @fecha_inicio, 23), N' a ', CONVERT(NVARCHAR(10), @fecha_fin, 23)), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña registrada', @referencia;
    COMMIT;
    SELECT @id_campana AS id_campana;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Registrar @id_campana INT, @nombre NVARCHAR(100), @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente')) THROW 50001, N'La campaña no existe o ya terminó.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    DECLARE @id_promocion INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Promocion(id_campana,nombre,tipo_descuento,valor) VALUES (@id_campana,@nombre,@tipo_descuento,@valor);
        SET @id_promocion = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Promoción ', @id_promocion, N': campaña ', @id_campana, N', ', @tipo_descuento, N' ', @valor), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Promoción registrada', @referencia;
    COMMIT;
    SELECT @id_promocion AS id_promocion;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Modificar @id_promocion INT, @nombre NVARCHAR(100), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    DECLARE @estado_campana NVARCHAR(12), @nombre_anterior NVARCHAR(100), @referencia NVARCHAR(200);
    SELECT @estado_campana = c.estado, @nombre_anterior = p.nombre
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE p.id_promocion = @id_promocion;
    IF @estado_campana IS NULL THROW 50001, N'La promoción no existe.', 1;
    IF @estado_campana NOT IN (N'Pendiente', N'Vigente') THROW 50001, N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.', 1;
    BEGIN TRAN;
        UPDATE dbo.Promocion SET nombre = @nombre WHERE id_promocion = @id_promocion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Promoción ', @id_promocion, N': nombre "', @nombre_anterior, N'" -> "', @nombre, N'"'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Promoción modificada', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ConfigurarDescuento @id_promocion INT, @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT, @id_producto_ejemplo INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    DECLARE @estado_campana NVARCHAR(12), @tipo_anterior NVARCHAR(12), @valor_anterior DECIMAL(12,2), @referencia NVARCHAR(200);
    SELECT @estado_campana = c.estado, @tipo_anterior = p.tipo_descuento, @valor_anterior = p.valor
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE p.id_promocion = @id_promocion;
    IF @estado_campana IS NULL THROW 50001, N'La promoción no existe.', 1;
    IF @estado_campana NOT IN (N'Pendiente', N'Vigente') THROW 50001, N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    -- PRO-01: para Monto, el porcentaje efectivo de cada producto no puede superar el maximo
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;
    IF @tipo_descuento = N'Monto' AND EXISTS (
        SELECT 1
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'), @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END
    -- PRO-02: ninguna promocion puede dejar el precio final por debajo del piso (minimo o costo)
    IF EXISTS (
        SELECT 1
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND (
                CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
    ) BEGIN
        DECLARE @prod2 NVARCHAR(150), @piso2 DECIMAL(12,2), @final2 DECIMAL(12,2);
        SELECT TOP (1) @prod2 = REPLACE(p.nombre, N'%', N'%%'),
                       @piso2 = CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo THEN p.precio_costo ELSE p.precio_minimo_venta END,
                       @final2 = CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END END
        FROM dbo.ProductoPromocion pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE pp.id_promocion = @id_promocion AND pp.excluido = 0
          AND (
                CASE WHEN @tipo_descuento = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
        ORDER BY p.nombre;
        DECLARE @msg2 NVARCHAR(400) = CONCAT(N'La promoción dejaría el precio de "', @prod2, N'" por debajo del mínimo autorizado (', @piso2, N').');
        THROW 50001, @msg2, 1;
    END
    BEGIN TRAN;
        UPDATE dbo.Promocion SET tipo_descuento = @tipo_descuento, valor = @valor WHERE id_promocion = @id_promocion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Promoción ', @id_promocion, N': descuento ', @tipo_anterior, N' ', @valor_anterior, N' -> ', @tipo_descuento, N' ', @valor), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Descuento de promoción configurado', @referencia;
    COMMIT;
    SELECT p.id_producto, p.nombre, p.precio_venta AS precio_original,
           CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS descuento,
           p.precio_venta - CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS precio_final
    FROM dbo.Producto p WHERE p.id_producto = @id_producto_ejemplo;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_AsignarProductos @id_promocion INT, @productos NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    DECLARE @estado_campana NVARCHAR(12);
    SELECT @estado_campana = c.estado
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE p.id_promocion = @id_promocion;
    IF @estado_campana IS NULL THROW 50001, N'La promoción no existe.', 1;
    IF @estado_campana NOT IN (N'Pendiente', N'Vigente') THROW 50001, N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.', 1;
    IF ISJSON(@productos) <> 1 THROW 50001, N'La lista de productos debe ser un JSON válido.', 1;
    CREATE TABLE #p(id_producto INT, excluido BIT);
    INSERT #p SELECT DISTINCT id_producto, COALESCE(excluido,0) FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', excluido BIT '$.excluido');
    IF EXISTS (SELECT 1 FROM #p x LEFT JOIN dbo.Producto p ON p.id_producto = x.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    -- PRO-01: para Monto, el porcentaje efectivo de cada producto no puede superar el maximo
    DECLARE @tipo NVARCHAR(12), @valor DECIMAL(12,2);
    SELECT @tipo = tipo_descuento, @valor = valor FROM dbo.Promocion WHERE id_promocion = @id_promocion;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;
    IF @tipo = N'Monto' AND EXISTS (
        SELECT 1
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE x.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'), @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE x.excluido = 0
          AND @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END
    -- PRO-02: ninguna promocion puede dejar el precio final por debajo del piso (minimo o costo)
    IF EXISTS (
        SELECT 1
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE x.excluido = 0
          AND (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
    ) BEGIN
        DECLARE @prod3 NVARCHAR(150), @piso3 DECIMAL(12,2);
        SELECT TOP (1) @prod3 = REPLACE(p.nombre, N'%', N'%%'),
                       @piso3 = CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo THEN p.precio_costo ELSE p.precio_minimo_venta END
        FROM #p x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE x.excluido = 0
          AND (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
        ORDER BY p.nombre;
        DECLARE @msg3 NVARCHAR(400) = CONCAT(N'La promoción dejaría el precio de "', @prod3, N'" por debajo del mínimo autorizado (', @piso3, N').');
        THROW 50001, @msg3, 1;
    END
    DECLARE @n_antes INT, @ids_antes NVARCHAR(MAX);
    SELECT @n_antes = COUNT(*), @ids_antes = STRING_AGG(CAST(id_producto AS NVARCHAR(20)), N',')
    FROM dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
    BEGIN TRAN;
        DELETE dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) SELECT @id_promocion, id_producto, excluido FROM #p;
        DECLARE @n_ahora INT, @ids_ahora NVARCHAR(MAX), @historial NVARCHAR(200);
        SET @n_ahora = (SELECT COUNT(*) FROM #p);
        SET @ids_ahora = (SELECT STRING_AGG(CAST(id_producto AS NVARCHAR(20)), N',') FROM #p);
        SET @historial = LEFT(CONCAT(N'Promoción ', @id_promocion, N': ', @n_antes, N' productos -> ', @n_ahora, N' productos (antes: ',
                                      COALESCE(@ids_antes, N'(ninguno)'), N'; ahora: ', COALESCE(@ids_ahora, N'(ninguno)'), N')'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Productos de promoción asignados', @historial;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Campana_Finalizar @id_campana INT, @desactivar BIT = 0, @motivo NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @desactivar = 1 AND NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Para desactivar una campaña indique el motivo.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Campana SET estado = CASE WHEN @desactivar = 1 THEN N'Desactivada' ELSE N'Finalizada' END WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente');
        IF @@ROWCOUNT = 0 THROW 50001, N'La campaña no existe o ya está finalizada.', 1;
        IF @desactivar = 1
            SET @referencia = LEFT(CONCAT(N'Campaña ', @id_campana, N': Desactivada. Motivo: ', @motivo), 200);
        ELSE
            IF NULLIF(LTRIM(RTRIM(@motivo)), N'') IS NULL
                SET @referencia = LEFT(CONCAT(N'Campaña ', @id_campana, N': Finalizada'), 200);
            ELSE
                SET @referencia = LEFT(CONCAT(N'Campaña ', @id_campana, N': Finalizada. Motivo: ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña finalizada o desactivada', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Desactivar @id_promocion INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    DECLARE @estado_campana NVARCHAR(12), @referencia NVARCHAR(200);
    SELECT @estado_campana = c.estado
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE p.id_promocion = @id_promocion;
    IF @estado_campana IS NULL THROW 50001, N'La promoción no existe.', 1;
    IF @estado_campana NOT IN (N'Pendiente', N'Vigente') THROW 50001, N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    BEGIN TRAN;
        UPDATE dbo.Promocion SET estado = N'Inactiva' WHERE id_promocion = @id_promocion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Promoción ', @id_promocion, N': desactivada. Motivo: ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Promoción desactivada', @referencia;
    COMMIT;
END;
GO