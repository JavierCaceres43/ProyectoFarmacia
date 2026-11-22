/* =====================================================================
   FARMACIA MAMAN - Script 03: funciones auxiliares y procedimientos de
   Seguridad (CU-01..05, 63..65), Catálogo (CU-06..11) y Terceros (CU-12, 13)
   Convención: usp_<Entidad>_<Acción>. Los errores de negocio usan THROW 50001+.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Funciones auxiliares ---------- */
CREATE OR ALTER FUNCTION dbo.fn_TienePermiso(@id_usuario INT, @permiso NVARCHAR(60))
RETURNS BIT AS
BEGIN
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM dbo.Usuario u
        JOIN dbo.RolPermiso rp ON rp.id_rol = u.id_rol
        JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
        WHERE u.id_usuario = @id_usuario AND u.estado = N'Habilitado' AND p.nombre = @permiso) THEN 1 ELSE 0 END;
END;
GO
-- Verdadero si el usuario tiene al menos uno de los dos permisos (para operaciones que admiten dos roles distintos)
CREATE OR ALTER FUNCTION dbo.fn_TieneAlgunPermiso(@id_usuario INT, @permiso1 NVARCHAR(60), @permiso2 NVARCHAR(60))
RETURNS BIT AS
BEGIN
    RETURN CASE WHEN dbo.fn_TienePermiso(@id_usuario, @permiso1) = 1 OR dbo.fn_TienePermiso(@id_usuario, @permiso2) = 1 THEN 1 ELSE 0 END;
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_ParametroInt(@clave NVARCHAR(50), @defecto INT)
RETURNS INT AS
BEGIN
    DECLARE @v NVARCHAR(200) = (SELECT valor FROM dbo.Parametro WHERE clave = @clave);
    RETURN COALESCE(TRY_CAST(@v AS INT), @defecto);
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Historial_Registrar
    @id_usuario INT, @modulo NVARCHAR(40), @accion NVARCHAR(100), @referencia NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.HistorialActividad(modulo,accion,referencia,id_usuario) VALUES (@modulo,@accion,@referencia,@id_usuario);
END;
GO

/* ================= SEGURIDAD ================= */
-- CU-01: la aplicación obtiene el hash, lo verifica y luego informa el resultado con usp_Usuario_RegistrarIngreso
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_ObtenerCredencial @usuario NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.id_usuario, u.nombre, u.contrasena_cifrada, u.estado, u.debe_cambiar_clave, u.id_rol, r.nombre AS rol,
           CAST(CASE WHEN u.bloqueado_hasta > SYSDATETIME() THEN 1 ELSE 0 END AS BIT) AS bloqueado, u.bloqueado_hasta
    FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol
    WHERE u.usuario = @usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_RegistrarIngreso @id_usuario INT, @exitoso BIT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @max INT = dbo.fn_ParametroInt(N'MAX_INTENTOS_FALLIDOS',3), @min INT = dbo.fn_ParametroInt(N'MINUTOS_BLOQUEO',15);
    DECLARE @intentos INT, @estado NVARCHAR(15), @bloqueado BIT = 0;
    SELECT @intentos = intentos_fallidos, @estado = estado FROM dbo.Usuario WHERE id_usuario = @id_usuario;
    IF @estado IS NULL THROW 50001, N'El usuario no existe.', 1;
    IF @estado <> N'Habilitado' THROW 50001, N'El usuario está deshabilitado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND bloqueado_hasta > SYSDATETIME())
        THROW 50001, N'La cuenta está bloqueada temporalmente.', 1;
    IF @exitoso = 1
    BEGIN
        UPDATE dbo.Usuario SET intentos_fallidos = 0, bloqueado_hasta = NULL WHERE id_usuario = @id_usuario;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Inicio de sesión', NULL;
    END
    ELSE
    BEGIN
        SET @intentos += 1;
        IF @intentos >= @max
        BEGIN
            UPDATE dbo.Usuario SET intentos_fallidos = 0, bloqueado_hasta = DATEADD(MINUTE,@min,SYSDATETIME()) WHERE id_usuario = @id_usuario;
            SET @bloqueado = 1;
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Cuenta bloqueada por intentos fallidos', NULL;
        END
        ELSE
        BEGIN
            UPDATE dbo.Usuario SET intentos_fallidos = @intentos WHERE id_usuario = @id_usuario;
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Intento de ingreso fallido', NULL;
        END
    END
    SELECT @bloqueado AS bloqueado, CASE WHEN @exitoso = 1 THEN @max ELSE CASE WHEN @bloqueado = 1 THEN 0 ELSE @max - @intentos END END AS intentos_restantes;
