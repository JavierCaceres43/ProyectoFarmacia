USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 068: CAT-01 / TRV-07 - tanda B (precios al modificar y
-- ObtenerPorCodigo con presentacion).
-- usp_Producto_Modificar: misma firma. Si cambia precio_venta recalcula
-- los precios de las presentaciones; sincroniza el nombre de la base con
-- unidad_base; no permite dejar de fraccionar si hay presentaciones con
-- factor > 1. UPDATE e historial dentro de BEGIN TRAN ... COMMIT.
-- usp_Producto_ObtenerPorCodigo: misma firma. Agrega al final
-- id_presentacion, presentacion_venta, factor y precio_presentacion
-- (la base si el codigo no tiene presentacion asociada).
-- ============================================================

/* ---------- CU-09: Modificar producto ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Modificar
    @id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4),
    @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT,
    @precio_minimo_venta DECIMAL(12,2) = NULL,
    @es_fraccionable BIT = NULL, @unidad_base NVARCHAR(30) = NULL, @tipo_dispensacion NVARCHAR(20) = NULL,
    @principio_activo NVARCHAR(120) = NULL, @concentracion NVARCHAR(60) = NULL, @forma_farmaceutica NVARCHAR(60) = NULL,
    @laboratorio NVARCHAR(100) = NULL, @registro_sanitario NVARCHAR(40) = NULL, @cadena_frio BIT = NULL, @es_medicamento BIT = NULL
AS BEGIN
    -- Nota (regla 10 de AGENTS.md): a diferencia de otras migraciones, aqui NO se usa
    -- SET XACT_ABORT ON porque dejaria inutilizable la transaccion del llamador cuando
    -- captura un error de Modificar y sigue escribiendo (prueba 020). La transaccion
    -- sigue garantizando atomicidad del UPDATE + recalculo + historial.
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada')
        THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion AND id_producto <> @id_producto)
        THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    DECLARE @controla_lote_actual BIT = (SELECT controla_lote FROM dbo.Producto WHERE id_producto = @id_producto);
    IF @controla_lote_actual = 0 AND @controla_lote = 1 AND EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @id_producto AND cantidad > 0 AND fecha_vencimiento IS NULL)
        THROW 50001, N'No se puede cambiar a control por lote: hay lotes con stock y sin vencimiento; corríjalos con usp_Lote_CorregirVencimiento.', 1;
    IF @controla_lote = 0 AND EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @id_producto AND fecha_vencimiento IS NOT NULL AND cantidad > 0)
        THROW 50001, N'No se puede dejar de controlar lote mientras existan lotes con vencimiento y stock.', 1;

    DECLARE @tipo_anterior NVARCHAR(20) = (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @es_frac_actual BIT = (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @unidad_actual NVARCHAR(30) = (SELECT unidad_base FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @es_med_actual BIT = (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @id_producto);

    DECLARE @es_frac_final BIT = COALESCE(@es_fraccionable, @es_frac_actual);
    DECLARE @unidad_final NVARCHAR(30);
    IF @es_fraccionable IS NULL
        SET @unidad_final = CASE WHEN @unidad_base IS NULL THEN @unidad_actual
                                WHEN LTRIM(RTRIM(@unidad_base)) = N'' THEN NULL
                                ELSE LTRIM(RTRIM(@unidad_base)) END;
    ELSE IF @es_fraccionable = 0
        SET @unidad_final = NULL;
    ELSE
        SET @unidad_final = CASE WHEN @unidad_base IS NULL THEN @unidad_actual
                                WHEN LTRIM(RTRIM(@unidad_base)) = N'' THEN NULL
                                ELSE LTRIM(RTRIM(@unidad_base)) END;

    DECLARE @tipo_final NVARCHAR(20) = COALESCE(@tipo_dispensacion, @tipo_anterior);
    DECLARE @es_med_final BIT = COALESCE(@es_medicamento, @es_med_actual);

    IF @es_frac_final = 0 SET @unidad_final = NULL;

    IF @tipo_final NOT IN (N'OTC', N'RecetaSimple', N'Psicotropico', N'Estupefaciente')
        THROW 50001, N'El tipo de dispensación debe ser OTC, RecetaSimple, Psicotropico o Estupefaciente.', 1;
    IF @es_frac_final = 1 AND @unidad_final IS NULL
        THROW 50001, N'Un producto fraccionable requiere unidad base.', 1;
    IF @es_med_final = 0 AND @tipo_final <> N'OTC'
        THROW 50001, N'Un producto no medicamento solo admite dispensación OTC.', 1;

    /* CAT-01: un producto no fraccionable solo admite su presentación base. */
    IF @es_frac_final = 0 AND EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND factor > 1)
    BEGIN
        DECLARE @msg_frac NVARCHAR(2048) = N'No se puede dejar de fraccionar: el producto tiene presentaciones con factor mayor a 1.';
        THROW 50001, @msg_frac, 1;
    END;

    /* CAT-06: el costo enviado solo se acepta si el producto nunca tuvo recepciones de mercaderia
       confirmadas. La condicion es la misma con la que usp_Recepcion_Confirmar actualiza precio_costo. */
    DECLARE @costo_actual DECIMAL(12,4) = (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @precio_venta_anterior DECIMAL(12,2) = (SELECT precio_venta FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @tuvo_recepciones BIT = CASE WHEN EXISTS (
        SELECT 1 FROM dbo.Recepcion r
        JOIN dbo.DetalleRecepcion dr ON dr.id_recepcion = r.id_recepcion
        JOIN dbo.DetalleCompra dc ON dc.id_detalle = dr.id_detalle_compra
        WHERE r.estado = N'Confirmada' AND dc.id_producto = @id_producto
          AND dc.destino = N'Mercaderia' AND dr.cant_recibida - dr.cant_danada > 0) THEN 1 ELSE 0 END;
    -- NULL conserva el costo guardado (antes guardaba 0); con recepciones se ignora el enviado.
    DECLARE @costo_efectivo DECIMAL(12,4) =
        CASE WHEN @precio_costo IS NULL THEN @costo_actual
             WHEN @tuvo_recepciones = 1 THEN @costo_actual
             ELSE @precio_costo END;

    DECLARE @min_eff DECIMAL(12,2) = COALESCE(@precio_minimo_venta, (SELECT precio_minimo_venta FROM dbo.Producto WHERE id_producto = @id_producto));
    IF @min_eff IS NOT NULL AND @min_eff > @precio_venta THROW 50001, N'El precio mínimo de venta no puede ser mayor que el precio de venta.', 1;
    IF @min_eff IS NOT NULL AND @min_eff < COALESCE(@costo_efectivo, 0) THROW 50001, N'El precio mínimo de venta no puede ser menor que el costo real del producto.', 1;

    BEGIN TRAN;
        UPDATE dbo.Producto SET
            nombre = @nombre,
            marca = @marca,
            presentacion = @presentacion,
            precio_costo = @costo_efectivo,
            precio_venta = @precio_venta,
            controla_lote = @controla_lote,
            stock_minimo = COALESCE(@stock_minimo, 0),
            id_categoria = @id_categoria,
            precio_minimo_venta = COALESCE(@precio_minimo_venta, precio_minimo_venta),
            es_fraccionable = @es_frac_final,
            unidad_base = @unidad_final,
            tipo_dispensacion = @tipo_final,
            principio_activo = CASE WHEN @principio_activo IS NULL THEN principio_activo
                                   WHEN LTRIM(RTRIM(@principio_activo)) = N'' THEN NULL
                                   ELSE LTRIM(RTRIM(@principio_activo)) END,
            concentracion = CASE WHEN @concentracion IS NULL THEN concentracion
                                 WHEN LTRIM(RTRIM(@concentracion)) = N'' THEN NULL
                                 ELSE LTRIM(RTRIM(@concentracion)) END,
            forma_farmaceutica = CASE WHEN @forma_farmaceutica IS NULL THEN forma_farmaceutica
                                     WHEN LTRIM(RTRIM(@forma_farmaceutica)) = N'' THEN NULL
                                     ELSE LTRIM(RTRIM(@forma_farmaceutica)) END,
            laboratorio = CASE WHEN @laboratorio IS NULL THEN laboratorio
                               WHEN LTRIM(RTRIM(@laboratorio)) = N'' THEN NULL
                               ELSE LTRIM(RTRIM(@laboratorio)) END,
            registro_sanitario = CASE WHEN @registro_sanitario IS NULL THEN registro_sanitario
                                     WHEN LTRIM(RTRIM(@registro_sanitario)) = N'' THEN NULL
                                     ELSE LTRIM(RTRIM(@registro_sanitario)) END,
            cadena_frio = COALESCE(@cadena_frio, cadena_frio),
            es_medicamento = @es_med_final
        WHERE id_producto = @id_producto;
        IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;

        -- CAT-01: la base se llama como la unidad base (o 'Unidad' si no es fraccionable).
        DECLARE @base_nombre NVARCHAR(60) =
            CASE WHEN @es_frac_final = 1 AND @unidad_final IS NOT NULL THEN @unidad_final ELSE N'Unidad' END;
        IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND factor = 1 AND nombre <> @base_nombre)
        BEGIN
            IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND factor <> 1 AND nombre = @base_nombre)
            BEGIN
                DECLARE @msg_base NVARCHAR(2048) = CONCAT(N'No se puede renombrar la presentación base a "', @base_nombre, N'": ya existe otra presentación con ese nombre.');
                THROW 50001, @msg_base, 1;
            END;
            UPDATE dbo.PresentacionProducto SET nombre = @base_nombre WHERE id_producto = @id_producto AND factor = 1;
        END;

        -- CAT-01: si cambia el precio de venta, se recalculan las presentaciones y se deja el rastro del precio.
        IF @precio_venta_anterior IS NOT NULL AND @precio_venta_anterior <> @precio_venta
        BEGIN
            INSERT dbo.HistorialPrecio (id_producto, precio_anterior, precio_nuevo, fecha, id_usuario)
            VALUES (@id_producto, @precio_venta_anterior, @precio_venta, SYSDATETIME(), @id_usuario);
            EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @id_producto;
        END;

        DECLARE @referencia NVARCHAR(200) = CAST(@id_producto AS NVARCHAR(20));
        IF @tipo_dispensacion IS NOT NULL AND @tipo_dispensacion <> @tipo_anterior
            SET @referencia = LEFT(CONCAT(N'Producto ', @id_producto, N': dispensación ', @tipo_anterior, N' -> ', @tipo_final), 200);
        ELSE
            SET @referencia = LEFT(CONCAT(N'Producto ', @id_producto), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @referencia;
    COMMIT;
END;
GO

/* ---------- Obtener por codigo ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_ObtenerPorCodigo @codigo NVARCHAR(60), @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_venta, p.estado,
           COALESCE((SELECT SUM(l.cantidad - l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
                      AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0) AS stock_disponible,
           (SELECT MIN(l.fecha_vencimiento) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
            AND l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) AS proximo_vencimiento,
           p.tipo_dispensacion, p.es_fraccionable, p.unidad_base, p.controla_lote,
           p.cadena_frio, p.es_medicamento,
           COALESCE(pp.id_presentacion, base.id_presentacion) AS id_presentacion,
           COALESCE(pp.nombre, base.nombre) AS presentacion_venta,
           COALESCE(pp.factor, base.factor) AS factor,
           COALESCE(pp.precio_venta, base.precio_venta) AS precio_presentacion
    FROM dbo.CodigoProducto cp
    JOIN dbo.Producto p ON p.id_producto = cp.id_producto
    LEFT JOIN dbo.PresentacionProducto pp ON pp.id_presentacion = cp.id_presentacion
    OUTER APPLY (SELECT TOP 1 b.id_presentacion, b.nombre, b.factor, b.precio_venta
                 FROM dbo.PresentacionProducto b
                 WHERE b.id_producto = p.id_producto AND b.factor = 1
                 ORDER BY b.id_presentacion) base
    WHERE cp.codigo = @codigo AND cp.activo = 1;
END;
GO
