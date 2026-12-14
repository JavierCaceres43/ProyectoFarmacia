USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 033: CAT-01 / TRV-07 - presentaciones (tanda A, solo DB).
-- Modelo (D-01, decidido por la duena):
--   - Producto.precio_venta es el precio de la presentacion de REFERENCIA,
--     la de MAYOR factor del producto (contando deshabilitadas).
--   - PresentacionProducto.precio_venta es DERIVADO: la referencia conserva
--     Producto.precio_venta; las demas se prorratean por factor y se redondean
--     al paso REDONDEO_PRECIO_FRACCION (minimo un paso).
--   - Todo producto tiene su presentacion BASE (factor 1).
-- Crea fn_PrecioPresentacion, el parametro de redondeo, los procedimientos de
-- presentaciones, el backfill de la base y redefine usp_Producto_Registrar
-- (misma firma) para crear la base al dar de alta un producto.
-- ============================================================

/* ---------- Parametro de redondeo ---------- */
INSERT dbo.Parametro(clave, valor, descripcion, tipo, valor_min, valor_max, unidad)
SELECT v.clave, v.valor, v.descripcion, v.tipo, v.valor_min, v.valor_max, v.unidad
FROM (VALUES
    (N'REDONDEO_PRECIO_FRACCION', N'0.10', N'Paso de redondeo del precio de presentaciones fraccionadas', N'DEC',
     CAST(0.01 AS DECIMAL(18,4)), CAST(1.00 AS DECIMAL(18,4)), N'Bs')
) v(clave, valor, descripcion, tipo, valor_min, valor_max, unidad)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Parametro p WHERE p.clave = v.clave);
GO

