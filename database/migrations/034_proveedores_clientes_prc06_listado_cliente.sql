USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-06 - Busqueda y listados (lado cliente)
   usp_Cliente_Listar: agrega paginacion y total de filas, y busca el
   documento de forma parcial e ignorando mayusculas y acentos.
   Los parametros nuevos van al final con valor por defecto para no
   romper la firma existente (AGENTS.md regla 2).
   ===================================================================== */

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
    ORDER BY nombre, id_cliente
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO
