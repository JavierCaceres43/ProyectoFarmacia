USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-07 - Validacion de formato (NIT del proveedor y documento del cliente)
   - Rechazo de nombre vacio o solo espacios con NULLIF + THROW 50001.
   - Nuevo: validar longitud y caracteres del NIT (proveedor) y del
     documento (cliente). El formato exacto lo define el contador.
   No cambia firmas existentes (AGENTS.md regla 2).
   ===================================================================== */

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
    IF LEN(@nit) > 20 THROW 50001, N'El NIT del proveedor no puede superar los 20 caracteres.', 1;
    IF @nit LIKE N'%[^0-9A-Za-z-]%' THROW 50001, N'El NIT del proveedor solo admite letras, numeros y guiones.', 1;
    IF @dias_credito IS NOT NULL AND @dias_credito < 0
        THROW 50001, N'Los días de crédito no pueden ser negativos.', 1;

    SET @contacto = NULLIF(LTRIM(RTRIM(@contacto)), N'');
    SET @telefono = NULLIF(LTRIM(RTRIM(@telefono)), N'');
    SET @correo = NULLIF(LTRIM(RTRIM(@correo)), N'');
    SET @direccion = NULLIF(LTRIM(RTRIM(@direccion)), N'');
    IF @correo IS NOT NULL
       AND (CHARINDEX(N' ', @correo) > 0 OR CHARINDEX(N'@', @correo) = 0 OR CHARINDEX(N'.', @correo, CHARINDEX(N'@', @correo)) = 0)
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
    IF LEN(@nit) > 20 THROW 50001, N'El NIT del proveedor no puede superar los 20 caracteres.', 1;
    IF @nit LIKE N'%[^0-9A-Za-z-]%' THROW 50001, N'El NIT del proveedor solo admite letras, numeros y guiones.', 1;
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
       AND (CHARINDEX(N' ', @correo_nuevo) > 0 OR CHARINDEX(N'@', @correo_nuevo) = 0 OR CHARINDEX(N'.', @correo_nuevo, CHARINDEX(N'@', @correo_nuevo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    DECLARE @cambio_contacto BIT = 0;
    IF (ISNULL(@contacto_nuevo, N'') <> ISNULL(@contacto_anterior, N'')
        OR ISNULL(@telefono_nuevo, N'') <> ISNULL(@telefono_anterior, N'')
        OR ISNULL(@correo_nuevo, N'') <> ISNULL(@correo_anterior, N'')
        OR ISNULL(@direccion_nueva, N'') <> ISNULL(@direccion_anterior, N'')
        OR ISNULL(@dias_nuevo, -999999) <> ISNULL(@dias_anterior, -999999))
        SET @cambio_contacto = 1;

    DECLARE @referencia NVARCHAR(200);
    SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': ', @nombre_anterior, N' -> ', @nombre, N', NIT ', @nit_anterior, N' -> ', @nit), 200);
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

    -- PRC-07: validar formato del documento cuando existe (longitud y caracteres).
    IF @documento IS NOT NULL
    BEGIN
        IF LEN(@documento) > 20 THROW 50001, N'El documento del cliente no puede superar los 20 caracteres.', 1;
        IF @documento LIKE N'%[^0-9A-Za-z-]%' THROW 50001, N'El documento del cliente solo admite letras, numeros y guiones.', 1;
    END

    -- PRC-01: solo con CLIENTES_LIMITE_CREDITO se valida y aplica el limite.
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
       AND (CHARINDEX(N' ', @correo) > 0 OR CHARINDEX(N'@', @correo) = 0 OR CHARINDEX(N'.', @correo, CHARINDEX(N'@', @correo)) = 0)
        THROW 50001, N'El correo electrónico no tiene un formato válido.', 1;

    -- PRC-04: solo se controla duplicado cuando hay documento; la
    -- identidad es documento + tipo + complemento.
    IF @documento IS NOT NULL
       AND EXISTS (SELECT 1 FROM dbo.Cliente
                   WHERE documento = @documento
                     AND ISNULL(tipo_documento, N'') = ISNULL(@tipo_documento, N'')
                     AND ISNULL(complemento, N'') = ISNULL(@complemento, N''))
        THROW 50001, N'Ya existe un cliente con ese documento, tipo y complemento.', 1;

    DECLARE @id_cliente INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Cliente (nombre, documento, limite_credito, tipo_documento, complemento,
                            razon_social, telefono, direccion, correo, dias_credito)
        VALUES (@nombre, @documento, COALESCE(@limite_credito, 0), @tipo_documento, @complemento,
                @razon_social, @telefono, @direccion, @correo, @dias_credito);
        SET @id_cliente = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre,
                                      N' (doc ', COALESCE(@documento, N'(sin documento)'),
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

    -- PRC-07: validar formato del documento cuando existe (longitud y caracteres).
    IF @documento IS NOT NULL
    BEGIN
        IF LEN(@documento) > 20 THROW 50001, N'El documento del cliente no puede superar los 20 caracteres.', 1;
        IF @documento LIKE N'%[^0-9A-Za-z-]%' THROW 50001, N'El documento del cliente solo admite letras, numeros y guiones.', 1;
    END

    -- PRC-01: solo con CLIENTES_LIMITE_CREDITO se valida y aplica el limite.
    DECLARE @puede_limite BIT =
        CASE WHEN dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_LIMITE_CREDITO') = 1 THEN 1 ELSE 0 END;
    IF @puede_limite = 1 AND COALESCE(@limite_credito, 0) < 0
        THROW 50001, N'El límite de crédito no puede ser negativo.', 1;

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

    -- PRC-04: duplicado solo si hay documento; identidad documento+tipo+complemento.
    IF @documento IS NOT NULL
       AND EXISTS (SELECT 1 FROM dbo.Cliente
                   WHERE documento = @documento
                     AND ISNULL(tipo_documento, N'') = ISNULL(@tipo_nuevo, N'')
                     AND ISNULL(complemento, N'') = ISNULL(@complemento_nuevo, N'')
                     AND id_cliente <> @id_cliente)
        THROW 50001, N'Ya existe un cliente con ese documento, tipo y complemento.', 1;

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
                                  N' -> ', @nombre,
                                  N', doc ', COALESCE(@documento_anterior, N'(sin documento)'),
                                  N' -> ', COALESCE(@documento, N'(sin documento)')), 200);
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
