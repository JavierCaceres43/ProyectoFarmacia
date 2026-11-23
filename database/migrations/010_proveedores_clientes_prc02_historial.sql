USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Registrar @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    DECLARE @id_proveedor INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Proveedor(nombre,nit) VALUES (@nombre,@nit);
        SET @id_proveedor = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': ', @nombre, N' (NIT ', @nit, N')'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor registrado', @referencia;
    COMMIT;
    SELECT @id_proveedor AS id_proveedor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Modificar @id_proveedor INT, @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit AND id_proveedor <> @id_proveedor) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    DECLARE @nombre_anterior NVARCHAR(120), @nit_anterior NVARCHAR(20), @referencia NVARCHAR(200);
    SELECT @nombre_anterior = nombre, @nit_anterior = nit FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor;
    BEGIN TRAN;
        UPDATE dbo.Proveedor SET nombre = @nombre, nit = @nit WHERE id_proveedor = @id_proveedor;
        IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': ', @nombre_anterior, N' -> ', @nombre, N', NIT ', @nit_anterior, N' -> ', @nit), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor modificado', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Deshabilitar @id_proveedor INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Proveedor SET estado = N'Deshabilitado' WHERE id_proveedor = @id_proveedor;
        IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Proveedor ', @id_proveedor, N': deshabilitado'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Proveedores', N'Proveedor deshabilitado', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Registrar @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2) = 0, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    DECLARE @id_cliente INT, @referencia NVARCHAR(200);
    BEGIN TRAN;
        INSERT dbo.Cliente(nombre,documento,limite_credito) VALUES (@nombre,@documento,COALESCE(@limite_credito,0));
        SET @id_cliente = SCOPE_IDENTITY();
        SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre, N' (doc ', @documento, N', límite ', COALESCE(@limite_credito,0), N')'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente registrado', @referencia;
    COMMIT;
    SELECT @id_cliente AS id_cliente;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Modificar @id_cliente INT, @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento AND id_cliente <> @id_cliente) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    DECLARE @nombre_anterior NVARCHAR(120), @documento_anterior NVARCHAR(20), @limite_anterior DECIMAL(12,2), @referencia NVARCHAR(200);
    SELECT @nombre_anterior = nombre, @documento_anterior = documento, @limite_anterior = limite_credito FROM dbo.Cliente WHERE id_cliente = @id_cliente;
    BEGIN TRAN;
        UPDATE dbo.Cliente SET nombre = @nombre, documento = @documento, limite_credito = COALESCE(@limite_credito,0) WHERE id_cliente = @id_cliente;
        IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
        IF COALESCE(@limite_credito,0) <> @limite_anterior
            SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre_anterior, N' -> ', @nombre, N', doc ', @documento_anterior, N' -> ', @documento, N', límite ', @limite_anterior, N' -> ', COALESCE(@limite_credito,0)), 200);
        ELSE
            SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': ', @nombre_anterior, N' -> ', @nombre, N', doc ', @documento_anterior, N' -> ', @documento), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente modificado', @referencia;
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Deshabilitar @id_cliente INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    DECLARE @referencia NVARCHAR(200);
    BEGIN TRAN;
        UPDATE dbo.Cliente SET estado = N'Deshabilitado' WHERE id_cliente = @id_cliente;
        IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
        SET @referencia = LEFT(CONCAT(N'Cliente ', @id_cliente, N': deshabilitado'), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Clientes', N'Cliente deshabilitado', @referencia;
    COMMIT;
END;
GO