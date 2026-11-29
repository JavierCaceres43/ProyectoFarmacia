USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 019: CAT-06 - el costo de compra manda sobre la edicion manual.
-- En usp_Producto_Modificar: si el producto ya tuvo recepciones de
-- mercaderia confirmadas, se IGNORA @precio_costo y se conserva el costo
-- guardado (sin error); si no las tuvo, se acepta el costo enviado (carga
-- inicial). La condicion es la misma con la que usp_Recepcion_Confirmar
-- actualiza Producto.precio_costo: recepcion Confirmada, linea con
-- destino = 'Mercaderia' y cant_recibida - cant_danada > 0.
-- La validacion del precio minimo (PRO-02) usa el costo EFECTIVO (el que
-- queda guardado), para que no se pueda saltar enviando costo = 0.
--
-- CAMBIO DE COMPORTAMIENTO DOCUMENTADO: @precio_costo = NULL ya no guarda 0;
-- ahora conserva el costo guardado (con y sin recepciones).
--
-- En usp_Producto_Obtener: se agrega al final la columna costo_editable
-- (1 = el costo se puede editar porque no hubo recepciones; 0 = no), visible
-- para cualquier usuario con permiso de consulta.
-- Las firmas de ambos procedimientos no cambian.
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

    /* CAT-06: el costo enviado solo se acepta si el producto nunca tuvo recepciones de mercaderia
       confirmadas. La condicion es la misma con la que usp_Recepcion_Confirmar actualiza precio_costo. */
    DECLARE @costo_actual DECIMAL(12,4) = (SELECT precio_costo FROM dbo.Producto WHERE id_producto = @id_producto);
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

    DECLARE @referencia NVARCHAR(200) = CAST(@id_producto AS NVARCHAR(20));
    IF @tipo_dispensacion IS NOT NULL AND @tipo_dispensacion <> @tipo_anterior
        SET @referencia = LEFT(CONCAT(N'Producto ', @id_producto, N': dispensación ', @tipo_anterior, N' -> ', @tipo_final), 200);
    ELSE
        SET @referencia = LEFT(CONCAT(N'Producto ', @id_producto), 200);
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @referencia;
END;
GO

/* ---------- Obtener detalle ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Obtener @id_producto INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    DECLARE @puede_ver_costos BIT = dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_GESTIONAR');
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_venta, p.controla_lote, p.stock_minimo, p.estado,
           p.id_categoria, c.nombre AS categoria, p.es_fraccionable, p.unidad_base, p.tipo_dispensacion,
           p.principio_activo, p.concentracion, p.forma_farmaceutica, p.laboratorio, p.registro_sanitario, p.cadena_frio, p.es_medicamento,
           CASE WHEN @puede_ver_costos = 1 THEN p.precio_costo ELSE NULL END AS precio_costo,
           CASE WHEN @puede_ver_costos = 1 THEN p.precio_minimo_venta ELSE NULL END AS precio_minimo_venta,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.Recepcion r
                                  JOIN dbo.DetalleRecepcion dr ON dr.id_recepcion = r.id_recepcion
                                  JOIN dbo.DetalleCompra dc ON dc.id_detalle = dr.id_detalle_compra
                                  WHERE r.estado = N'Confirmada' AND dc.id_producto = p.id_producto
                                    AND dc.destino = N'Mercaderia' AND dr.cant_recibida - dr.cant_danada > 0)
                     THEN 0 ELSE 1 END AS BIT) AS costo_editable
    FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
    WHERE p.id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
END;
GO