END;
GO
-- CU-02
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_CerrarSesion @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Cierre de sesión', NULL;
END;
GO
-- CU-03: la aplicación valida antes la contraseña actual y la política; aquí solo se guarda el nuevo hash
-- Cambio propio (el usuario elige su contraseña) o restablecimiento por quien gestiona usuarios, que obliga a elegir otra en el siguiente ingreso
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_CambiarContrasena @id_usuario INT, @nueva_hash NVARCHAR(255), @id_usuario_actor INT
AS BEGIN
    SET NOCOUNT ON;
    IF @id_usuario_actor <> @id_usuario AND dbo.fn_TienePermiso(@id_usuario_actor, N'USUARIOS_GESTIONAR') = 0
        THROW 50003, N'Solo el propio usuario o quien gestiona usuarios puede cambiar la contraseña.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND estado = N'Habilitado') THROW 50001, N'Usuario inexistente o deshabilitado.', 1;
    IF NULLIF(LTRIM(RTRIM(@nueva_hash)),N'') IS NULL THROW 50001, N'La contraseña no puede estar vacía.', 1;
    UPDATE dbo.Usuario SET contrasena_cifrada = @nueva_hash, debe_cambiar_clave = CASE WHEN @id_usuario_actor = @id_usuario THEN 0 ELSE 1 END WHERE id_usuario = @id_usuario;
    DECLARE @accion NVARCHAR(100) = CASE WHEN @id_usuario_actor = @id_usuario THEN N'Cambio de contraseña' ELSE N'Restablecimiento de contraseña' END;
    EXEC dbo.usp_Historial_Registrar @id_usuario_actor, N'Seguridad', @accion, @id_usuario;
END;
GO
-- CU-04
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Registrar
    @nombre NVARCHAR(100), @usuario NVARCHAR(50), @contrasena_cifrada NVARCHAR(255), @id_rol INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE usuario = @usuario) THROW 50001, N'Ya existe un usuario con ese nombre de acceso.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol indicado no existe.', 1;
    INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,debe_cambiar_clave,id_rol) VALUES (@nombre,@usuario,@contrasena_cifrada,1,@id_rol);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario registrado', @usuario;
    SELECT @id AS id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Modificar @id_usuario INT, @nombre NVARCHAR(100), @id_rol INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol indicado no existe.', 1;
    UPDATE dbo.Usuario SET nombre = @nombre, id_rol = @id_rol WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario modificado', @id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Habilitar @id_usuario INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    UPDATE dbo.Usuario SET estado = N'Habilitado', intentos_fallidos = 0, bloqueado_hasta = NULL WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario habilitado', @id_usuario;
END;
GO
-- RN: no se puede deshabilitar a la única administradora activa
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Deshabilitar @id_usuario INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF dbo.fn_TienePermiso(@id_usuario, N'USUARIOS_GESTIONAR') = 1
       AND NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.id_usuario <> @id_usuario AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
        THROW 50001, N'No se puede deshabilitar a la única administradora activa.', 1;
    UPDATE dbo.Usuario SET estado = N'Deshabilitado' WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario deshabilitado', @id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Listar @estado NVARCHAR(15) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los usuarios.', 1;
    SELECT u.id_usuario, u.nombre, u.usuario, u.estado, r.nombre AS rol, u.bloqueado_hasta
    FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol WHERE @estado IS NULL OR u.estado = @estado ORDER BY u.nombre;
