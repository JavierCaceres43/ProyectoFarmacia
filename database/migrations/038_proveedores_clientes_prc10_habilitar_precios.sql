USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-10 - Reactivar clientes y precios por proveedor

   A) usp_Cliente_Habilitar: espejo de usp_Proveedor_Habilitar (016).
      Permiso CLIENTES_GESTIONAR, estado 'Habilitado', 50001 si el
      cliente no existe e historial 'Cliente habilitado'.

   B) Tabla ProductoProveedor(id_producto, id_proveedor, ultimo_costo,
      fecha) con PK (producto, proveedor), FKs a Producto/Proveedor y
      CHECK (ultimo_costo >= 0), para comparar precios entre proveedores.

   C) usp_ProductoProveedor_Registrar: alta o actualizacion del costo.
      Permiso PROVEEDORES_GESTIONAR. Valida producto, proveedor y costo;
      guarda historial 'Precio de proveedor registrado' o
      'Precio de proveedor actualizado'.

   D) usp_ProductoProveedor_Listar: busqueda parcial por producto/marca/
      presentacion, filtro por producto, paginacion con total_filas y
      marca es_mejor (costo minimo del producto entre proveedores).
      Permiso PROVEEDORES_GESTIONAR o COMPRAS_CONSULTAR.

   Todo es idempotente. No cambia firmas existentes.
   ===================================================================== */

/* ---------- A) Habilitar cliente ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Habilitar
    @id_cliente INT,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Cliente SET estado = N'Habilitado' WHERE id_cliente = @id_cliente;
        IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': habilitado'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente habilitado', @referencia;
    COMMIT;
END;
GO

/* ---------- B) Tabla de precios por proveedor ---------- */
IF OBJECT_ID(N'dbo.ProductoProveedor', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ProductoProveedor (
        id_producto  INT           NOT NULL,
        id_proveedor INT           NOT NULL,
        ultimo_costo DECIMAL(12,4) NOT NULL,
        fecha        DATETIME2(0)  NOT NULL CONSTRAINT DF_ProductoProveedor_fecha DEFAULT SYSDATETIME(),
        CONSTRAINT PK_ProductoProveedor PRIMARY KEY (id_producto, id_proveedor),
        CONSTRAINT FK_ProductoProveedor_Producto
            FOREIGN KEY (id_producto) REFERENCES dbo.Producto (id_producto),
        CONSTRAINT FK_ProductoProveedor_Proveedor
            FOREIGN KEY (id_proveedor) REFERENCES dbo.Proveedor (id_proveedor),
        CONSTRAINT CK_ProductoProveedor_costo CHECK (ultimo_costo >= 0)
    );
END;
GO

/* ---------- C) Registrar / actualizar precio ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_ProductoProveedor_Registrar
    @id_producto INT,
    @id_proveedor INT,
    @ultimo_costo DECIMAL(12,4),
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar precios de proveedores.', 1;
    IF @ultimo_costo IS NULL OR @ultimo_costo < 0
        THROW 50001, N'El costo debe ser mayor o igual a cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto)
        THROW 50001, N'El producto no existe.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor)
        THROW 50001, N'El proveedor no existe.', 1;

    DECLARE @accion NVARCHAR(100);
    DECLARE @referencia NVARCHAR(200);

    BEGIN TRAN;
        IF EXISTS (SELECT 1 FROM dbo.ProductoProveedor
                   WHERE id_producto = @id_producto AND id_proveedor = @id_proveedor)
        BEGIN
            UPDATE dbo.ProductoProveedor
            SET ultimo_costo = @ultimo_costo, fecha = SYSDATETIME()
            WHERE id_producto = @id_producto AND id_proveedor = @id_proveedor;
            SET @accion = N'Precio de proveedor actualizado';
        END
        ELSE
        BEGIN
            INSERT dbo.ProductoProveedor (id_producto, id_proveedor, ultimo_costo, fecha)
            VALUES (@id_producto, @id_proveedor, @ultimo_costo, SYSDATETIME());
            SET @accion = N'Precio de proveedor registrado';
        END

        SET @referencia = LEFT(CONCAT(N'Producto ', @id_producto,
                                      N', proveedor ', @id_proveedor,
                                      N': costo ', CONVERT(NVARCHAR(30), @ultimo_costo)), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', @accion, @referencia;
    COMMIT;
END;
GO

/* ---------- D) Listar precios por proveedor ---------- */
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
    ORDER BY p.nombre, pp.ultimo_costo, pr.nombre
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO
