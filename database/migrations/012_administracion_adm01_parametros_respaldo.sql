USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* ============================================================
   Migracion 012: ADM-01 / ADM-04 / SEG-02 / SEG-03 / SEG-04
   Metadatos y validacion de parametros, historial atomico y
   respaldos con carpeta controlada, nombre unico y verificacion.
   No cambia firmas ni modifica los scripts de instalacion.
   ============================================================ */

IF COL_LENGTH(N'dbo.Parametro', N'tipo') IS NULL
    ALTER TABLE dbo.Parametro ADD tipo NVARCHAR(10) NULL;
IF COL_LENGTH(N'dbo.Parametro', N'valor_min') IS NULL
    ALTER TABLE dbo.Parametro ADD valor_min DECIMAL(18,4) NULL;
IF COL_LENGTH(N'dbo.Parametro', N'valor_max') IS NULL
    ALTER TABLE dbo.Parametro ADD valor_max DECIMAL(18,4) NULL;
IF COL_LENGTH(N'dbo.Parametro', N'unidad') IS NULL
    ALTER TABLE dbo.Parametro ADD unidad NVARCHAR(30) NULL;
GO

UPDATE p
SET tipo = v.tipo,
    valor_min = v.valor_min,
    valor_max = v.valor_max,
    unidad = v.unidad
FROM dbo.Parametro AS p
INNER JOIN (VALUES
    (N'MAX_INTENTOS_FALLIDOS',       N'INT',   CAST(1 AS DECIMAL(18,4)),    CAST(10 AS DECIMAL(18,4)),   N'intentos'),
    (N'MINUTOS_BLOQUEO',             N'INT',   CAST(1 AS DECIMAL(18,4)),    CAST(1440 AS DECIMAL(18,4)), N'minutos'),
    (N'MINUTOS_INACTIVIDAD',         N'INT',   CAST(1 AS DECIMAL(18,4)),    CAST(480 AS DECIMAL(18,4)),  N'minutos'),
    (N'DIAS_ALERTA_VENCIMIENTO',     N'INT',   CAST(1 AS DECIMAL(18,4)),    CAST(730 AS DECIMAL(18,4)),  N'días'),
    (N'DESCUENTO_MANUAL_MAX_PORC',   N'DEC',   CAST(0 AS DECIMAL(18,4)),    CAST(100 AS DECIMAL(18,4)),  N'%'),
    (N'DESCUENTO_PROMO_MAX_PORC',    N'DEC',   CAST(1 AS DECIMAL(18,4)),    CAST(100 AS DECIMAL(18,4)),  N'%'),
    (N'MINUTOS_RESERVA',             N'INT',   CAST(1 AS DECIMAL(18,4)),    CAST(1440 AS DECIMAL(18,4)), N'minutos'),
    (N'MARGEN_MINIMO_PORC',          N'DEC',   CAST(0 AS DECIMAL(18,4)),    CAST(1000 AS DECIMAL(18,4)), N'%'),
    (N'DIAS_CREDITO_DEFECTO',        N'INT',   CAST(0 AS DECIMAL(18,4)),    CAST(365 AS DECIMAL(18,4)),  N'días')
) AS v(clave, tipo, valor_min, valor_max, unidad)
    ON p.clave = v.clave;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Parametro WHERE clave = N'RUTA_RESPALDOS')
BEGIN
    INSERT dbo.Parametro(clave, valor, descripcion, tipo, valor_min, valor_max, unidad)
    VALUES (
        N'RUTA_RESPALDOS',
        N'C:\FarmaciaMamanRespaldos\',
        N'Carpeta accesible al servicio SQL Server para guardar los respaldos.',
        N'TEXTO', NULL, NULL, NULL
    );