END;
GO
-- CU-05
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_TienePermiso @id_usuario INT, @permiso NVARCHAR(60)
AS BEGIN SET NOCOUNT ON; SELECT dbo.fn_TienePermiso(@id_usuario,@permiso) AS tiene_permiso; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Rol_Registrar @nombre NVARCHAR(50), @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar roles.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Rol WHERE nombre = @nombre) THROW 50001, N'Ya existe un rol con ese nombre.', 1;
    INSERT dbo.Rol(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_rol;
END;
GO
-- @ids_permisos: lista separada por comas, por ejemplo N'1,2,5'. Reemplaza los permisos actuales del rol.
CREATE OR ALTER PROCEDURE dbo.usp_Rol_AsignarPermisos @id_rol INT, @ids_permisos NVARCHAR(MAX), @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar roles.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol no existe.', 1;
    BEGIN TRAN;
        DELETE dbo.RolPermiso WHERE id_rol = @id_rol;
        INSERT dbo.RolPermiso(id_rol,id_permiso)
        SELECT DISTINCT @id_rol, p.id_permiso FROM STRING_SPLIT(@ids_permisos, N',') s
        JOIN dbo.Permiso p ON p.id_permiso = TRY_CAST(LTRIM(RTRIM(s.value)) AS INT);
        -- la administradora no puede quedarse sin gestionar usuarios
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
            THROW 50001, N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Permisos de rol actualizados', @id_rol;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Rol_ConsultarPermisos @id_rol INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los roles.', 1;
    SELECT p.id_permiso, p.nombre FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso WHERE rp.id_rol = @id_rol ORDER BY p.nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permiso_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los permisos.', 1; SELECT id_permiso, nombre FROM dbo.Permiso ORDER BY nombre; END;
GO
-- CU-63
CREATE OR ALTER PROCEDURE dbo.usp_Historial_Consultar
    @id_usuario_consulta INT, @desde DATETIME2 = NULL, @hasta DATETIME2 = NULL, @id_usuario INT = NULL, @modulo NVARCHAR(40) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'HISTORIAL_VER') = 0 THROW 50003, N'No tiene permiso para ver el historial.', 1;
    SELECT TOP (1000) h.id_historial, h.fecha_hora, u.usuario, h.modulo, h.accion, h.referencia
    FROM dbo.HistorialActividad h LEFT JOIN dbo.Usuario u ON u.id_usuario = h.id_usuario
    WHERE (@desde IS NULL OR h.fecha_hora >= @desde) AND (@hasta IS NULL OR h.fecha_hora < @hasta)
      AND (@id_usuario IS NULL OR h.id_usuario = @id_usuario) AND (@modulo IS NULL OR h.modulo = @modulo)
    ORDER BY h.fecha_hora DESC, h.id_historial DESC;
END;
GO
-- CU-65
CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los parámetros.', 1; SELECT clave, valor, descripcion FROM dbo.Parametro ORDER BY clave; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Modificar @clave NVARCHAR(50), @valor NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para modificar parámetros.', 1;
    IF NULLIF(LTRIM(RTRIM(@valor)),N'') IS NULL THROW 50001, N'El valor no puede estar vacío.', 1;
    UPDATE dbo.Parametro SET valor = @valor WHERE clave = @clave;
    IF @@ROWCOUNT = 0 THROW 50001, N'El parámetro no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Parámetro modificado', @clave;
END;
GO
-- CU-64: @carpeta debe terminar en \ y ser accesible por la cuenta del servicio de SQL Server
CREATE OR ALTER PROCEDURE dbo.usp_Respaldo_Generar @carpeta NVARCHAR(260), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RESPALDO_GENERAR') = 0 THROW 50003, N'No tiene permiso para generar respaldos.', 1;
    DECLARE @archivo NVARCHAR(400) = @carpeta + N'FarmaciaMaman_' + FORMAT(SYSDATETIME(), N'yyyyMMdd_HHmmss') + N'.bak';
    BACKUP DATABASE FarmaciaMaman TO DISK = @archivo WITH INIT, CHECKSUM;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Respaldo generado', @archivo;
    SELECT @archivo AS archivo;
END;
GO

/* ================= CATÁLOGO ================= */
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Registrar @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    INSERT dbo.Categoria(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_categoria;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Modificar @id_categoria INT, @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre AND id_categoria <> @id_categoria) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    UPDATE dbo.Categoria SET nombre = @nombre WHERE id_categoria = @id_categoria;
    IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Deshabilitar @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Categoria SET estado = N'Deshabilitada' WHERE id_categoria = @id_categoria;
    IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Listar @solo_habilitadas BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1; SELECT id_categoria, nombre, estado FROM dbo.Categoria WHERE @solo_habilitadas = 0 OR estado = N'Habilitada' ORDER BY nombre; END;
GO
-- CU-07
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Registrar
    @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2),
    @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada') THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion) THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    VALUES (@nombre,@marca,@presentacion,COALESCE(@precio_costo,0),@precio_venta,@controla_lote,COALESCE(@stock_minimo,0),@id_categoria);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto registrado', @id;
    SELECT @id AS id_producto;
