USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- =====================================================================
-- Migración 065: PRC-XX - Los deshabilitados aparecen primero
-- Al listar incluyendo deshabilitados (proveedores, clientes y precios
-- por proveedor), las filas deshabilitadas se ordenan al inicio para
-- poder habilitarlas o corregirlas de inmediato.
-- Solo cambia el ORDER BY: mismas firmas y misma lógica.
-- Idempotente: CREATE OR ALTER.
-- =====================================================================

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Listar
    @solo_habilitados BIT = 1,
    @id_usuario_consulta INT,
    @texto NVARCHAR(120) = NULL,
    @pagina INT = 1,
    @tamano INT = 20
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar proveedores.', 1;
    IF @pagina < 1
        THROW 50001, N'La página debe ser mayor o igual a 1.', 1;
    IF @tamano < 1 OR @tamano > 100
        THROW 50001, N'El tamaño de página debe estar entre 1 y 100.', 1;

    DECLARE @offset INT = (@pagina - 1) * @tamano;
    SELECT p.id_proveedor, p.nombre, p.nit, p.estado,
           p.contacto, p.telefono, p.correo, p.direccion, p.dias_credito,
           (COALESCE((SELECT SUM(c.saldo_por_pagar) FROM dbo.Compra c
                      WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada'), 0)
            + COALESCE((SELECT SUM(x.saldo_por_pagar) FROM dbo.CostoAdicional x
                      WHERE x.id_proveedor = p.id_proveedor AND x.cobrado_por = N'Tercero'), 0)) AS saldo_por_pagar,
           COUNT(*) OVER () AS total_filas
    FROM dbo.Proveedor p
    WHERE (@solo_habilitados = 0 OR p.estado = N'Habilitado')
      AND (@texto IS NULL OR LTRIM(RTRIM(@texto)) = N''
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Modern_Spanish_CI_AI, p.nombre COLLATE Modern_Spanish_CI_AI) > 0
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Modern_Spanish_CI_AI, p.nit COLLATE Modern_Spanish_CI_AI) > 0)
    ORDER BY CASE WHEN p.estado = N'Habilitado' THEN 1 ELSE 0 END, p.nombre, p.id_proveedor
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Listar
    @solo_habilitados BIT = 1,
    @texto NVARCHAR(120) = NULL,
    @id_usuario_consulta INT,
    @pagina INT = 1,
    @tamano INT = 20
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0
        THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    IF @pagina < 1
        THROW 50001, N'La página debe ser mayor o igual a 1.', 1;
    IF @tamano < 1 OR @tamano > 100
        THROW 50001, N'El tamaño de página debe estar entre 1 y 100.', 1;

    DECLARE @offset INT = (@pagina - 1) * @tamano;

    SELECT id_cliente, nombre, documento, limite_credito, estado,
           tipo_documento, complemento, razon_social,
           telefono, direccion, correo, dias_credito,
           COUNT(*) OVER () AS total_filas
    FROM dbo.Cliente
    WHERE (@solo_habilitados = 0 OR estado = N'Habilitado')
      AND (@texto IS NULL OR LTRIM(RTRIM(@texto)) = N''
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Modern_Spanish_CI_AI, nombre COLLATE Modern_Spanish_CI_AI) > 0
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Modern_Spanish_CI_AI, documento COLLATE Modern_Spanish_CI_AI) > 0)
    ORDER BY CASE WHEN estado = N'Habilitado' THEN 1 ELSE 0 END, nombre, id_cliente
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ProductoProveedor_Listar
    @texto NVARCHAR(150) = NULL,
    @id_producto INT = NULL,
    @solo_habilitados BIT = 1,
    @id_usuario_consulta INT,
    @pagina INT = 1,
    @tamano INT = 50
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PROVEEDORES_GESTIONAR', N'COMPRAS_CONSULTAR') = 0
        THROW 50003, N'No tiene permiso para consultar precios de proveedores.', 1;
    IF @pagina < 1
        THROW 50001, N'La página debe ser mayor o igual a 1.', 1;
    IF @tamano < 1 OR @tamano > 100
        THROW 50001, N'El tamaño de página debe estar entre 1 y 100.', 1;

    DECLARE @offset INT = (@pagina - 1) * @tamano;

    SELECT pp.id_producto, p.nombre AS producto, p.marca, p.presentacion,
           pp.id_proveedor, pr.nombre AS proveedor,
           pp.ultimo_costo, pp.fecha,
           (SELECT MIN(x.ultimo_costo) FROM dbo.ProductoProveedor x
            WHERE x.id_producto = pp.id_producto) AS mejor_costo,
           CASE WHEN pp.ultimo_costo =
                     (SELECT MIN(x.ultimo_costo) FROM dbo.ProductoProveedor x
                      WHERE x.id_producto = pp.id_producto)
                THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS es_mejor,
           COUNT(*) OVER () AS total_filas
    FROM dbo.ProductoProveedor pp
    JOIN dbo.Producto p ON p.id_producto = pp.id_producto
    JOIN dbo.Proveedor pr ON pr.id_proveedor = pp.id_proveedor
    WHERE (@solo_habilitados = 0 OR p.estado = N'Habilitado')
      AND (@id_producto IS NULL OR pp.id_producto = @id_producto)
      AND (@texto IS NULL OR LTRIM(RTRIM(@texto)) = N''
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Latin1_General_CI_AI,
                        p.nombre COLLATE Latin1_General_CI_AI) > 0
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Latin1_General_CI_AI,
                        p.marca COLLATE Latin1_General_CI_AI) > 0
           OR CHARINDEX(LTRIM(RTRIM(@texto)) COLLATE Latin1_General_CI_AI,
                        p.presentacion COLLATE Latin1_General_CI_AI) > 0)
    ORDER BY CASE WHEN p.estado = N'Habilitado' THEN 1 ELSE 0 END, p.nombre, pp.ultimo_costo, pr.nombre
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO

SELECT N'MIGRACIÓN 065 CARGADA - deshabilitados primero en proveedores y clientes' AS resultado;
GO