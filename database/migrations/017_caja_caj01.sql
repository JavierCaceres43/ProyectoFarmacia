USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- ============================================================
-- Migracion 017: CAJ-01 - administracion de cajas
-- Permiso CAJA_GESTIONAR, listar, registrar, deshabilitar y
-- habilitar cajas. No modifica tablas existentes.
--
-- Correcciones de la revision final:
--   F1: usp_Caja_Deshabilitar hace una sola lectura bloqueante de
--       todas las cajas activas, en orden determinista, para evitar
--       deadlocks entre dos deshabilitaciones concurrentes.
--   F2: usp_SesionCaja_Abrir bloquea la fila de Caja dentro de una
--       transaccion antes de insertar la sesion; se coordina con
--       usp_Caja_Deshabilitar para no abrir una sesion en una caja
--       que se esta deshabilitando.
--   F3: usp_Caja_Registrar comprueba el duplicado con bloqueo de
--       rango (UPDLOCK, HOLDLOCK) dentro de una transaccion, para
--       que dos registros concurrentes del mismo nombre no dejen
--       un error 2627.
-- ============================================================

/* Permiso nuevo y asignacion a Administradora y Responsable contable */
IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CAJA_GESTIONAR')
    INSERT dbo.Permiso(nombre) VALUES (N'CAJA_GESTIONAR');
GO

INSERT dbo.RolPermiso(id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso
FROM dbo.Rol AS r
JOIN dbo.Permiso AS p ON p.nombre = N'CAJA_GESTIONAR'
WHERE r.nombre IN (N'Administradora', N'Responsable contable')
  AND NOT EXISTS (
      SELECT 1 FROM dbo.RolPermiso AS rp
      WHERE rp.id_rol = r.id_rol AND rp.id_permiso = p.id_permiso);
GO

/* Registrar: misma firma; nuevo permiso, nombre recortado/no vacio y
   comprobacion de duplicado serializada (F3). */
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Registrar @nombre NVARCHAR(50), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para registrar cajas.', 1;
    SET @nombre = NULLIF(LTRIM(RTRIM(@nombre)), N'');
    IF @nombre IS NULL THROW 50001, N'El nombre de la caja no puede estar vacío.', 1;

    BEGIN TRAN;
        /* UPDLOCK, HOLDLOCK sobre el indice unico de nombre: si dos
           registros concurrentes usan el mismo nombre, el segundo espera,
           vuelve a evaluar la condicion y recibe 50001 en vez de 2627. */
        IF EXISTS (SELECT 1 FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK) WHERE nombre = @nombre)
            THROW 50001, N'Ya existe una caja con ese nombre.', 1;
        INSERT dbo.Caja(nombre) VALUES (@nombre);
        SELECT SCOPE_IDENTITY() AS id_caja;
    COMMIT;
END;
GO

/* Listar: CAJA_OPERAR, CAJA_CONSULTAR o CAJA_GESTIONAR */
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Listar @solo_activas BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CAJA_OPERAR', N'CAJA_CONSULTAR') = 0
       AND dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_GESTIONAR') = 0
        THROW 50003, N'No tiene permiso para consultar cajas.', 1;
    SELECT c.id_caja,
           c.nombre,
           c.estado,
           CAST(CASE WHEN EXISTS (
               SELECT 1 FROM dbo.SesionCaja AS s
               WHERE s.id_caja = c.id_caja AND s.estado = N'Abierta'
           ) THEN 1 ELSE 0 END AS BIT) AS sesion_abierta
    FROM dbo.Caja AS c
    WHERE @solo_activas = 0 OR c.estado = N'Activa'
    ORDER BY c.nombre;
END;
GO

/* Deshabilitar: no permite sesion abierta ni dejar el sistema sin cajas.
   F1: una sola lectura bloqueante sobre todas las cajas activas, en orden
   determinista, evita que dos deshabilitaciones concurrentes se bloqueen
   mutuamente. Tambien impide que se inserte una caja activa nueva mientras
   se comprueba el invariante. */
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Deshabilitar @id_caja INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para administrar cajas.', 1;
    DECLARE @referencia NVARCHAR(200);
    DECLARE @activas INT, @objetivo_activa BIT;
    BEGIN TRAN;
        SELECT @activas = COUNT(*),
               @objetivo_activa = MAX(CASE WHEN id_caja = @id_caja THEN 1 ELSE 0 END)
        FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK)
        WHERE estado = N'Activa';

        IF ISNULL(@objetivo_activa, 0) = 0
            THROW 50001, N'La caja no existe o ya está inactiva.', 1;
        /* La sesion se consulta con la fila de Caja ya bloqueada; ver F2. */
        IF EXISTS (SELECT 1 FROM dbo.SesionCaja
                   WHERE id_caja = @id_caja AND estado = N'Abierta')
            THROW 50001, N'La caja tiene una sesión abierta; ciérrela antes de deshabilitarla.', 1;
        IF @activas <= 1
            THROW 50001, N'No se puede deshabilitar la última caja activa.', 1;

        UPDATE dbo.Caja SET estado = N'Inactiva' WHERE id_caja = @id_caja;
        SET @referencia = LEFT(CONCAT(N'Caja ', @id_caja, N': deshabilitada'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja deshabilitada', @referencia;
    COMMIT;
END;
GO

/* Habilitar */
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Habilitar @id_caja INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para administrar cajas.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK)
                       WHERE id_caja = @id_caja AND estado = N'Inactiva')
            THROW 50001, N'La caja no existe o ya está activa.', 1;
        UPDATE dbo.Caja SET estado = N'Activa' WHERE id_caja = @id_caja;
        SET @referencia = LEFT(CONCAT(N'Caja ', @id_caja, N': habilitada'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja habilitada', @referencia;
    COMMIT;
END;
GO

/* Abrir sesion de caja: misma firma. F2: la comprobacion de la caja y la
   insercion de la sesion van en la misma transaccion y la fila de Caja se
   bloquea con UPDLOCK, HOLDLOCK. Asi usp_Caja_Deshabilitar no puede
   deshabilitar la caja entre la comprobacion y la insercion. */
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Abrir @id_caja INT, @saldo_inicial DECIMAL(14,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_inicial IS NULL OR @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;
    DECLARE @id INT;
    BEGIN TRAN;
        IF NOT EXISTS (SELECT 1 FROM dbo.Caja WITH (UPDLOCK, HOLDLOCK)
                       WHERE id_caja = @id_caja AND estado = N'Activa')
            THROW 50001, N'La caja no existe o está inactiva.', 1;
        IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_caja = @id_caja AND estado = N'Abierta')
            THROW 50001, N'La caja ya tiene una sesión abierta.', 1;
        IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_usuario = @id_usuario AND estado = N'Abierta')
            THROW 50001, N'Ya tiene una caja abierta; ciérrela antes de abrir otra.', 1;
        INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@id_caja,@id_usuario,@saldo_inicial);
        SET @id = SCOPE_IDENTITY();
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja abierta', @id;
    COMMIT;
    SELECT @id AS id_sesion;
END;
GO
