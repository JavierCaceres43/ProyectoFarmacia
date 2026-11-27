/* =====================================================================
   FARMACIA MAMAN - Prueba ADM-01 / ADM-04 / SEG-02 / SEG-03 / SEG-04

   Casos:
     1. Metadatos de los diez parametros y fn_ParametroDec.
     2. MAX_INTENTOS_FALLIDOS = 0, -1, abc y 2.5 falla con 50001;
        el valor no cambia y no se registra historial.
     3. MARGEN_MINIMO_PORC = abc falla con 50001.
     4. MAX_INTENTOS_FALLIDOS = 5 guarda el valor y el historial.
     5. Rol valido deja historial; rol duplicado falla.
     6. Habilitar y deshabilitar dejan historial y actualizan el estado.
     7. La ultima administradora activa no se puede deshabilitar.
     8. Configuracion de respaldo OK y sin permiso 50003.
     9. Respaldo con carpeta no autorizada falla 50001 sin crear archivo.
    10. Respaldo sin permiso falla 50003 sin crear archivo.

   No se ejecuta ningun BACKUP real: las llamadas a usp_Respaldo_Generar
   terminan en las validaciones de permiso o carpeta. Todo cambio ocurre
   dentro de BEGIN TRAN ... ROLLBACK. Los CATCH internos solo capturan
   numero y mensaje; el CATCH exterior revierte y relanza.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @rol_admin INT, @rol_personal INT;
DECLARE @actor_sin_permiso INT, @usuario_prueba INT, @rol_prueba INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @valor_original NVARCHAR(200);
DECLARE @hist_marca BIGINT;
DECLARE @nombre_rol NVARCHAR(50) = N'ADM01 rol prueba';
DECLARE @roles_antes INT;
DECLARE @carpeta_autorizada NVARCHAR(260), @carpeta_config NVARCHAR(260);
DECLARE @carpeta_no_autorizada NVARCHAR(260);
DECLARE @existe_antes INT, @existe_despues INT;
DECLARE @config TABLE (carpeta NVARCHAR(260) COLLATE DATABASE_DEFAULT);
DECLARE @parametros TABLE (
    clave NVARCHAR(50) COLLATE DATABASE_DEFAULT,
    valor NVARCHAR(200) COLLATE DATABASE_DEFAULT,
    descripcion NVARCHAR(200) COLLATE DATABASE_DEFAULT,
    tipo NVARCHAR(10) COLLATE DATABASE_DEFAULT,
    valor_min DECIMAL(18,4),
    valor_max DECIMAL(18,4),
    unidad NVARCHAR(30) COLLATE DATABASE_DEFAULT
);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ ADM-01: no existe el usuario admin.', 1;

    SET @rol_admin = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Administradora');
    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_admin IS NULL OR @rol_personal IS NULL
        THROW 51000, N'FALLÓ ADM-01: faltan roles sembrados.', 1;

    /* ---------- Caso 1: metadatos sembrados ---------- */
    BEGIN TRAN;
        IF EXISTS (
            SELECT v.clave, v.tipo, v.valor_min, v.valor_max, v.unidad
            FROM (VALUES
                (N'MAX_INTENTOS_FALLIDOS',     N'INT', CAST(1 AS DECIMAL(18,4)),    CAST(10 AS DECIMAL(18,4)),   N'intentos'),
                (N'MINUTOS_BLOQUEO',           N'INT', CAST(1 AS DECIMAL(18,4)),    CAST(1440 AS DECIMAL(18,4)), N'minutos'),
                (N'MINUTOS_INACTIVIDAD',       N'INT', CAST(1 AS DECIMAL(18,4)),    CAST(480 AS DECIMAL(18,4)),  N'minutos'),
                (N'DIAS_ALERTA_VENCIMIENTO',   N'INT', CAST(1 AS DECIMAL(18,4)),    CAST(730 AS DECIMAL(18,4)),  N'días'),
                (N'DESCUENTO_MANUAL_MAX_PORC', N'DEC', CAST(0 AS DECIMAL(18,4)),    CAST(100 AS DECIMAL(18,4)),  N'%'),
                (N'DESCUENTO_PROMO_MAX_PORC',  N'DEC', CAST(1 AS DECIMAL(18,4)),    CAST(100 AS DECIMAL(18,4)),  N'%'),
                (N'MINUTOS_RESERVA',           N'INT', CAST(1 AS DECIMAL(18,4)),    CAST(1440 AS DECIMAL(18,4)), N'minutos'),
                (N'MARGEN_MINIMO_PORC',        N'DEC', CAST(0 AS DECIMAL(18,4)),    CAST(1000 AS DECIMAL(18,4)), N'%'),
                (N'DIAS_CREDITO_DEFECTO',      N'INT', CAST(0 AS DECIMAL(18,4)),    CAST(365 AS DECIMAL(18,4)),  N'días')
            ) AS v(clave, tipo, valor_min, valor_max, unidad)
            EXCEPT
            SELECT p.clave, p.tipo, p.valor_min, p.valor_max, p.unidad
            FROM dbo.Parametro AS p
            WHERE p.clave IN (
                N'MAX_INTENTOS_FALLIDOS', N'MINUTOS_BLOQUEO', N'MINUTOS_INACTIVIDAD',
                N'DIAS_ALERTA_VENCIMIENTO', N'DESCUENTO_MANUAL_MAX_PORC',
                N'DESCUENTO_PROMO_MAX_PORC', N'MINUTOS_RESERVA', N'MARGEN_MINIMO_PORC',
                N'DIAS_CREDITO_DEFECTO'
            )
        )
            THROW 51000, N'FALLÓ ADM-01 1a: los metadatos de parámetros no coinciden.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.Parametro
            WHERE clave = N'RUTA_RESPALDOS'
              AND valor = N'C:\FarmaciaMamanRespaldos\'
              AND tipo = N'TEXTO'
              AND valor_min IS NULL
              AND valor_max IS NULL
              AND unidad IS NULL
              AND descripcion = N'Carpeta accesible al servicio SQL Server para guardar los respaldos.'
        )
            THROW 51000, N'FALLÓ ADM-01 1b: RUTA_RESPALDOS no fue sembrada correctamente.', 1;

        IF dbo.fn_ParametroDec(N'MARGEN_MINIMO_PORC', CAST(99.5 AS DECIMAL(18,4))) <> CAST(10 AS DECIMAL(18,4))
            THROW 51000, N'FALLÓ ADM-01 1c: fn_ParametroDec no leyó el parámetro decimal.', 1;
        IF dbo.fn_ParametroDec(N'PARAMETRO_INEXISTENTE_ADM01', CAST(99.5 AS DECIMAL(18,4))) <> CAST(99.5 AS DECIMAL(18,4))
            THROW 51000, N'FALLÓ ADM-01 1d: fn_ParametroDec no aplicó el valor por defecto.', 1;

        DELETE @parametros;
        INSERT @parametros
        EXEC dbo.usp_Parametro_Listar @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM @parametros WHERE clave IN (N'MAX_INTENTOS_FALLIDOS', N'MINUTOS_BLOQUEO',
  N'MINUTOS_INACTIVIDAD', N'DIAS_ALERTA_VENCIMIENTO', N'DESCUENTO_MANUAL_MAX_PORC',
  N'DESCUENTO_PROMO_MAX_PORC', N'MINUTOS_RESERVA', N'MARGEN_MINIMO_PORC', N'DIAS_CREDITO_DEFECTO',
  N'RUTA_RESPALDOS')) <> 10
            THROW 51000, N'FALLO ADM-01 1e: el catálogo no devolvió los diez parámetros originales.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM @parametros
            WHERE clave = N'MAX_INTENTOS_FALLIDOS' AND tipo = N'INT'
              AND valor_min = 1 AND valor_max = 10 AND unidad = N'intentos'
        )
            THROW 51000, N'FALLÓ ADM-01 1f: el catálogo omitió los metadatos de MAX_INTENTOS_FALLIDOS.', 1;
    ROLLBACK;

    SET @valor_original = (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS');

    /* ---------- Caso 2a: MAX_INTENTOS_FALLIDOS = 0 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Parametro_Modificar @clave = N'MAX_INTENTOS_FALLIDOS', @valor = N'0', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 2a1: MAX_INTENTOS_FALLIDOS = 0 debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El valor está fuera del rango permitido.'
            THROW 51000, N'FALLÓ ADM-01 2a2: el mensaje para MAX_INTENTOS_FALLIDOS = 0 no es el esperado.', 1;
        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS') <> @valor_original
            THROW 51000, N'FALLÓ ADM-01 2a3: el valor cambió pese al error.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 2a4: no debía registrarse historial.', 1;

    /* ---------- Caso 2b: MAX_INTENTOS_FALLIDOS = -1 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Parametro_Modificar @clave = N'MAX_INTENTOS_FALLIDOS', @valor = N'-1', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 2b1: MAX_INTENTOS_FALLIDOS = -1 debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El valor está fuera del rango permitido.'
            THROW 51000, N'FALLÓ ADM-01 2b2: el mensaje para MAX_INTENTOS_FALLIDOS = -1 no es el esperado.', 1;
        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS') <> @valor_original
            THROW 51000, N'FALLÓ ADM-01 2b3: el valor cambió pese al error.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 2b4: no debía registrarse historial.', 1;

    /* ---------- Caso 2c: MAX_INTENTOS_FALLIDOS = abc ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Parametro_Modificar @clave = N'MAX_INTENTOS_FALLIDOS', @valor = N'abc', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 2c1: MAX_INTENTOS_FALLIDOS = abc debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El valor debe ser un número entero.'
            THROW 51000, N'FALLÓ ADM-01 2c2: el mensaje para MAX_INTENTOS_FALLIDOS = abc no es el esperado.', 1;
        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS') <> @valor_original
            THROW 51000, N'FALLÓ ADM-01 2c3: el valor cambió pese al error.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 2c4: no debía registrarse historial.', 1;

    /* ---------- Caso 2d: un INT no admite decimales ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Parametro_Modificar @clave = N'MAX_INTENTOS_FALLIDOS', @valor = N'2.5', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 2d1: un decimal para un INT debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El valor debe ser un número entero.'
            THROW 51000, N'FALLÓ ADM-01 2d2: el mensaje para un INT decimal no es el esperado.', 1;
        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS') <> @valor_original
            THROW 51000, N'FALLÓ ADM-01 2d3: el valor cambió pese al error.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 2d4: no debía registrarse historial.', 1;

    /* ---------- Caso 3: decimal inválido ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Parametro_Modificar @clave = N'MARGEN_MINIMO_PORC', @valor = N'abc', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 3a: MARGEN_MINIMO_PORC = abc debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El valor debe ser un número decimal.'
            THROW 51000, N'FALLÓ ADM-01 3b: el mensaje para el decimal inválido no es el esperado.', 1;
        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MARGEN_MINIMO_PORC') <> N'10'
            THROW 51000, N'FALLÓ ADM-01 3c: el valor decimal cambió pese al error.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 3d: no debía registrarse historial.', 1;

    /* ---------- Caso 4: valor válido guarda historial ---------- */
    BEGIN TRAN;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        EXEC dbo.usp_Parametro_Modificar @clave = N'MAX_INTENTOS_FALLIDOS', @valor = N'5', @id_usuario = @admin;

        IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MAX_INTENTOS_FALLIDOS') <> N'5'
            THROW 51000, N'FALLÓ ADM-01 4a: el valor válido no se guardó.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca
              AND modulo = N'Administración'
              AND accion = N'Parámetro modificado'
              AND id_usuario = @admin
              AND referencia = N'MAX_INTENTOS_FALLIDOS = 5'
              AND LEN(referencia) <= 200
        )
            THROW 51000, N'FALLÓ ADM-01 4b: falta el historial del parámetro modificado.', 1;
    ROLLBACK;

    /* ---------- Caso 5a: rol válido deja historial ---------- */
    BEGIN TRAN;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        EXEC dbo.usp_Rol_Registrar @nombre = @nombre_rol, @id_usuario_admin = @admin;
        SET @rol_prueba = (SELECT id_rol FROM dbo.Rol WHERE nombre = @nombre_rol);

        IF @rol_prueba IS NULL
            THROW 51000, N'FALLÓ ADM-01 5a1: no se pudo registrar el rol.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca
              AND modulo = N'Seguridad'
              AND accion = N'Rol creado'
              AND id_usuario = @admin
              AND CHARINDEX(@nombre_rol, referencia) > 0
        )
            THROW 51000, N'FALLÓ ADM-01 5a2: falta el historial del rol creado.', 1;
    ROLLBACK;

    /* ---------- Caso 5b: rol duplicado falla ---------- */
    BEGIN TRAN;
        SET @roles_antes = (SELECT COUNT(*) FROM dbo.Rol);
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Rol_Registrar @nombre = N'Administradora', @id_usuario_admin = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 5b1: el rol duplicado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'Ya existe un rol con ese nombre.'
            THROW 51000, N'FALLÓ ADM-01 5b2: el mensaje del rol duplicado no es el esperado.', 1;
        IF (SELECT COUNT(*) FROM dbo.Rol) <> @roles_antes
            THROW 51000, N'FALLÓ ADM-01 5b3: se insertó un rol duplicado.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 5b4: no debía registrarse historial.', 1;

    /* ---------- Caso 6: habilitar y deshabilitar dejan historial ---------- */
    BEGIN TRAN;
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, intentos_fallidos, bloqueado_hasta, id_rol)
        VALUES (N'ADM01 usuario estado', N'ADM01_usuario_estado', N'hash ADM01', N'Deshabilitado', 2, DATEADD(MINUTE, 10, SYSDATETIME()), @rol_personal);
        SET @usuario_prueba = SCOPE_IDENTITY();

        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        EXEC dbo.usp_Usuario_Habilitar @id_usuario = @usuario_prueba, @id_usuario_admin = @admin;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.Usuario
            WHERE id_usuario = @usuario_prueba AND estado = N'Habilitado'
              AND intentos_fallidos = 0 AND bloqueado_hasta IS NULL
        )
            THROW 51000, N'FALLÓ ADM-01 6a: el usuario no quedó habilitado correctamente.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca AND accion = N'Usuario habilitado'
              AND id_usuario = @admin AND referencia = CAST(@usuario_prueba AS NVARCHAR(20))
        )
            THROW 51000, N'FALLÓ ADM-01 6b: falta el historial de habilitación.', 1;

        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        EXEC dbo.usp_Usuario_Deshabilitar @id_usuario = @usuario_prueba, @id_usuario_admin = @admin;
        IF (SELECT estado FROM dbo.Usuario WHERE id_usuario = @usuario_prueba) <> N'Deshabilitado'
            THROW 51000, N'FALLÓ ADM-01 6c: el usuario no quedó deshabilitado.', 1;
        IF NOT EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca AND accion = N'Usuario deshabilitado'
              AND id_usuario = @admin AND referencia = CAST(@usuario_prueba AS NVARCHAR(20))
        )
            THROW 51000, N'FALLÓ ADM-01 6d: falta el historial de deshabilitación.', 1;
    ROLLBACK;

    /* ---------- Caso 7: última administradora activa ---------- */
    BEGIN TRAN;
        UPDATE dbo.Usuario
        SET id_rol = @rol_personal
        WHERE id_usuario <> @admin
          AND estado = N'Habilitado'
          AND dbo.fn_TienePermiso(id_usuario, N'USUARIOS_GESTIONAR') = 1;

        IF (SELECT COUNT(*) FROM dbo.Usuario u
            WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1) <> 1
            THROW 51000, N'FALLÓ ADM-01 7a: no se pudo aislar una única administradora activa.', 1;

        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Usuario_Deshabilitar @id_usuario = @admin, @id_usuario_admin = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 7b: deshabilitar la última administradora debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede deshabilitar a la única administradora activa.'
            THROW 51000, N'FALLÓ ADM-01 7c: el mensaje de la última administradora no es el esperado.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @admin AND estado = N'Habilitado' AND id_rol = @rol_admin)
            THROW 51000, N'FALLÓ ADM-01 7d: la última administradora cambió de estado o rol.', 1;
        IF EXISTS (SELECT 1 FROM dbo.HistorialActividad WHERE id_historial > @hist_marca)
            THROW 51000, N'FALLÓ ADM-01 7e: no debía registrarse historial.', 1;

    /* ---------- Caso 8a: configuración de respaldo OK ---------- */
    BEGIN TRAN;
        DELETE @config;
        INSERT @config
        EXEC dbo.usp_Respaldo_ObtenerConfiguracion @id_usuario_consulta = @admin;
        SET @carpeta_config = (SELECT TOP (1) carpeta FROM @config);
        SET @carpeta_autorizada = (SELECT valor FROM dbo.Parametro WHERE clave = N'RUTA_RESPALDOS');

        IF @carpeta_config IS NULL OR DATALENGTH(@carpeta_config) <> DATALENGTH(@carpeta_autorizada)
           OR @carpeta_config COLLATE Latin1_General_100_BIN2 <> @carpeta_autorizada COLLATE Latin1_General_100_BIN2
            THROW 51000, N'FALLÓ ADM-01 8a: la configuración no devolvió la carpeta autorizada.', 1;
    ROLLBACK;

    /* ---------- Caso 8b: configuración sin permiso ---------- */
    BEGIN TRAN;
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, id_rol)
        VALUES (N'ADM01 actor respaldo', N'ADM01_actor_respaldo', N'hash ADM01', N'Habilitado', @rol_personal);
        SET @actor_sin_permiso = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        DELETE @config;
        BEGIN TRY
            INSERT @config
            EXEC dbo.usp_Respaldo_ObtenerConfiguracion @id_usuario_consulta = @actor_sin_permiso;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50003 THROW 51000, N'FALLÓ ADM-01 8b1: la configuración sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar la configuración de respaldos.'
            THROW 51000, N'FALLÓ ADM-01 8b2: el mensaje de permiso de configuración no es el esperado.', 1;

    SET @carpeta_no_autorizada = N'C:\FarmaciaMaman_ADM01_NoAutorizado_' + LEFT(CONVERT(NVARCHAR(36), NEWID()), 8) + N'\';
    EXEC master.dbo.xp_fileexist @carpeta_no_autorizada, @existe_antes OUTPUT;
    IF ISNULL(@existe_antes, 1) <> 0
        THROW 51000, N'FALLÓ ADM-01 9a: la carpeta no autorizada de prueba ya existe.', 1;

    /* ---------- Caso 9: carpeta no autorizada, sin archivo ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Respaldo_Generar @carpeta = @carpeta_no_autorizada, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50001 THROW 51000, N'FALLÓ ADM-01 9b: la carpeta no autorizada debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La carpeta no coincide con la carpeta de respaldos autorizada.'
            THROW 51000, N'FALLÓ ADM-01 9c: el mensaje de carpeta no autorizada no es el esperado.', 1;
        IF EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca AND accion = N'Respaldo generado'
        )
            THROW 51000, N'FALLÓ ADM-01 9d: no debía registrarse historial de respaldo.', 1;
        EXEC master.dbo.xp_fileexist @carpeta_no_autorizada, @existe_despues OUTPUT;
        IF ISNULL(@existe_despues, 1) <> 0
            THROW 51000, N'FALLÓ ADM-01 9e: se creó un archivo o carpeta no autorizada.', 1;

    /* ---------- Caso 10: respaldo sin permiso, sin archivo ---------- */
    BEGIN TRAN;
        INSERT dbo.Usuario(nombre, usuario, contrasena_cifrada, estado, id_rol)
        VALUES (N'ADM01 actor sin respaldo', N'ADM01_actor_sin_respaldo', N'hash ADM01', N'Habilitado', @rol_personal);
        SET @actor_sin_permiso = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        SET @hist_marca = ISNULL((SELECT MAX(id_historial) FROM dbo.HistorialActividad), 0);
        BEGIN TRY
            EXEC dbo.usp_Respaldo_Generar @carpeta = @carpeta_no_autorizada, @id_usuario = @actor_sin_permiso;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH;
        IF @@TRANCOUNT > 0 ROLLBACK;

        IF @n <> 50003 THROW 51000, N'FALLÓ ADM-01 10a: el respaldo sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para generar respaldos.'
            THROW 51000, N'FALLÓ ADM-01 10b: el mensaje de permiso para respaldar no es el esperado.', 1;
        IF EXISTS (
            SELECT 1 FROM dbo.HistorialActividad
            WHERE id_historial > @hist_marca AND accion = N'Respaldo generado'
        )
            THROW 51000, N'FALLÓ ADM-01 10c: no debía registrarse historial de respaldo.', 1;
        EXEC master.dbo.xp_fileexist @carpeta_no_autorizada, @existe_despues OUTPUT;
        IF ISNULL(@existe_despues, 1) <> 0
            THROW 51000, N'FALLÓ ADM-01 10d: se creó un archivo o carpeta durante la prueba sin permiso.', 1;

    PRINT N'PRUEBAS COMPLETADAS ADM-01 / ADM-04 / SEG-02 / SEG-03 / SEG-04';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH;
GO