END;
ELSE
BEGIN
    UPDATE dbo.Parametro
    SET tipo = N'TEXTO',
        descripcion = N'Carpeta accesible al servicio SQL Server para guardar los respaldos.',
        valor_min = NULL,
        valor_max = NULL,
        unidad = NULL
    WHERE clave = N'RUTA_RESPALDOS';
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_ParametroDec(@clave NVARCHAR(50), @defecto DECIMAL(18,4))
RETURNS DECIMAL(18,4)
AS
BEGIN
    DECLARE @v NVARCHAR(200) = (SELECT valor FROM dbo.Parametro WHERE clave = @clave);
    RETURN COALESCE(TRY_CAST(@v AS DECIMAL(18,4)), @defecto);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Listar @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PARAMETROS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para ver los parámetros.', 1;

    SELECT clave, valor, descripcion, tipo, valor_min, valor_max, unidad
    FROM dbo.Parametro
    ORDER BY clave;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Modificar
    @clave NVARCHAR(50), @valor NVARCHAR(200), @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario, N'PARAMETROS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para modificar parámetros.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Parametro WHERE clave = @clave)
        THROW 50001, N'El parámetro no existe.', 1;
    IF NULLIF(LTRIM(RTRIM(@valor)), N'') IS NULL
        THROW 50001, N'El valor no puede estar vacío.', 1;

    DECLARE @tipo NVARCHAR(10),
            @valor_min DECIMAL(18,4),
            @valor_max DECIMAL(18,4),
            @numero DECIMAL(38,18),
            @referencia NVARCHAR(200);

    SELECT @tipo = tipo, @valor_min = valor_min, @valor_max = valor_max
    FROM dbo.Parametro
    WHERE clave = @clave;

    IF @tipo = N'INT'
    BEGIN
        SET @numero = TRY_CAST(@valor AS DECIMAL(38,18));
        IF @numero IS NULL OR @numero <> FLOOR(@numero)
            THROW 50001, N'El valor debe ser un número entero.', 1;
    END;
    ELSE IF @tipo = N'DEC'
    BEGIN
        SET @numero = TRY_CAST(@valor AS DECIMAL(38,18));
        IF @numero IS NULL
            THROW 50001, N'El valor debe ser un número decimal.', 1;
    END;
    ELSE IF @tipo <> N'TEXTO'
        THROW 50001, N'El tipo de parámetro no es válido.', 1;

    IF @tipo IN (N'INT', N'DEC')
       AND ((@valor_min IS NOT NULL AND @numero < @valor_min)
            OR (@valor_max IS NOT NULL AND @numero > @valor_max))
        THROW 50001, N'El valor está fuera del rango permitido.', 1;

    IF @tipo = N'TEXTO' AND LEN(@valor) > 200
        THROW 50001, N'El valor no puede superar los 200 caracteres.', 1;

    BEGIN TRAN;
        UPDATE dbo.Parametro SET valor = @valor WHERE clave = @clave;
        IF @@ROWCOUNT = 0
            THROW 50001, N'El parámetro no existe.', 1;
        SET @referencia = LEFT(CONCAT(@clave, N' = ', @valor), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Parámetro modificado', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Rol_Registrar
    @nombre NVARCHAR(50), @id_usuario_admin INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario_admin, N'ROLES_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar roles.', 1;

    DECLARE @nombre_normalizado NVARCHAR(50) = LTRIM(RTRIM(@nombre));
    IF NULLIF(@nombre_normalizado, N'') IS NULL
        THROW 50001, N'El nombre del rol no puede estar vacío.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Rol WHERE nombre = @nombre_normalizado)
        THROW 50001, N'Ya existe un rol con ese nombre.', 1;

    DECLARE @id_rol INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Rol(nombre) VALUES (@nombre_normalizado);
        SET @id_rol = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Rol ', @id_rol, N': ', @nombre_normalizado), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Rol creado', @referencia;
    COMMIT;

    SELECT @id_rol AS id_rol;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Habilitar
    @id_usuario INT, @id_usuario_admin INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;

    BEGIN TRAN;
        UPDATE dbo.Usuario
        SET estado = N'Habilitado', intentos_fallidos = 0, bloqueado_hasta = NULL
        WHERE id_usuario = @id_usuario;
        IF @@ROWCOUNT = 0
            THROW 50001, N'El usuario no existe.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario habilitado', @id_usuario;
    COMMIT;
END;
GO

-- RN: no se puede deshabilitar a la única administradora activa.
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Deshabilitar
    @id_usuario INT, @id_usuario_admin INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF dbo.fn_TienePermiso(@id_usuario, N'USUARIOS_GESTIONAR') = 1
       AND NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.id_usuario <> @id_usuario AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
        THROW 50001, N'No se puede deshabilitar a la única administradora activa.', 1;

    BEGIN TRAN;
        UPDATE dbo.Usuario SET estado = N'Deshabilitado' WHERE id_usuario = @id_usuario;
        IF @@ROWCOUNT = 0
            THROW 50001, N'El usuario no existe.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario deshabilitado', @id_usuario;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Respaldo_ObtenerConfiguracion
    @id_usuario_consulta INT
AS
BEGIN
    SET NOCOUNT ON;

    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'RESPALDO_GENERAR') = 0
        THROW 50003, N'No tiene permiso para consultar la configuración de respaldos.', 1;

    DECLARE @carpeta NVARCHAR(260);
    SELECT @carpeta = valor FROM dbo.Parametro WHERE clave = N'RUTA_RESPALDOS';
    IF NULLIF(LTRIM(RTRIM(@carpeta)), N'') IS NULL
        THROW 50001, N'La carpeta de respaldos no está configurada.', 1;

    SELECT @carpeta AS carpeta;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Respaldo_Generar
    @carpeta NVARCHAR(260), @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;

    IF dbo.fn_TienePermiso(@id_usuario, N'RESPALDO_GENERAR') = 0
        THROW 50003, N'No tiene permiso para generar respaldos.', 1;
    IF NULLIF(LTRIM(RTRIM(@carpeta)), N'') IS NULL
        THROW 50001, N'La carpeta de respaldos no puede estar vacía.', 1;

    DECLARE @carpeta_autorizada NVARCHAR(260),
            @carpeta_normalizada NVARCHAR(400),
            @carpeta_autorizada_normalizada NVARCHAR(400),
            @archivo NVARCHAR(400);

    SELECT @carpeta_autorizada = valor
    FROM dbo.Parametro
    WHERE clave = N'RUTA_RESPALDOS';

    IF NULLIF(LTRIM(RTRIM(@carpeta_autorizada)), N'') IS NULL
        THROW 50001, N'La carpeta de respaldos no está configurada.', 1;

    IF RIGHT(@carpeta, 1) = N'\'
        SET @carpeta_normalizada = @carpeta;
    ELSE
        SET @carpeta_normalizada = @carpeta + N'\';

    IF RIGHT(@carpeta_autorizada, 1) = N'\'
        SET @carpeta_autorizada_normalizada = @carpeta_autorizada;
    ELSE
        SET @carpeta_autorizada_normalizada = @carpeta_autorizada + N'\';

    IF DATALENGTH(@carpeta_normalizada) <> DATALENGTH(@carpeta_autorizada_normalizada)
       OR @carpeta_normalizada COLLATE Latin1_General_100_BIN2 <> @carpeta_autorizada_normalizada COLLATE Latin1_General_100_BIN2
        THROW 50001, N'La carpeta no coincide con la carpeta de respaldos autorizada.', 1;

    SET @archivo = @carpeta_autorizada_normalizada
                 + N'FarmaciaMaman_'
                 + CONVERT(NVARCHAR(8), SYSDATETIME(), 112)
                 + N'_'
                 + REPLACE(CONVERT(NVARCHAR(12), SYSDATETIME(), 114), N':', N'')
                 + N'-'
                 + LEFT(CONVERT(NVARCHAR(36), NEWID()), 8)
                 + N'.bak';

    -- NOINIT (SIN INIT) conserva cualquier conjunto de respaldos existente.
    BACKUP DATABASE FarmaciaMaman TO DISK = @archivo WITH CHECKSUM, COPY_ONLY, NOINIT;

    BEGIN TRY
        RESTORE VERIFYONLY FROM DISK = @archivo WITH CHECKSUM;
    END TRY
    BEGIN CATCH
        THROW 50001, N'No se pudo verificar el respaldo generado.', 1;
    END CATCH;

    DECLARE @referencia NVARCHAR(200) = LEFT(@archivo, 200);
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Respaldo generado', @referencia;
    SELECT @archivo AS archivo;
END;
GO
