USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-01 - Separar "fijar limite de credito" de "vender a credito"
   usp_Cliente_Registrar / usp_Cliente_Modificar solo cambian
   limite_credito si el actor tiene CLIENTES_LIMITE_CREDITO.
   - Registrar sin permiso: el limite queda en 0.
   - Modificar sin permiso: se conserva el limite anterior.
   El cambio de limite queda en el historial con valor anterior y nuevo.
   Misma firma: los parametros nuevos siguen al final (AGENTS.md regla 2).
   ===================================================================== */

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Registrar
    @nombre NVARCHAR(120),
    @documento NVARCHAR(20),
    @limite_credito DECIMAL(12,2) = 0,
    @id_usuario INT,
    @tipo_documento NVARCHAR(12) = NULL,
    @complemento NVARCHAR(5) = NULL,
    @razon_social NVARCHAR(150) = NULL,
    @telefono NVARCHAR(30) = NULL,
    @direccion NVARCHAR(200) = NULL,
    @correo NVARCHAR(100) = NULL,
    @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar clientes.', 1;

    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    SET @documento = NULLIF(LTRIM(RTRIM(@documento)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre del cliente no puede estar vacío.', 1;
    IF @documento IS NULL THROW 50001, N'El documento del cliente no puede estar vacío.', 1;

    -- PRC-01: sin CLIENTES_LIMITE_CREDITO el alta siempre queda con limite 0.
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_LIMITE_CREDITO') = 1
    BEGIN
        IF COALESCE(@limite_credito, 0) < 0
            THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    END
    ELSE
        SET @limite_credito = 0;

    IF @dias_credito IS NOT NULL AND @dias_credito < 0
        THROW 50001, N'Los días de crédito no pueden ser negativos.', 1;

    SET @tipo_documento = NULLIF(UPPER(LTRIM(RTRIM(@tipo_documento))), N'');
    IF @tipo_documento IS NOT NULL
       AND @tipo_documento NOT IN (N'CI', N'NIT', N'CEX', N'PAS', N'OTRO')
        THROW 50001, N'El tipo de documento debe ser CI, NIT, CEX, PAS u OTRO.', 1;

    SET @complemento = NULLIF(LTRIM(RTRIM(@complemento)), N'');
    SET @razon_social = NULLIF(LTRIM(RTRIM(@razon_social)), N'');
    SET @telefono = NULLIF(LTRIM(RTRIM(@telefono)), N'');
    SET @direccion = NULLIF(LTRIM(RTRIM(@direccion)), N'');
    SET @correo = NULLIF(LTRIM(RTRIM(@correo)), N'');

    IF @correo IS NOT NULL
       AND (CHARINDEX(N' ', @correo) > 0
            OR CHARINDEX(N'@', @correo) = 0
            OR CHARINDEX(N'.', @correo, CHARINDEX(N'@', @correo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento)
        THROW 50001, N'Ya existe un cliente con ese documento.', 1;

    DECLARE @id_cliente INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Cliente (nombre, documento, limite_credito, tipo_documento, complemento,
                            razon_social, telefono, direccion, correo, dias_credito)
        VALUES (@nombre, @documento, COALESCE(@limite_credito, 0), @tipo_documento, @complemento,
                @razon_social, @telefono, @direccion, @correo, @dias_credito);
        SET @id_cliente = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre,
                                      N' (doc ', @documento,
                                      N', límite ', COALESCE(@limite_credito, 0), N')'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente registrado', @referencia;
    COMMIT;
    SELECT @id_cliente AS id_cliente;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Modificar
    @id_cliente INT,
    @nombre NVARCHAR(120),
    @documento NVARCHAR(20),
    @limite_credito DECIMAL(12,2),
    @id_usuario INT,
    @tipo_documento NVARCHAR(12) = NULL,
    @complemento NVARCHAR(5) = NULL,
    @razon_social NVARCHAR(150) = NULL,
    @telefono NVARCHAR(30) = NULL,
    @direccion NVARCHAR(200) = NULL,
    @correo NVARCHAR(100) = NULL,
    @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar clientes.', 1;

    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    SET @documento = NULLIF(LTRIM(RTRIM(@documento)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre del cliente no puede estar vacío.', 1;
    IF @documento IS NULL THROW 50001, N'El documento del cliente no puede estar vacío.', 1;

    -- PRC-01: solo con CLIENTES_LIMITE_CREDITO se valida y aplica el limite.
    DECLARE @puede_limite BIT =
        CASE WHEN dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_LIMITE_CREDITO') = 1 THEN 1 ELSE 0 END;
    IF @puede_limite = 1 AND COALESCE(@limite_credito, 0) < 0
        THROW 50001, N'El límite de crédito no puede ser negativo.', 1;

    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento AND id_cliente <> @id_cliente)
        THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    IF @dias_credito IS NOT NULL AND @dias_credito < 0
        THROW 50001, N'Los días de crédito no pueden ser negativos.', 1;

    -- Validacion del tipo de documento (no altera la semantica NULL/'')
    DECLARE @tipo_val NVARCHAR(12) = NULLIF(UPPER(LTRIM(RTRIM(@tipo_documento))), N'');
    IF @tipo_val IS NOT NULL
       AND @tipo_val NOT IN (N'CI', N'NIT', N'CEX', N'PAS', N'OTRO')
        THROW 50001, N'El tipo de documento debe ser CI, NIT, CEX, PAS u OTRO.', 1;

    DECLARE @nombre_anterior NVARCHAR(120), @documento_anterior NVARCHAR(20);
    DECLARE @limite_anterior DECIMAL(12,2);
    DECLARE @tipo_anterior NVARCHAR(12), @complemento_anterior NVARCHAR(5);
    DECLARE @razon_anterior NVARCHAR(150), @telefono_anterior NVARCHAR(30);
    DECLARE @direccion_anterior NVARCHAR(200), @correo_anterior NVARCHAR(100);
    DECLARE @dias_anterior INT;

    IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente)
        THROW 50001, N'El cliente no existe.', 1;

    SELECT @nombre_anterior = nombre, @documento_anterior = documento,
           @limite_anterior = limite_credito, @tipo_anterior = tipo_documento,
           @complemento_anterior = complemento, @razon_anterior = razon_social,
           @telefono_anterior = telefono, @direccion_anterior = direccion,
           @correo_anterior = correo, @dias_anterior = dias_credito
    FROM dbo.Cliente WHERE id_cliente = @id_cliente;

    -- Sin permiso se conserva el limite anterior, sin importar lo que llegue.
    IF @puede_limite = 0 SET @limite_credito = @limite_anterior;

    -- NULL = conservar; '' = borrar (NULL)
    DECLARE @tipo_nuevo NVARCHAR(12), @complemento_nuevo NVARCHAR(5);
    DECLARE @razon_nueva NVARCHAR(150), @telefono_nuevo NVARCHAR(30);
    DECLARE @direccion_nueva NVARCHAR(200), @correo_nuevo NVARCHAR(100);
    DECLARE @dias_nuevo INT;

    IF @tipo_documento IS NULL SET @tipo_nuevo = @tipo_anterior
    ELSE SET @tipo_nuevo = NULLIF(UPPER(LTRIM(RTRIM(@tipo_documento))), N'');

    IF @complemento IS NULL SET @complemento_nuevo = @complemento_anterior
    ELSE SET @complemento_nuevo = NULLIF(LTRIM(RTRIM(@complemento)), N'');

    IF @razon_social IS NULL SET @razon_nueva = @razon_anterior
    ELSE SET @razon_nueva = NULLIF(LTRIM(RTRIM(@razon_social)), N'');

    IF @telefono IS NULL SET @telefono_nuevo = @telefono_anterior
    ELSE SET @telefono_nuevo = NULLIF(LTRIM(RTRIM(@telefono)), N'');

    IF @direccion IS NULL SET @direccion_nueva = @direccion_anterior
    ELSE SET @direccion_nueva = NULLIF(LTRIM(RTRIM(@direccion)), N'');

    IF @correo IS NULL SET @correo_nuevo = @correo_anterior
    ELSE SET @correo_nuevo = NULLIF(LTRIM(RTRIM(@correo)), N'');

    IF @dias_credito IS NULL SET @dias_nuevo = @dias_anterior
    ELSE SET @dias_nuevo = @dias_credito;

    IF @correo_nuevo IS NOT NULL
       AND (CHARINDEX(N' ', @correo_nuevo) > 0
            OR CHARINDEX(N'@', @correo_nuevo) = 0
            OR CHARINDEX(N'.', @correo_nuevo, CHARINDEX(N'@', @correo_nuevo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    DECLARE @cambio_contacto BIT = 0;
    IF (ISNULL(@tipo_nuevo, N'') <> ISNULL(@tipo_anterior, N'')
        OR ISNULL(@complemento_nuevo, N'') <> ISNULL(@complemento_anterior, N'')
        OR ISNULL(@razon_nueva, N'') <> ISNULL(@razon_anterior, N'')
        OR ISNULL(@telefono_nuevo, N'') <> ISNULL(@telefono_anterior, N'')
        OR ISNULL(@direccion_nueva, N'') <> ISNULL(@direccion_anterior, N'')
        OR ISNULL(@correo_nuevo, N'') <> ISNULL(@correo_anterior, N'')
        OR ISNULL(@dias_nuevo, -999999) <> ISNULL(@dias_anterior, -999999))
        SET @cambio_contacto = 1;

    DECLARE @referencia NVARCHAR(200);
    SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre_anterior,
                                  N' -> ', @nombre, N', doc ', @documento_anterior,
                                  N' -> ', @documento), 200);
    IF COALESCE(@limite_credito, 0) <> ISNULL(@limite_anterior, 0)
        SET @referencia = LEFT(CONCAT(@referencia, N', límite ', @limite_anterior,
                                      N' -> ', COALESCE(@limite_credito, 0)), 200);
    IF @cambio_contacto = 1
        SET @referencia = LEFT(CONCAT(@referencia, N', datos de contacto actualizados'), 200);

    BEGIN TRAN;
        UPDATE dbo.Cliente
        SET nombre = @nombre, documento = @documento,
            limite_credito = COALESCE(@limite_credito, 0),
            tipo_documento = @tipo_nuevo, complemento = @complemento_nuevo,
            razon_social = @razon_nueva, telefono = @telefono_nuevo,
            direccion = @direccion_nueva, correo = @correo_nuevo,
            dias_credito = @dias_nuevo
        WHERE id_cliente = @id_cliente;
        IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente modificado', @referencia;
    COMMIT;
END;
GO

/* ---------------------------------------------------------------------
   Matriz de permisos: CLIENTES_LIMITE_CREDITO solo para Administradora.
   Se asegura en cada instalacion/migracion (idempotente).
   --------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CLIENTES_LIMITE_CREDITO')
    INSERT dbo.Permiso(nombre) VALUES (N'CLIENTES_LIMITE_CREDITO');
GO
INSERT dbo.RolPermiso(id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso
FROM dbo.Rol r
JOIN dbo.Permiso p ON p.nombre = N'CLIENTES_LIMITE_CREDITO'
WHERE r.nombre = N'Administradora'
  AND NOT EXISTS (SELECT 1 FROM dbo.RolPermiso rp
                  WHERE rp.id_rol = r.id_rol AND rp.id_permiso = p.id_permiso);
GO
