USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 047: PRO-11a - Alcance por categoria o marca.
--
-- Tabla PromocionAlcance: promocion + alcance Categoria/Marca,
-- exclusion de producto explicita sigue en ProductoPromocion.
-- fn_PromocionVigente incluye producto si:
--   ProductoPromocion excluido=0 OR PromocionAlcance excluido=0
--      (categoria/marca coincidente)
-- ProductoPromocion excluido=1 tiene prioridad (exclusion explicita).
--
-- usp_Promocion_AsignarAlcance reemplaza la lista de alcances.
-- PRO-03: solo campanas Pendiente/Vigente.
-- PRO-04: historial en campanas Vigente.
-- ============================================================

IF COL_LENGTH(N'dbo.PromocionAlcance', N'marca') IS NULL
BEGIN
    ALTER TABLE dbo.PromocionAlcance ADD marca NVARCHAR(200) NULL;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints
               WHERE name = N'CK_PromAlc_Marca' AND parent_object_id = OBJECT_ID(N'dbo.PromocionAlcance'))
BEGIN
    ALTER TABLE dbo.PromocionAlcance ADD CONSTRAINT CK_PromAlc_Marca
        CHECK (tipo <> N'Marca' OR (marca IS NOT NULL AND LTRIM(RTRIM(marca)) <> N''));
END;
GO

/* Reemplaza UQ_PromoAlcance por unicidad filtrada por tipo. */
IF EXISTS (SELECT 1 FROM sys.key_constraints
           WHERE name = N'UQ_PromoAlcance' AND parent_object_id = OBJECT_ID(N'dbo.PromocionAlcance'))
    ALTER TABLE dbo.PromocionAlcance DROP CONSTRAINT UQ_PromoAlcance;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_PromAlc_Producto' AND object_id = OBJECT_ID(N'dbo.PromocionAlcance'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_PromAlc_Producto ON dbo.PromocionAlcance(id_promocion,id_referencia)
        WHERE tipo = N'Producto';
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_PromAlc_Categoria' AND object_id = OBJECT_ID(N'dbo.PromocionAlcance'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_PromAlc_Categoria ON dbo.PromocionAlcance(id_promocion,id_referencia)
        WHERE tipo = N'Categoria';
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UQ_PromAlc_Marca' AND object_id = OBJECT_ID(N'dbo.PromocionAlcance'))
    CREATE UNIQUE NONCLUSTERED INDEX UQ_PromAlc_Marca ON dbo.PromocionAlcance(id_promocion,marca)
        WHERE tipo = N'Marca';
GO

