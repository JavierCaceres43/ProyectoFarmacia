USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/*
  Migracion 016 - Proveedores (PRC-09 recortado, solo Proveedor)
  Agrega datos de contacto, plazo de credito, busqueda, paginacion y
  reactivacion a los procedimientos de proveedor. Misma firma base;
  los nuevos parametros son opcionales y van AL FINAL.

  Regla de los opcionales de contacto:
    - NULL  = conservar el valor actual (Modificar) / no informado (Registrar).
    - ''    = borrar (guardar NULL).
  Textos se recortan con LTRIM/RTRIM; cadenas vacias quedan NULL.
*/
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Registrar
    @nombre NVARCHAR(120),
    @nit NVARCHAR(20),
    @id_usuario INT,
    @contacto NVARCHAR(100) = NULL,
    @telefono NVARCHAR(30) = NULL,
    @correo NVARCHAR(100) = NULL,
    @direccion NVARCHAR(200) = NULL,
    @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;

    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    SET @nit = NULLIF(LTRIM(RTRIM(@nit)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre del proveedor no puede estar vacío.', 1;
    IF @nit IS NULL THROW 50001, N'El NIT del proveedor no puede estar vacío.', 1;
    IF @dias_credito IS NOT NULL AND @dias_credito < 0
        THROW 50001, N'Los días de crédito no pueden ser negativos.', 1;

    SET @contacto = NULLIF(LTRIM(RTRIM(@contacto)), N'');
    SET @telefono = NULLIF(LTRIM(RTRIM(@telefono)), N'');
    SET @correo = NULLIF(LTRIM(RTRIM(@correo)), N'');
    SET @direccion = NULLIF(LTRIM(RTRIM(@direccion)), N'');
    IF @correo IS NOT NULL
       AND (CHARINDEX(N' ', @correo) > 0
            OR CHARINDEX(N'@', @correo) = 0
            OR CHARINDEX(N'.', @correo, CHARINDEX(N'@', @correo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit)
        THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;

    DECLARE @id_proveedor INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Proveedor (nombre, nit, contacto, telefono, correo, direccion, dias_credito)
        VALUES (@nombre, @nit, @contacto, @telefono, @correo, @direccion, @dias_credito);
        SET @id_proveedor = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': ', @nombre, N' (NIT ', @nit, N')'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor registrado', @referencia;
    COMMIT;
    SELECT @id_proveedor AS id_proveedor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Modificar
    @id_proveedor INT,
    @nombre NVARCHAR(120),
    @nit NVARCHAR(20),
    @id_usuario INT,
    @contacto NVARCHAR(100) = NULL,
    @telefono NVARCHAR(30) = NULL,
    @correo NVARCHAR(100) = NULL,
    @direccion NVARCHAR(200) = NULL,
    @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;

    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    SET @nit = NULLIF(LTRIM(RTRIM(@nit)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre del proveedor no puede estar vacío.', 1;
    IF @nit IS NULL THROW 50001, N'El NIT del proveedor no puede estar vacío.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit AND id_proveedor <> @id_proveedor)
        THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    IF @dias_credito IS NOT NULL AND @dias_credito < 0
        THROW 50001, N'Los días de crédito no pueden ser negativos.', 1;

    DECLARE @nombre_anterior NVARCHAR(120), @nit_anterior NVARCHAR(20);
    DECLARE @contacto_anterior NVARCHAR(100), @telefono_anterior NVARCHAR(30);
    DECLARE @correo_anterior NVARCHAR(100), @direccion_anterior NVARCHAR(200);
    DECLARE @dias_anterior INT;

    SELECT @nombre_anterior = nombre, @nit_anterior = nit,
           @contacto_anterior = contacto, @telefono_anterior = telefono,
           @correo_anterior = correo, @direccion_anterior = direccion,
           @dias_anterior = dias_credito
    FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor;

    IF @nombre_anterior IS NULL THROW 50001, N'El proveedor no existe.', 1;

    -- NULL = conservar; '' = borrar (NULL)
    DECLARE @contacto_nuevo NVARCHAR(100), @telefono_nuevo NVARCHAR(30);
    DECLARE @correo_nuevo NVARCHAR(100), @direccion_nueva NVARCHAR(200);
    DECLARE @dias_nuevo INT;

    IF @contacto IS NULL SET @contacto_nuevo = @contacto_anterior
    ELSE SET @contacto_nuevo = NULLIF(LTRIM(RTRIM(@contacto)), N'');

    IF @telefono IS NULL SET @telefono_nuevo = @telefono_anterior
    ELSE SET @telefono_nuevo = NULLIF(LTRIM(RTRIM(@telefono)), N'');

    IF @correo IS NULL SET @correo_nuevo = @correo_anterior
    ELSE SET @correo_nuevo = NULLIF(LTRIM(RTRIM(@correo)), N'');

    IF @direccion IS NULL SET @direccion_nueva = @direccion_anterior
    ELSE SET @direccion_nueva = NULLIF(LTRIM(RTRIM(@direccion)), N'');

    IF @dias_credito IS NULL SET @dias_nuevo = @dias_anterior
    ELSE SET @dias_nuevo = @dias_credito;

    IF @correo_nuevo IS NOT NULL
       AND (CHARINDEX(N' ', @correo_nuevo) > 0
            OR CHARINDEX(N'@', @correo_nuevo) = 0
            OR CHARINDEX(N'.', @correo_nuevo, CHARINDEX(N'@', @correo_nuevo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    DECLARE @cambio_contacto BIT = 0;
    IF (ISNULL(@contacto_nuevo, N'') <> ISNULL(@contacto_anterior, N'')
        OR ISNULL(@telefono_nuevo, N'') <> ISNULL(@telefono_anterior, N'')
        OR ISNULL(@correo_nuevo, N'') <> ISNULL(@correo_anterior, N'')
        OR ISNULL(@direccion_nueva, N'') <> ISNULL(@direccion_anterior, N'')
        OR ISNULL(@dias_nuevo, -999999) <> ISNULL(@dias_anterior, -999999))
        SET @cambio_contacto = 1;

    DECLARE @referencia NVARCHAR(200);
    SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': ',
        @nombre_anterior, N' -> ', @nombre, N', NIT ', @nit_anterior, N' -> ', @nit), 200);
    IF @cambio_contacto = 1
        SET @referencia = LEFT(@referencia + N', datos de contacto actualizados', 200);

    BEGIN TRAN;
        UPDATE dbo.Proveedor
        SET nombre = @nombre, nit = @nit,
            contacto = @contacto_nuevo, telefono = @telefono_nuevo,
            correo = @correo_nuevo, direccion = @direccion_nueva,
            dias_credito = @dias_nuevo
        WHERE id_proveedor = @id_proveedor;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor modificado', @referencia;
    COMMIT;
END;
GO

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
    ORDER BY p.nombre, p.id_proveedor
    OFFSET @offset ROWS FETCH NEXT @tamano ROWS ONLY;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Habilitar
    @id_proveedor INT,
    @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Proveedor SET estado = N'Habilitado' WHERE id_proveedor = @id_proveedor;
        IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': habilitado'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor habilitado', @referencia;
    COMMIT;
END;
GO
