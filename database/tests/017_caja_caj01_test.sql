/* =====================================================================
   FARMACIA MAMAN - Prueba CAJ-01
   Administracion de cajas: permiso CAJA_GESTIONAR, usp_Caja_Listar,
   usp_Caja_Registrar, usp_Caja_Deshabilitar y usp_Caja_Habilitar.

   Casos:
     1. CAJA_GESTIONAR existe y esta asignado a Administradora y
        Responsable contable; no a Personal de atencion.
     2. Registrar como Responsable contable con espacios: guarda el
        nombre recortado.
     3. Registrar como Personal de atencion -> 50003.
     4. Registrar con nombre vacio/solo espacios -> 50001.
     5. Registrar duplicado -> 50001; el estado de la caja no cambia.
     6. Listar como admin y como cajero (CAJA_OPERAR): devuelve la caja
        con sesion_abierta = 0.
     7. Listar con un rol sin permisos -> 50003.
     8. Abrir sesion y listar: sesion_abierta = 1.
     9. Deshabilitar caja sin sesion: Inactiva + historial; no aparece
        con solo_activas=1 y si con 0.
    10. Deshabilitar caja con sesion abierta -> 50001; el estado de la caja no cambia.
    11. Deshabilitar la ultima caja activa -> 50001; el estado de la caja no cambia.
    12. Habilitar caja inactiva: Activa + historial.
    13. Habilitar caja ya activa -> 50001; el estado de la caja no cambia.
    14. Abrir sesion en caja deshabilitada -> 50001.
    15. Deshabilitar una caja inexistente o ya inactiva -> 50001.
    16. Habilitar una caja inexistente -> 50001.
    17. Listar sin @solo_activas usa el valor por defecto 1.
    18. Registrar un nombre de exactamente 50 caracteres.
    19. Deshabilitar y habilitar sin CAJA_GESTIONAR -> 50003.

   Todo ocurre dentro de BEGIN TRAN ... ROLLBACK: no deja datos.
   El script usa SET XACT_ABORT OFF. Los CATCH internos solo capturan
   numero y mensaje, sin ROLLBACK. El CATCH exterior hace ROLLBACK y THROW.
   Los casos que llaman a procedimientos con XACT_ABORT ON (Registrar,
   Deshabilitar, Habilitar y Abrir) usan IF XACT_STATE() <> 0 ROLLBACK TRAN
   para no fallar si SQL Server ya revirtio la transaccion.
   La atomicidad propia de cada procedimiento no se prueba aqui porque todo
   corre dentro de una transaccion externa; se prueba por separado en la
   base de ensayo.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cajero INT, @contable INT, @sin_permisos INT;
DECLARE @rol_personal INT, @rol_contable INT, @rol_sin_permisos INT;
DECLARE @caja INT, @ses INT;
DECLARE @hist_before INT, @n INT, @msg NVARCHAR(400);
DECLARE @listado TABLE (
    id_caja INT,
    nombre NVARCHAR(50) COLLATE DATABASE_DEFAULT,
    estado NVARCHAR(10) COLLATE DATABASE_DEFAULT,
    sesion_abierta BIT
);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CAJ-01: no existe el usuario admin.', 1;

    SET @rol_personal = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
    IF @rol_personal IS NULL THROW 51000, N'FALLO CAJ-01: falta el rol Personal de atención.', 1;

    SET @rol_contable = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Responsable contable');
    IF @rol_contable IS NULL THROW 51000, N'FALLO CAJ-01: falta el rol Responsable contable.', 1;

    /* ---------- 1. Permiso y asignacion ---------- */
    IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CAJA_GESTIONAR')
        THROW 51000, N'FALLO CAJ-01 1a: no existe el permiso CAJA_GESTIONAR.', 1;
    IF (SELECT COUNT(*) FROM dbo.RolPermiso AS rp
        JOIN dbo.Rol AS r ON r.id_rol = rp.id_rol
        JOIN dbo.Permiso AS p ON p.id_permiso = rp.id_permiso
        WHERE p.nombre = N'CAJA_GESTIONAR'
          AND r.nombre IN (N'Administradora', N'Responsable contable')) <> 2
        THROW 51000, N'FALLO CAJ-01 1b: CAJA_GESTIONAR debe estar en Administradora y Responsable contable.', 1;
    IF EXISTS (SELECT 1 FROM dbo.RolPermiso AS rp
               JOIN dbo.Rol AS r ON r.id_rol = rp.id_rol
               JOIN dbo.Permiso AS p ON p.id_permiso = rp.id_permiso
               WHERE p.nombre = N'CAJA_GESTIONAR' AND r.nombre = N'Personal de atención')
        THROW 51000, N'FALLO CAJ-01 1c: Personal de atención no debe tener CAJA_GESTIONAR.', 1;

    /* ---------- 2. Registrar como Responsable contable, recortado ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 contable', @usuario = N'CAJ01_contable',
             @contrasena_cifrada = N'hash', @id_rol = @rol_contable, @id_usuario_admin = @admin;
        SET @contable = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_contable');

        CREATE TABLE #res_caj01 (id_caja INT);
        INSERT INTO #res_caj01 (id_caja)
        EXEC dbo.usp_Caja_Registrar @nombre = N'  CAJ01 contable  ', @id_usuario = @contable;
        SET @caja = (SELECT id_caja FROM #res_caj01);
        IF @caja IS NULL THROW 51000, N'FALLO CAJ-01 2a: no se devolvió id_caja.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja = @caja AND nombre = N'CAJ01 contable')
            THROW 51000, N'FALLO CAJ-01 2b: el nombre debía guardarse recortado.', 1;
        DROP TABLE #res_caj01;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 3. Registrar como Personal de atencion -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero', @usuario = N'CAJ01_cajero',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 sin permiso', @id_usuario = @cajero;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAJ-01 3a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para registrar cajas.'
            THROW 51000, N'FALLO CAJ-01 3b: mensaje de permiso inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 4. Registrar nombre vacio/solo espacios -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Registrar @nombre = N'   ', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 4a: nombre vacío debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'El nombre de la caja no puede estar vacío.'
            THROW 51000, N'FALLO CAJ-01 4b: mensaje de nombre vacío inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 5. Registrar duplicado -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 dup', @id_usuario = @admin;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 dup', @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 5a: duplicado debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'Ya existe una caja con ese nombre.'
            THROW 51000, N'FALLO CAJ-01 5b: mensaje de duplicado inesperado.', 1;
        /* F3: usp_Caja_Registrar usa XACT_ABORT ON; el error deja la transaccion
           en estado -1 (no confirmable). La fila insertada antes del duplicado
           sigue visible hasta el ROLLBACK, que se ejecuta a continuacion. */
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 6. Listar como admin y como cajero ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 lista', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 lista');

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @solo_activas = 1, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @listado
                       WHERE id_caja = @caja AND estado = N'Activa' AND sesion_abierta = 0)
            THROW 51000, N'FALLO CAJ-01 6a: el admin debía ver la caja activa sin sesión.', 1;

        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero lista', @usuario = N'CAJ01_cajero_lista',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_lista');

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @solo_activas = 1, @id_usuario_consulta = @cajero;
        IF NOT EXISTS (SELECT 1 FROM @listado WHERE id_caja = @caja)
            THROW 51000, N'FALLO CAJ-01 6b: el cajero debía ver las cajas por CAJA_OPERAR.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 7. Listar con un rol sin permisos -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Rol_Registrar @nombre = N'CAJ01 sin permisos', @id_usuario_admin = @admin;
        SET @rol_sin_permisos = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'CAJ01 sin permisos');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 sin permisos', @usuario = N'CAJ01_sin_permisos',
             @contrasena_cifrada = N'hash', @id_rol = @rol_sin_permisos, @id_usuario_admin = @admin;
        SET @sin_permisos = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_sin_permisos');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Listar @solo_activas = 0, @id_usuario_consulta = @sin_permisos;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF @n <> 50003 THROW 51000, N'FALLO CAJ-01 7a: sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar cajas.'
            THROW 51000, N'FALLO CAJ-01 7b: mensaje de permiso inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 8. Abrir sesion y listar: sesion_abierta = 1 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 con sesion', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 con sesion');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero sesion', @usuario = N'CAJ01_cajero_sesion',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_sesion');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 10, @id_usuario = @cajero;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja
                    WHERE id_caja = @caja AND estado = N'Abierta');

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @solo_activas = 1, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @listado WHERE id_caja = @caja AND sesion_abierta = 1)
            THROW 51000, N'FALLO CAJ-01 8a: sesion_abierta debía ser 1.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 9. Deshabilitar sin sesion: Inactiva + historial ---------- */
    BEGIN TRAN;
        /* Precondicion: otra caja activa para no chocar con la regla de la
           ultima caja activa. */
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE nombre = N'CAJ01 apoyo 9')
            INSERT dbo.Caja(nombre) VALUES (N'CAJ01 apoyo 9');
        UPDATE dbo.Caja SET estado = N'Activa' WHERE nombre = N'CAJ01 apoyo 9';

        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 deshab', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 deshab');

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Caja' AND accion = N'Caja deshabilitada');

        EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Caja WHERE id_caja = @caja) <> N'Inactiva'
            THROW 51000, N'FALLO CAJ-01 9a: la caja debía quedar Inactiva.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Caja' AND accion = N'Caja deshabilitada') <= @hist_before
            THROW 51000, N'FALLO CAJ-01 9b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Caja' AND accion = N'Caja deshabilitada'
                         AND CHARINDEX(N'Caja ' + CAST(@caja AS NVARCHAR(20)) + N': deshabilitada', referencia) > 0)
            THROW 51000, N'FALLO CAJ-01 9c: la referencia debe contener "Caja <id>: deshabilitada".', 1;

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @solo_activas = 1, @id_usuario_consulta = @admin;
        IF EXISTS (SELECT 1 FROM @listado WHERE id_caja = @caja)
            THROW 51000, N'FALLO CAJ-01 9d: la caja inactiva no debe aparecer con solo_activas=1.', 1;

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @solo_activas = 0, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM @listado WHERE id_caja = @caja AND estado = N'Inactiva')
            THROW 51000, N'FALLO CAJ-01 9e: la caja inactiva debe aparecer con solo_activas=0.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 10. Deshabilitar con sesion abierta -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 con sesion 2', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 con sesion 2');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero sesion 2', @usuario = N'CAJ01_cajero_sesion_2',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_sesion_2');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 10, @id_usuario = @cajero;

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        /* XACT_ABORT ON dentro de un TRY deja la transaccion en estado -1
           (no confirmable) en vez de revertirla por completo; el estado
           esperado aqui es -1 y se revierte con ROLLBACK. */
        IF XACT_STATE() <> 0
        BEGIN
            IF (SELECT estado FROM dbo.Caja WHERE id_caja = @caja) <> N'Activa'
                THROW 51000, N'FALLO CAJ-01 10b: la caja debía seguir Activa.', 1;
            ROLLBACK TRAN;
        END
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 10a: con sesión abierta debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja tiene una sesión abierta; ciérrela antes de deshabilitarla.'
            THROW 51000, N'FALLO CAJ-01 10c: mensaje de sesión abierta inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 11. Deshabilitar la ultima caja activa -> 50001 ---------- */
    BEGIN TRAN;
        UPDATE dbo.Caja SET estado = N'Inactiva';
        INSERT dbo.Caja(nombre) VALUES (N'CAJ01 ultima');
        SET @caja = SCOPE_IDENTITY();

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        /* XACT_ABORT ON dentro de un TRY deja la transaccion en estado -1
           (no confirmable) en vez de revertirla por completo; el estado
           esperado aqui es -1 y se revierte con ROLLBACK. */
        IF XACT_STATE() <> 0
        BEGIN
            IF (SELECT estado FROM dbo.Caja WHERE id_caja = @caja) <> N'Activa'
                THROW 51000, N'FALLO CAJ-01 11b: la última caja debía seguir Activa.', 1;
            ROLLBACK TRAN;
        END
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 11a: la última caja activa debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'No se puede deshabilitar la última caja activa.'
            THROW 51000, N'FALLO CAJ-01 11c: mensaje de última caja inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 12. Habilitar caja inactiva: Activa + historial ---------- */
    BEGIN TRAN;
        /* Precondicion: otra caja activa para poder deshabilitar la objetivo. */
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE nombre = N'CAJ01 apoyo 12')
            INSERT dbo.Caja(nombre) VALUES (N'CAJ01 apoyo 12');
        UPDATE dbo.Caja SET estado = N'Activa' WHERE nombre = N'CAJ01 apoyo 12';

        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 hab', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 hab');
        EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;

        SET @hist_before = (SELECT COUNT(*) FROM dbo.HistorialActividad
                            WHERE modulo = N'Caja' AND accion = N'Caja habilitada');

        EXEC dbo.usp_Caja_Habilitar @id_caja = @caja, @id_usuario = @admin;

        IF (SELECT estado FROM dbo.Caja WHERE id_caja = @caja) <> N'Activa'
            THROW 51000, N'FALLO CAJ-01 12a: la caja debía quedar Activa.', 1;
        IF (SELECT COUNT(*) FROM dbo.HistorialActividad
            WHERE modulo = N'Caja' AND accion = N'Caja habilitada') <= @hist_before
            THROW 51000, N'FALLO CAJ-01 12b: debía registrarse una fila de historial.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.HistorialActividad
                       WHERE modulo = N'Caja' AND accion = N'Caja habilitada'
                         AND CHARINDEX(N'Caja ' + CAST(@caja AS NVARCHAR(20)) + N': habilitada', referencia) > 0)
            THROW 51000, N'FALLO CAJ-01 12c: la referencia debe contener "Caja <id>: habilitada".', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 13. Habilitar caja ya activa -> 50001 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 ya activa', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 ya activa');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Habilitar @id_caja = @caja, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        /* XACT_ABORT ON dentro de un TRY deja la transaccion en estado -1
           (no confirmable) en vez de revertirla por completo; el estado
           esperado aqui es -1 y se revierte con ROLLBACK. */
        IF XACT_STATE() <> 0
        BEGIN
            IF (SELECT estado FROM dbo.Caja WHERE id_caja = @caja) <> N'Activa'
                THROW 51000, N'FALLO CAJ-01 13b: la caja debía seguir Activa.', 1;
            ROLLBACK TRAN;
        END
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 13a: habilitar una caja activa debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja no existe o ya está activa.'
            THROW 51000, N'FALLO CAJ-01 13c: mensaje de caja ya activa inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 14. Abrir sesion en caja deshabilitada -> 50001 ---------- */
    BEGIN TRAN;
        /* Precondicion: otra caja activa para poder deshabilitar la objetivo. */
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE nombre = N'CAJ01 apoyo 14')
            INSERT dbo.Caja(nombre) VALUES (N'CAJ01 apoyo 14');
        UPDATE dbo.Caja SET estado = N'Activa' WHERE nombre = N'CAJ01 apoyo 14';

        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 inactiva', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 inactiva');
        EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero inactiva', @usuario = N'CAJ01_cajero_inactiva',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_inactiva');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 10, @id_usuario = @cajero;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH

        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 14a: abrir una caja inactiva debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja no existe o está inactiva.'
            THROW 51000, N'FALLO CAJ-01 14b: mensaje de caja inactiva inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 15. Deshabilitar caja inexistente o ya inactiva -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Deshabilitar @id_caja = 2147483647, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 15a: deshabilitar una caja inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja no existe o ya está inactiva.'
            THROW 51000, N'FALLO CAJ-01 15b: mensaje de caja inexistente inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        INSERT dbo.Caja(nombre, estado) VALUES (N'CAJ01 ya inactiva', N'Inactiva');
        SET @caja = SCOPE_IDENTITY();
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 15c: deshabilitar una caja ya inactiva debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja no existe o ya está inactiva.'
            THROW 51000, N'FALLO CAJ-01 15d: mensaje de caja ya inactiva inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 16. Habilitar caja inexistente -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Habilitar @id_caja = 2147483647, @id_usuario = @admin;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50001 THROW 51000, N'FALLO CAJ-01 16a: habilitar una caja inexistente debía fallar con 50001.', 1;
        IF ISNULL(@msg, N'') <> N'La caja no existe o ya está activa.'
            THROW 51000, N'FALLO CAJ-01 16b: mensaje de caja inexistente inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 17. Listar sin @solo_activas usa el valor por defecto 1 ---------- */
    BEGIN TRAN;
        INSERT dbo.Caja(nombre, estado) VALUES (N'CAJ01 default activa', N'Activa');
        INSERT dbo.Caja(nombre, estado) VALUES (N'CAJ01 default inactiva', N'Inactiva');

        DELETE @listado;
        INSERT INTO @listado (id_caja, nombre, estado, sesion_abierta)
        EXEC dbo.usp_Caja_Listar @id_usuario_consulta = @admin;

        IF NOT EXISTS (SELECT 1 FROM @listado WHERE nombre = N'CAJ01 default activa')
            THROW 51000, N'FALLO CAJ-01 17a: el listado por defecto debía incluir la caja activa.', 1;
        IF EXISTS (SELECT 1 FROM @listado WHERE nombre = N'CAJ01 default inactiva')
            THROW 51000, N'FALLO CAJ-01 17b: el listado por defecto no debía incluir la caja inactiva.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 18. Registrar un nombre de exactamente 50 caracteres ---------- */
    BEGIN TRAN;
        DECLARE @nombre50 NVARCHAR(50) = N'CAJ01-18-' + REPLICATE(N'x', 41);
        EXEC dbo.usp_Caja_Registrar @nombre = @nombre50, @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = @nombre50);
        IF @caja IS NULL THROW 51000, N'FALLO CAJ-01 18a: no se registró el nombre de 50 caracteres.', 1;
        IF (SELECT LEN(nombre) FROM dbo.Caja WHERE id_caja = @caja) <> 50
            THROW 51000, N'FALLO CAJ-01 18b: el nombre debía conservar sus 50 caracteres.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    /* ---------- 19. Deshabilitar/Habilitar sin CAJA_GESTIONAR -> 50003 ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 permiso', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 permiso');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero permiso', @usuario = N'CAJ01_cajero_permiso',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_permiso');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Deshabilitar @id_caja = @caja, @id_usuario = @cajero;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLO CAJ-01 19a: deshabilitar sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para administrar cajas.'
            THROW 51000, N'FALLO CAJ-01 19b: mensaje de permiso de deshabilitar inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    BEGIN TRAN;
        EXEC dbo.usp_Caja_Registrar @nombre = N'CAJ01 permiso 2', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'CAJ01 permiso 2');
        EXEC dbo.usp_Usuario_Registrar @nombre = N'CAJ01 cajero permiso 2', @usuario = N'CAJ01_cajero_permiso_2',
             @contrasena_cifrada = N'hash', @id_rol = @rol_personal, @id_usuario_admin = @admin;
        SET @cajero = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'CAJ01_cajero_permiso_2');

        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Caja_Habilitar @id_caja = @caja, @id_usuario = @cajero;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
        END CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        IF @n <> 50003 THROW 51000, N'FALLO CAJ-01 19c: habilitar sin permiso debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para administrar cajas.'
            THROW 51000, N'FALLO CAJ-01 19d: mensaje de permiso de habilitar inesperado.', 1;
    IF XACT_STATE() <> 0 ROLLBACK TRAN;

    PRINT N'PRUEBAS COMPLETADAS CAJ-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
