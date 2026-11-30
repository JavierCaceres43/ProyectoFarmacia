USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 022: CAT-07 - busqueda mas util.
-- En usp_Producto_Buscar: busca tambien por presentacion e
-- principio activo, ignora acentos (COLLATE Latin1_General_CI_AI,
-- TRV-05) y soporta paginacion con @pagina y @tamanio (TRV-10).
-- Se agrega precio_costo visible solo con PRODUCTOS_GESTIONAR.
-- Los nuevos parametros (@pagina, @tamanio) son opcionales al final;
-- la firma de los existentes no cambia.
--
-- En usp_Producto_ObtenerPorCodigo: devuelve ademas stock_disponible
-- y proximo_vencimiento para que el punto de venta no haga una segunda
-- consulta.
-- Las firmas de ambos procedimientos no cambian en los parametros
-- existentes.
-- ============================================================

/* ---------- Buscar ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Buscar
    @texto NVARCHAR(150) = NULL, @id_categoria INT = NULL, @solo_habilitados BIT = 1,
    @id_usuario_consulta INT, @pagina INT = 1, @tamanio INT = 50
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar productos.', 1;

    DECLARE @p INT = CASE WHEN @pagina IS NULL OR @pagina < 1 THEN 1 ELSE @pagina END;
    DECLARE @t INT = CASE WHEN @tamanio IS NULL OR @tamanio < 1 THEN 50 ELSE @tamanio END;
    DECLARE @puede_ver_costos BIT = dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_GESTIONAR');

    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre AS categoria, p.precio_venta, p.stock_minimo, p.estado,
           COALESCE((SELECT SUM(l.cantidad - l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
                      AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0) AS stock_disponible,
           COALESCE((SELECT SUM(l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto),0) AS stock_reservado,
           p.id_categoria, p.tipo_dispensacion, p.principio_activo, p.concentracion, p.forma_farmaceutica, p.es_fraccionable, p.cadena_frio, p.es_medicamento,
           CASE WHEN @puede_ver_costos = 1 THEN p.precio_costo ELSE NULL END AS precio_costo
    FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
    WHERE (@solo_habilitados = 0 OR p.estado = N'Habilitado')
      AND (@id_categoria IS NULL OR p.id_categoria = @id_categoria)
      AND (@texto IS NULL OR p.nombre COLLATE Latin1_General_CI_AI LIKE N'%' + @texto + N'%' COLLATE Latin1_General_CI_AI
           OR p.marca COLLATE Latin1_General_CI_AI LIKE N'%' + @texto + N'%' COLLATE Latin1_General_CI_AI
           OR p.presentacion COLLATE Latin1_General_CI_AI LIKE N'%' + @texto + N'%' COLLATE Latin1_General_CI_AI
           OR p.principio_activo COLLATE Latin1_General_CI_AI LIKE N'%' + @texto + N'%' COLLATE Latin1_General_CI_AI
           OR EXISTS (SELECT 1 FROM dbo.CodigoProducto cp WHERE cp.id_producto = p.id_producto AND cp.codigo = @texto AND cp.activo = 1))
    ORDER BY p.nombre
    OFFSET (@p - 1) * @t ROWS
    FETCH NEXT @t ROWS ONLY;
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
            AND l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) AS proximo_vencimiento
    FROM dbo.CodigoProducto cp JOIN dbo.Producto p ON p.id_producto = cp.id_producto WHERE cp.codigo = @codigo AND cp.activo = 1;
END;
GO