CREATE OR ALTER FUNCTION dbo.fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))
RETURNS TABLE AS
RETURN
    SELECT TOP (1) pr.id_promocion, d.descuento_unitario
    FROM dbo.Promocion pr
    JOIN dbo.Campana c ON c.id_campana = pr.id_campana
    LEFT JOIN dbo.ProductoPromocion pp ON pp.id_promocion = pr.id_promocion AND pp.id_producto = @id_producto
    JOIN dbo.Producto p ON p.id_producto = @id_producto
    CROSS APPLY (SELECT dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) AS pct) x
    CROSS APPLY (SELECT CASE WHEN x.pct < 0 THEN 0 WHEN x.pct > 100 THEN 100 ELSE x.pct END AS maxpct) m
    CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                           THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
    CROSS APPLY (SELECT CAST(FLOOR((@precio - pi.piso) * 100.0) / 100.0 AS DECIMAL(12,2)) AS maxdesc_piso) cp
    CROSS APPLY (SELECT CASE WHEN ROUND(@precio * m.maxpct / 100.0, 2) < cp.maxdesc_piso
                            THEN ROUND(@precio * m.maxpct / 100.0, 2) ELSE cp.maxdesc_piso END AS cap_eff) ce
    CROSS APPLY (SELECT CAST(CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN ROUND(@precio * pr.valor / 100.0, 2)
                                  WHEN pr.valor > @precio THEN @precio ELSE pr.valor END AS DECIMAL(12,2)) AS bruto) b
    CROSS APPLY (SELECT CAST(CASE WHEN b.bruto > ce.cap_eff THEN ce.cap_eff ELSE b.bruto END AS DECIMAL(12,2)) AS descuento_unitario) d
    WHERE pr.estado = N'Activa' AND c.estado = N'Vigente'
      AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
      AND @precio > pi.piso
      AND NOT EXISTS (
            SELECT 1 FROM dbo.ProductoPromocion pp_x
            WHERE pp_x.id_promocion = pr.id_promocion AND pp_x.id_producto = @id_producto AND pp_x.excluido = 1)
      AND (
            EXISTS (
                SELECT 1 FROM dbo.ProductoPromocion pp_in
                WHERE pp_in.id_promocion = pr.id_promocion AND pp_in.id_producto = @id_producto AND pp_in.excluido = 0)
         OR EXISTS (
                SELECT 1 FROM dbo.PromocionAlcance a
                WHERE a.id_promocion = pr.id_promocion AND a.excluido = 0
                  AND ((a.tipo = N'Categoria' AND a.id_referencia = p.id_categoria)
                    OR (a.tipo = N'Marca' AND a.marca = p.marca))))
    ORDER BY b.bruto DESC, pr.id_promocion;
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

    /* Cobertura final: producto + categoria + marca; exclusion de producto gana. */
    CREATE TABLE #incluidos(id_producto INT PRIMARY KEY);
    INSERT #incluidos SELECT id_producto FROM dbo.ProductoPromocion
        WHERE id_promocion = @id_promocion AND excluido = 0;
    INSERT #incluidos
        SELECT p.id_producto FROM dbo.Producto p
        WHERE EXISTS (
                SELECT 1 FROM dbo.PromocionAlcance a
                WHERE a.id_promocion = @id_promocion AND a.excluido = 0
                  AND ((a.tipo = N'Categoria' AND a.id_referencia = p.id_categoria)
                    OR (a.tipo = N'Marca' AND a.marca = p.marca)))
          AND NOT EXISTS (SELECT 1 FROM #incluidos i WHERE i.id_producto = p.id_producto);
    DELETE i FROM #incluidos i
        JOIN dbo.ProductoPromocion pp_x ON pp_x.id_producto = i.id_producto
        WHERE pp_x.id_promocion = @id_promocion AND pp_x.excluido = 1;

    IF @tipo_descuento = N'Monto' AND EXISTS (
        SELECT 1
        FROM #incluidos pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'), @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM #incluidos pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        WHERE @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END
    -- PRO-02: ninguna promocion puede dejar el precio final por debajo del piso (minimo o costo)
    IF EXISTS (
        SELECT 1
        FROM #incluidos pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE (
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
        FROM #incluidos pp
        JOIN dbo.Producto p ON p.id_producto = pp.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE (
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

CREATE OR ALTER PROCEDURE dbo.usp_Promocion_AsignarAlcance
    @id_promocion INT, @alcances NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar promociones.', 1;

    DECLARE @estado_campana NVARCHAR(12);
    SELECT @estado_campana = c.estado
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE p.id_promocion = @id_promocion;
    IF @estado_campana IS NULL THROW 50001, N'La promoción no existe.', 1;
    IF @estado_campana NOT IN (N'Pendiente', N'Vigente')
        THROW 50001, N'La campaña de la promoción ya terminó o fue desactivada; no se puede modificar.', 1;

    IF @alcances IS NULL OR ISJSON(@alcances) <> 1
        THROW 50001, N'La lista de alcances debe ser un JSON válido.', 1;

    CREATE TABLE #a(
        tipo NVARCHAR(10) COLLATE DATABASE_DEFAULT NULL,
        id_categoria INT NULL,
        marca NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
        excluido BIT NULL);

    INSERT #a SELECT tipo, id_categoria, LTRIM(RTRIM(marca)), COALESCE(excluido,0)
    FROM OPENJSON(@alcances) WITH (
        tipo NVARCHAR(10) '$.tipo',
        id_categoria INT '$.id_categoria',
        marca NVARCHAR(200) '$.marca',
        excluido BIT '$.excluido');

    IF EXISTS (SELECT 1 FROM #a WHERE tipo IS NULL OR tipo NOT IN (N'Categoria', N'Marca'))
        THROW 50001, N'El tipo de alcance debe ser Categoria o Marca.', 1;
    IF EXISTS (SELECT 1 FROM #a WHERE tipo = N'Categoria' AND (id_categoria IS NULL OR marca IS NOT NULL))
        THROW 50001, N'El alcance por categoría requiere id_categoria y no admite marca.', 1;
    IF EXISTS (SELECT 1 FROM #a WHERE tipo = N'Marca' AND id_categoria IS NOT NULL)
        THROW 50001, N'El alcance por marca no admite id_categoria.', 1;
    IF EXISTS (SELECT 1 FROM #a WHERE tipo = N'Marca'
               AND (marca IS NULL OR LTRIM(RTRIM(marca)) = N''))
        THROW 50001, N'El alcance por marca requiere marca no vacía.', 1;
    IF EXISTS (SELECT 1 FROM #a WHERE tipo = N'Categoria' AND id_categoria IS NOT NULL AND marca IS NULL
               AND id_categoria < 0)
        THROW 50001, N'Hay categorías inexistentes en el alcance.', 1;
    IF EXISTS (SELECT 1 FROM #a a LEFT JOIN dbo.Categoria c ON c.id_categoria = a.id_categoria
               WHERE a.tipo = N'Categoria' AND a.id_categoria IS NOT NULL AND a.marca IS NULL AND c.id_categoria IS NULL)
        THROW 50001, N'Hay categorías inexistentes en el alcance.', 1;

    /* PRO-01 / PRO-02 sobre la cobertura final por producto, categoria y marca. */
    CREATE TABLE #incluidos(id_producto INT PRIMARY KEY);
    INSERT #incluidos SELECT id_producto FROM dbo.ProductoPromocion
        WHERE id_promocion = @id_promocion AND excluido = 0;
    INSERT #incluidos
        SELECT p.id_producto FROM dbo.Producto p
        WHERE EXISTS (
                SELECT 1 FROM #a a
                WHERE a.excluido = 0
                  AND ((a.tipo = N'Categoria' AND a.id_categoria = p.id_categoria)
                    OR (a.tipo = N'Marca' AND a.marca = p.marca)))
          AND NOT EXISTS (SELECT 1 FROM #incluidos i WHERE i.id_producto = p.id_producto);
    DELETE i FROM #incluidos i
        JOIN dbo.ProductoPromocion pp_x ON pp_x.id_producto = i.id_producto
        WHERE pp_x.id_promocion = @id_promocion AND pp_x.excluido = 1;

    DECLARE @tipo NVARCHAR(12), @valor DECIMAL(12,2);
    SELECT @tipo = tipo_descuento, @valor = valor FROM dbo.Promocion WHERE id_promocion = @id_promocion;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50);
    SET @maxpct = CASE WHEN @maxpct < 0 THEN 0 WHEN @maxpct > 100 THEN 100 ELSE @maxpct END;

    IF @tipo = N'Monto' AND EXISTS (
        SELECT 1
        FROM #incluidos x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE @valor * 100 > @maxpct * p.precio_venta)
    BEGIN
        DECLARE @prod NVARCHAR(150), @pct DECIMAL(8,2);
        SELECT TOP (1) @prod = REPLACE(p.nombre, N'%', N'%%'),
               @pct = CAST(@valor * 100.0 / p.precio_venta AS DECIMAL(8,2))
        FROM #incluidos x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        WHERE @valor * 100 > @maxpct * p.precio_venta
        ORDER BY p.nombre;
        DECLARE @msg NVARCHAR(400) = CONCAT(N'El descuento de monto equivale a ', @pct, N'%% del precio de "', @prod,
                                             N'" y supera el máximo autorizado (', @maxpct, N'%%).');
        THROW 50001, @msg, 1;
    END

    IF EXISTS (
        SELECT 1
        FROM #incluidos x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
    ) BEGIN
        DECLARE @prod2 NVARCHAR(150), @piso2 DECIMAL(12,2);
        SELECT TOP (1) @prod2 = REPLACE(p.nombre, N'%', N'%%'),
               @piso2 = CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo THEN p.precio_costo ELSE p.precio_minimo_venta END
        FROM #incluidos x
        JOIN dbo.Producto p ON p.id_producto = x.id_producto
        CROSS APPLY (SELECT CASE WHEN p.precio_minimo_venta IS NULL OR p.precio_minimo_venta < p.precio_costo
                               THEN p.precio_costo ELSE p.precio_minimo_venta END AS piso) pi
        WHERE (
                CASE WHEN @tipo = N'Porcentaje' THEN p.precio_venta - ROUND(p.precio_venta * @valor / 100.0, 2)
                     ELSE p.precio_venta - CASE WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END
                END < pi.piso
              )
        ORDER BY p.nombre;
        DECLARE @msg2 NVARCHAR(400) = CONCAT(N'La promoción dejaría el precio de "', @prod2, N'" por debajo del mínimo autorizado (', @piso2, N').');
        THROW 50001, @msg2, 1;
    END

    DECLARE @n_antes INT = (SELECT COUNT(*) FROM dbo.PromocionAlcance WHERE id_promocion = @id_promocion);

    BEGIN TRAN;
        DELETE dbo.PromocionAlcance WHERE id_promocion = @id_promocion;
        INSERT dbo.PromocionAlcance(id_promocion,tipo,id_referencia,marca,excluido)
        SELECT DISTINCT @id_promocion, tipo,
               CASE WHEN tipo = N'Categoria' THEN id_categoria ELSE 0 END,
               CASE WHEN tipo = N'Marca' THEN LTRIM(RTRIM(marca)) ELSE NULL END,
               COALESCE(excluido,0)
        FROM #a;

        IF @estado_campana = N'Vigente'
        BEGIN
            DECLARE @n_ahora INT = (SELECT COUNT(*) FROM dbo.PromocionAlcance WHERE id_promocion = @id_promocion);
            DECLARE @historial NVARCHAR(200);
            SET @historial = LEFT(CONCAT(N'Promoción ', @id_promocion, N': ', @n_antes, N' alcances -> ', @n_ahora, N' alcances'), 200);
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Alcance de promoción asignado', @historial;
        END
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Campana_Activar @id_campana INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado = N'Pendiente')
        THROW 50001, N'Solo se pueden activar campañas pendientes.', 1;
    IF NOT EXISTS (
        SELECT 1 FROM dbo.Promocion p
        WHERE p.id_campana = @id_campana AND p.estado = N'Activa'
          AND (
            EXISTS (SELECT 1 FROM dbo.ProductoPromocion pp
                    WHERE pp.id_promocion = p.id_promocion AND pp.excluido = 0)
         OR EXISTS (SELECT 1 FROM dbo.PromocionAlcance a
                    WHERE a.id_promocion = p.id_promocion AND a.excluido = 0)))
        THROW 50001, N'La campaña no tiene promociones con productos asociados.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND fecha_fin < CAST(SYSDATETIME() AS DATE))
        THROW 50001, N'La campaña ya terminó según sus fechas.', 1;
    UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @id_campana;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña activada', @id_campana;
END;
GO