/* ---------- Precio prorrateado de una presentacion ---------- */
CREATE OR ALTER FUNCTION dbo.fn_PrecioPresentacion(@precio_ref DECIMAL(12,2), @factor_ref INT, @factor INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    IF @precio_ref IS NULL RETURN 0;
    IF @factor_ref IS NULL OR @factor_ref <= 0 OR @factor IS NULL OR @factor <= 0
        RETURN @precio_ref;

    DECLARE @paso DECIMAL(18,4) = dbo.fn_ParametroDec(N'REDONDEO_PRECIO_FRACCION', 0.10);
    IF @paso IS NULL OR @paso <= 0 SET @paso = CAST(0.10 AS DECIMAL(18,4));

    -- Aritmetica DECIMAL (nunca FLOAT): prorrateo exacto y redondeo al paso.
    DECLARE @exacto DECIMAL(18,6) = CAST(@precio_ref AS DECIMAL(18,6)) * CAST(@factor AS DECIMAL(18,6))
                                 / CAST(@factor_ref AS DECIMAL(18,6));
    DECLARE @redondeado DECIMAL(18,6) = ROUND(@exacto / @paso, 0) * @paso;
    IF @redondeado < @paso SET @redondeado = @paso;   -- minimo un paso
    RETURN CAST(@redondeado AS DECIMAL(12,2));
END;
GO

/* ---------- Recalcular precios del producto (interno) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_RecalcularPrecios @id_producto INT
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @precio_ref DECIMAL(12,2) = (SELECT precio_venta FROM dbo.Producto WHERE id_producto = @id_producto);
    DECLARE @factor_ref INT = (SELECT MAX(factor) FROM dbo.PresentacionProducto WHERE id_producto = @id_producto);
    IF @precio_ref IS NULL OR @factor_ref IS NULL RETURN;

    DECLARE @id_ref INT = (SELECT TOP 1 id_presentacion FROM dbo.PresentacionProducto
                           WHERE id_producto = @id_producto AND factor = @factor_ref ORDER BY id_presentacion);

    -- Las demas presentaciones se prorratean desde la referencia.
    UPDATE dbo.PresentacionProducto
       SET precio_venta = dbo.fn_PrecioPresentacion(@precio_ref, @factor_ref, factor)
     WHERE id_producto = @id_producto AND id_presentacion <> @id_ref;

    -- La referencia conserva exactamente Producto.precio_venta (sin redondeo).
    UPDATE dbo.PresentacionProducto SET precio_venta = @precio_ref WHERE id_presentacion = @id_ref;
END;
GO

/* ---------- Asegurar la presentacion base (backfill idempotente) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_AsegurarBase @id_producto INT = NULL
AS BEGIN
    SET NOCOUNT ON;
    INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta, estado)
    SELECT p.id_producto,
           CASE WHEN p.es_fraccionable = 1 AND p.unidad_base IS NOT NULL THEN p.unidad_base ELSE N'Unidad' END,
           1, p.precio_venta, N'Habilitada'
    FROM dbo.Producto p
    WHERE (@id_producto IS NULL OR p.id_producto = @id_producto)
      AND p.precio_venta > 0
      AND NOT EXISTS (SELECT 1 FROM dbo.PresentacionProducto pp WHERE pp.id_producto = p.id_producto AND pp.factor = 1)
      AND NOT EXISTS (SELECT 1 FROM dbo.PresentacionProducto pp2 WHERE pp2.id_producto = p.id_producto
                      AND pp2.nombre = CASE WHEN p.es_fraccionable = 1 AND p.unidad_base IS NOT NULL THEN p.unidad_base ELSE N'Unidad' END);
END;
GO

/* ---------- Listar presentaciones (nombre propio del modulo Catalogo:
   usp_Presentacion_Listar ya la define el modulo Ventas en la migracion 036) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_PresentacionCatalogo_Listar
    @id_producto INT, @solo_habilitadas BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto)
        THROW 50001, N'El producto no existe.', 1;

    DECLARE @factor_ref INT = (SELECT MAX(factor) FROM dbo.PresentacionProducto WHERE id_producto = @id_producto);
    SELECT id_presentacion, nombre, factor, precio_venta, estado,
           CAST(CASE WHEN factor = @factor_ref THEN 1 ELSE 0 END AS BIT) AS es_referencia
    FROM dbo.PresentacionProducto
    WHERE id_producto = @id_producto AND (@solo_habilitadas = 0 OR estado = N'Habilitada')
    ORDER BY factor;
END;
GO

/* ---------- Registrar presentacion ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_Registrar
    @id_producto INT, @nombre NVARCHAR(60), @factor INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    DECLARE @es_frac BIT = (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @id_producto);
    IF @es_frac IS NULL THROW 50001, N'El producto no existe.', 1;

    SET @nombre = LTRIM(RTRIM(@nombre));
    IF @nombre IS NULL OR @nombre = N'' THROW 50001, N'El nombre de la presentación es obligatorio.', 1;
    IF @es_frac = 0 THROW 50001, N'Este producto no es fraccionable: solo admite su presentación base.', 1;
    IF @factor IS NULL OR @factor < 2 THROW 50001, N'El factor de una presentación adicional debe ser al menos 2.', 1;
    IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND nombre = @nombre)
        THROW 50001, N'Ya existe una presentación con ese nombre para el producto.', 1;
    IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND factor = @factor)
        THROW 50001, N'Ya existe una presentación con ese factor para el producto.', 1;

    BEGIN TRAN;
        INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta, estado)
        VALUES (@id_producto, @nombre, @factor, 1, N'Habilitada');
        DECLARE @id INT = SCOPE_IDENTITY();
        EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @id_producto;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Presentación registrada', @id;
    COMMIT;
END;
GO

/* ---------- Modificar presentacion ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_Modificar
    @id_presentacion INT, @nombre NVARCHAR(60), @factor INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    DECLARE @id_producto INT = (SELECT id_producto FROM dbo.PresentacionProducto WHERE id_presentacion = @id_presentacion);
    IF @id_producto IS NULL THROW 50001, N'La presentación no existe.', 1;
    DECLARE @factor_actual INT = (SELECT factor FROM dbo.PresentacionProducto WHERE id_presentacion = @id_presentacion);

    SET @nombre = LTRIM(RTRIM(@nombre));
    IF @nombre IS NULL OR @nombre = N'' THROW 50001, N'El nombre de la presentación es obligatorio.', 1;
    IF @factor IS NULL OR @factor < 1 THROW 50001, N'El factor debe ser al menos 1.', 1;
    IF @factor_actual = 1 AND @factor <> 1 THROW 50001, N'La presentación base no puede cambiar de factor.', 1;
    IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND nombre = @nombre AND id_presentacion <> @id_presentacion)
        THROW 50001, N'Ya existe una presentación con ese nombre para el producto.', 1;
    IF EXISTS (SELECT 1 FROM dbo.PresentacionProducto WHERE id_producto = @id_producto AND factor = @factor AND id_presentacion <> @id_presentacion)
        THROW 50001, N'Ya existe una presentación con ese factor para el producto.', 1;

    BEGIN TRAN;
        UPDATE dbo.PresentacionProducto SET nombre = @nombre, factor = @factor WHERE id_presentacion = @id_presentacion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La presentación no existe.', 1;
        EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @id_producto;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Presentación modificada', @id_presentacion;
    COMMIT;
END;
GO

/* ---------- Deshabilitar presentacion ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_Deshabilitar @id_presentacion INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    DECLARE @id_producto INT = (SELECT id_producto FROM dbo.PresentacionProducto WHERE id_presentacion = @id_presentacion);
    IF @id_producto IS NULL THROW 50001, N'La presentación no existe.', 1;
    DECLARE @factor INT = (SELECT factor FROM dbo.PresentacionProducto WHERE id_presentacion = @id_presentacion);
    IF @factor = 1 THROW 50001, N'La presentación base no se puede deshabilitar.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DetalleVenta dv JOIN dbo.Venta v ON v.id_venta = dv.id_venta
               WHERE dv.id_presentacion = @id_presentacion AND v.estado = N'Pendiente')
        THROW 50001, N'No se puede deshabilitar la presentación: tiene ventas pendientes.', 1;

    BEGIN TRAN;
        UPDATE dbo.PresentacionProducto SET estado = N'Deshabilitada' WHERE id_presentacion = @id_presentacion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La presentación no existe.', 1;
        EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @id_producto;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Presentación deshabilitada', @id_presentacion;
    COMMIT;
END;
GO

/* ---------- Habilitar presentacion ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Presentacion_Habilitar @id_presentacion INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar productos.', 1;

    DECLARE @id_producto INT = (SELECT id_producto FROM dbo.PresentacionProducto WHERE id_presentacion = @id_presentacion);
    IF @id_producto IS NULL THROW 50001, N'La presentación no existe.', 1;

    BEGIN TRAN;
        UPDATE dbo.PresentacionProducto SET estado = N'Habilitada' WHERE id_presentacion = @id_presentacion;
        IF @@ROWCOUNT = 0 THROW 50001, N'La presentación no existe.', 1;
        EXEC dbo.usp_Presentacion_RecalcularPrecios @id_producto = @id_producto;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Presentación habilitada', @id_presentacion;
    COMMIT;
END;
GO

/* ---------- CU-07: Alta de producto (misma firma; crea la base en la misma transaccion) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Registrar
    @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2),
    @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT, @precio_minimo_venta DECIMAL(12,2) = NULL,
    @es_fraccionable BIT = 0, @unidad_base NVARCHAR(30) = NULL, @tipo_dispensacion NVARCHAR(20) = N'OTC',
    @principio_activo NVARCHAR(120) = NULL, @concentracion NVARCHAR(60) = NULL, @forma_farmaceutica NVARCHAR(60) = NULL,
    @laboratorio NVARCHAR(100) = NULL, @registro_sanitario NVARCHAR(40) = NULL, @cadena_frio BIT = 0, @es_medicamento BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF @precio_minimo_venta IS NOT NULL AND @precio_minimo_venta > @precio_venta THROW 50001, N'El precio mínimo de venta no puede ser mayor que el precio de venta.', 1;
    IF @precio_minimo_venta IS NOT NULL AND @precio_minimo_venta < COALESCE(@precio_costo, 0) THROW 50001, N'El precio mínimo de venta no puede ser menor que el costo real del producto.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada') THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion) THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;

    SET @unidad_base = NULLIF(LTRIM(RTRIM(@unidad_base)), N'');
    SET @principio_activo = NULLIF(LTRIM(RTRIM(@principio_activo)), N'');
    SET @concentracion = NULLIF(LTRIM(RTRIM(@concentracion)), N'');
    SET @forma_farmaceutica = NULLIF(LTRIM(RTRIM(@forma_farmaceutica)), N'');
    SET @laboratorio = NULLIF(LTRIM(RTRIM(@laboratorio)), N'');
    SET @registro_sanitario = NULLIF(LTRIM(RTRIM(@registro_sanitario)), N'');

    SET @tipo_dispensacion = COALESCE(NULLIF(LTRIM(RTRIM(@tipo_dispensacion)), N''), N'OTC');
    SET @es_fraccionable = COALESCE(@es_fraccionable, 0);
    SET @cadena_frio = COALESCE(@cadena_frio, 0);
    SET @es_medicamento = COALESCE(@es_medicamento, 1);

    IF @tipo_dispensacion NOT IN (N'OTC', N'RecetaSimple', N'Psicotropico', N'Estupefaciente')
        THROW 50001, N'El tipo de dispensación debe ser OTC, RecetaSimple, Psicotropico o Estupefaciente.', 1;
    IF @es_fraccionable = 1 AND @unidad_base IS NULL
        THROW 50001, N'Un producto fraccionable requiere unidad base.', 1;
    IF @es_fraccionable = 0 SET @unidad_base = NULL;
    IF @es_medicamento = 0 AND @tipo_dispensacion <> N'OTC'
        THROW 50001, N'Un producto no medicamento solo admite dispensación OTC.', 1;

    BEGIN TRAN;
        INSERT dbo.Producto(nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, id_categoria, precio_minimo_venta,
            es_fraccionable, unidad_base, tipo_dispensacion, principio_activo, concentracion, forma_farmaceutica, laboratorio, registro_sanitario, cadena_frio, es_medicamento)
        VALUES (@nombre, @marca, @presentacion, COALESCE(@precio_costo, 0), @precio_venta, @controla_lote, COALESCE(@stock_minimo, 0), @id_categoria, @precio_minimo_venta,
            @es_fraccionable, @unidad_base, @tipo_dispensacion, @principio_activo, @concentracion, @forma_farmaceutica, @laboratorio, @registro_sanitario, @cadena_frio, @es_medicamento);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta, estado)
        VALUES (@id, CASE WHEN @es_fraccionable = 1 AND @unidad_base IS NOT NULL THEN @unidad_base ELSE N'Unidad' END,
                1, @precio_venta, N'Habilitada');
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto registrado', @id;
    COMMIT;
    SELECT @id AS id_producto;
END;
GO

/* ---------- Backfill: base para los productos existentes ---------- */
EXEC dbo.usp_Presentacion_AsegurarBase @id_producto = NULL;
GO