END;
GO
-- CU-09: los cambios de precio no alteran ventas pasadas (DetalleVenta guarda su precio_original)
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Modificar
    @id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4),
    @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion AND id_producto <> @id_producto)
        THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    IF @controla_lote = 0 AND EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @id_producto AND fecha_vencimiento IS NOT NULL AND cantidad > 0)
        THROW 50001, N'No se puede dejar de controlar lote mientras existan lotes con vencimiento y stock.', 1;
    UPDATE dbo.Producto SET nombre=@nombre, marca=@marca, presentacion=@presentacion, precio_costo=COALESCE(@precio_costo,0),
        precio_venta=@precio_venta, controla_lote=@controla_lote, stock_minimo=COALESCE(@stock_minimo,0), id_categoria=@id_categoria
    WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @id_producto;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Deshabilitar @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Producto SET estado = N'Deshabilitado' WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto deshabilitado', @id_producto;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Habilitar @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Producto SET estado = N'Habilitado' WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
END;
GO
-- CU-08: stock disponible = lotes disponibles y no vencidos
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Buscar @texto NVARCHAR(150) = NULL, @id_categoria INT = NULL, @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre AS categoria, p.precio_venta, p.stock_minimo, p.estado,
           COALESCE((SELECT SUM(l.cantidad - l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
                      AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0) AS stock_disponible,
           COALESCE((SELECT SUM(l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto),0) AS stock_reservado
    FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
    WHERE (@solo_habilitados = 0 OR p.estado = N'Habilitado')
      AND (@id_categoria IS NULL OR p.id_categoria = @id_categoria)
      AND (@texto IS NULL OR p.nombre LIKE N'%' + @texto + N'%' OR p.marca LIKE N'%' + @texto + N'%'
           OR EXISTS (SELECT 1 FROM dbo.CodigoProducto cp WHERE cp.id_producto = p.id_producto AND cp.codigo = @texto AND cp.activo = 1))
    ORDER BY p.nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_ObtenerPorCodigo @codigo NVARCHAR(60), @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_venta, p.estado
    FROM dbo.CodigoProducto cp JOIN dbo.Producto p ON p.id_producto = cp.id_producto WHERE cp.codigo = @codigo AND cp.activo = 1;
END;
GO
-- Ayuda a fijar el precio de venta: muestra el costo unitario real (con flete, viajes y demás costos sumados), el margen actual
-- y el precio sugerido para cubrirlo con el margen indicado (por defecto el parámetro MARGEN_MINIMO_PORC).
CREATE OR ALTER PROCEDURE dbo.usp_Producto_SugerirPrecios @margen_porc DECIMAL(6,2) = NULL, @solo_problemas BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_GESTIONAR', N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar costos y precios.', 1;
    DECLARE @m DECIMAL(6,2) = COALESCE(@margen_porc, dbo.fn_ParametroInt(N'MARGEN_MINIMO_PORC',10));
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_costo, p.precio_venta,
           CAST(CASE WHEN p.precio_costo > 0 THEN (p.precio_venta - p.precio_costo) * 100.0 / p.precio_costo END AS DECIMAL(8,2)) AS margen_actual_porc,
           CAST(ROUND(p.precio_costo * (1 + @m / 100.0), 2) AS DECIMAL(12,2)) AS precio_sugerido,
           CAST(CASE WHEN p.precio_venta >= p.precio_costo * (1 + @m / 100.0) THEN 1 ELSE 0 END AS BIT) AS cubre_costo
    FROM dbo.Producto p
    WHERE p.estado = N'Habilitado' AND p.precio_costo > 0 AND (@solo_problemas = 0 OR p.precio_venta < p.precio_costo * (1 + @m / 100.0))
    ORDER BY p.nombre;
END;
GO
-- CU-10
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Asociar @id_producto INT, @tipo NVARCHAR(20), @codigo NVARCHAR(60), @presentacion NVARCHAR(100) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto) THROW 50001, N'El producto no existe.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @codigo) THROW 50001, N'Ese código ya está asociado a un producto.', 1;
    INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) VALUES (@tipo,@codigo,@presentacion,@id_producto);
    SELECT SCOPE_IDENTITY() AS id_codigo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Reemplazar @id_codigo INT, @nuevo_codigo NVARCHAR(60), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @nuevo_codigo) THROW 50001, N'El nuevo código ya está asociado a un producto.', 1;
    BEGIN TRAN;
        INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) SELECT tipo,@nuevo_codigo,presentacion,id_producto FROM dbo.CodigoProducto WHERE id_codigo = @id_codigo;
        IF @@ROWCOUNT = 0 THROW 50001, N'El código a reemplazar no existe.', 1;
        DECLARE @nuevo INT = SCOPE_IDENTITY();
        UPDATE dbo.CodigoProducto SET activo = 0 WHERE id_codigo = @id_codigo;
    COMMIT;
    SELECT @nuevo AS id_codigo;
END;
GO
-- CU-11
CREATE OR ALTER PROCEDURE dbo.usp_Producto_GenerarQRInterno @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto) THROW 50001, N'El producto no existe.', 1;
    DECLARE @codigo NVARCHAR(60) = N'FM-' + RIGHT(N'000000' + CAST(@id_producto AS NVARCHAR(10)), 6);
    IF NOT EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @codigo)
        INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) VALUES (N'QR interno',@codigo,NULL,@id_producto);
    SELECT @codigo AS codigo;
END;
GO

/* ================= PROVEEDORES Y CLIENTES ================= */
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Registrar @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    INSERT dbo.Proveedor(nombre,nit) VALUES (@nombre,@nit);
    SELECT SCOPE_IDENTITY() AS id_proveedor;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Modificar @id_proveedor INT, @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit AND id_proveedor <> @id_proveedor) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    UPDATE dbo.Proveedor SET nombre = @nombre, nit = @nit WHERE id_proveedor = @id_proveedor;
    IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Deshabilitar @id_proveedor INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    UPDATE dbo.Proveedor SET estado = N'Deshabilitado' WHERE id_proveedor = @id_proveedor;
    IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Listar @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar proveedores.', 1; SELECT id_proveedor, nombre, nit, estado FROM dbo.Proveedor WHERE @solo_habilitados = 0 OR estado = N'Habilitado' ORDER BY nombre; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_ConsultarSaldo @id_proveedor INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar proveedores.', 1;
    -- incluye lo que se le debe por compras y por costos adicionales que él cobra (por ejemplo, un transportista)
    SELECT p.id_proveedor, p.nombre,
           COALESCE((SELECT SUM(c.saldo_por_pagar) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada'),0)
         + COALESCE((SELECT SUM(x.saldo_por_pagar) FROM dbo.CostoAdicional x WHERE x.id_proveedor = p.id_proveedor AND x.cobrado_por = N'Tercero'),0) AS saldo_por_pagar,
           (SELECT COUNT(*) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada') AS compras
    FROM dbo.Proveedor p WHERE p.id_proveedor = @id_proveedor;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Registrar @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2) = 0, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    INSERT dbo.Cliente(nombre,documento,limite_credito) VALUES (@nombre,@documento,COALESCE(@limite_credito,0));
    SELECT SCOPE_IDENTITY() AS id_cliente;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Modificar @id_cliente INT, @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento AND id_cliente <> @id_cliente) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    UPDATE dbo.Cliente SET nombre = @nombre, documento = @documento, limite_credito = COALESCE(@limite_credito,0) WHERE id_cliente = @id_cliente;
    IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Deshabilitar @id_cliente INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    UPDATE dbo.Cliente SET estado = N'Deshabilitado' WHERE id_cliente = @id_cliente;
    IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Listar @solo_habilitados BIT = 1, @texto NVARCHAR(120) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    SELECT id_cliente, nombre, documento, limite_credito, estado FROM dbo.Cliente
    WHERE (@solo_habilitados = 0 OR estado = N'Habilitado') AND (@texto IS NULL OR nombre LIKE N'%' + @texto + N'%' OR documento = @texto) ORDER BY nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_ConsultarSaldo @id_cliente INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    SELECT c.id_cliente, c.nombre, c.limite_credito, COALESCE(SUM(x.saldo),0) AS saldo_adeudado, c.limite_credito - COALESCE(SUM(x.saldo),0) AS credito_disponible
    FROM dbo.Cliente c LEFT JOIN dbo.CuentaPorCobrar x ON x.id_cliente = c.id_cliente AND x.estado <> N'Pagada'
    WHERE c.id_cliente = @id_cliente GROUP BY c.id_cliente, c.nombre, c.limite_credito;
END;
GO
