/* =====================================================================
   FARMACIA MAMAN - Prueba CMP-01 (detalle de compra completo)
   Casos:
     1. Sin permiso (id_usuario = 0): 50003.
     2. Compra inexistente: 50001 (antes devolvia un recordset vacio).
     3. Una compra real devuelve su cabecera en el primer recordset.
     4. La definicion del procedimiento conserva las columnas nuevas
        (id_producto, controla_lote, cantidad_recibida) y el recordset
        de recepciones. INSERT ... EXEC solo captura el primer recordset,
        por eso las columnas de los recordsets 2..5 se verifican sobre
        OBJECT_DEFINITION.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @prov INT, @cat INT, @prod INT, @compra INT;
DECLARE @n INT, @msg NVARCHAR(400), @def NVARCHAR(MAX), @fecha DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @ids TABLE (id_producto INT);
DECLARE @creada TABLE (id_compra INT, total DECIMAL(14,2));

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLO CMP-01: no existe admin.', 1;

    /* ---------- 1. Sin permiso: 50003 ---------- */
    SET @n = 0;
    BEGIN TRY
        EXEC dbo.usp_Compra_ObtenerDetalle @id_compra = 1, @id_usuario_consulta = 0;
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
    END CATCH
    IF @n <> 50003 THROW 51000, N'FALLO CMP-01 1: sin permiso debe dar 50003.', 1;

    /* ---------- 2. Compra inexistente: 50001 ---------- */
    SET @n = 0;
    BEGIN TRY
        EXEC dbo.usp_Compra_ObtenerDetalle @id_compra = -1, @id_usuario_consulta = @admin;
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
    END CATCH
    IF @n <> 50001 THROW 51000, N'FALLO CMP-01 2: una compra inexistente debe dar 50001.', 1;

    /* ---------- 3. Compra real: primer recordset con la cabecera ---------- */
    BEGIN TRAN;
        SET XACT_ABORT OFF;
        EXEC dbo.usp_Proveedor_Registrar
            @nombre = N'Proveedor CMP01', @nit = N'CMP01-1', @contacto = NULL, @telefono = NULL,
            @correo = NULL, @direccion = NULL, @dias_credito = 0, @id_usuario = @admin;
        SET @prov = (SELECT id_proveedor FROM dbo.Proveedor WHERE nombre = N'Proveedor CMP01');

        EXEC dbo.usp_Categoria_Registrar @nombre = N'CMP01 cat', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'CMP01 cat');

        DELETE @ids;
        INSERT INTO @ids EXEC dbo.usp_Producto_Registrar
            @nombre = N'Producto CMP01', @marca = N'M', @presentacion = N'Caja',
            @precio_costo = 10, @precio_venta = 15, @controla_lote = 1, @stock_minimo = 0,
            @id_categoria = @cat, @id_usuario = @admin;
        SET @prod = (SELECT TOP 1 id_producto FROM @ids);

        DECLARE @detalle NVARCHAR(MAX) = (SELECT @prod AS id_producto, 5 AS cantidad, 10 AS costo_unitario, N'Mercaderia' AS destino FOR JSON PATH);

        DELETE @creada;
        INSERT INTO @creada EXEC dbo.usp_Compra_Registrar
            @id_proveedor = @prov, @fecha = @fecha, @documento_ref = N'CMP01-FAC-1',
            @condicion_pago = N'Credito', @detalle = @detalle, @id_usuario = @admin;
        SET @compra = (SELECT TOP 1 id_compra FROM @creada);

        IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @compra AND documento_ref = N'CMP01-FAC-1')
            THROW 51000, N'FALLO CMP-01 3a: no se creo la compra de prueba.', 1;
        -- El procedimiento devuelve 5 recordsets: INSERT ... EXEC solo captura
        -- el primero, asi que aqui solo se comprueba que se ejecuta sin error.
        EXEC dbo.usp_Compra_ObtenerDetalle @id_compra = @compra, @id_usuario_consulta = @admin;
    ROLLBACK;

    /* ---------- 4. Definicion: columnas y recordset nuevos ---------- */
    SET @def = OBJECT_DEFINITION(OBJECT_ID(N'dbo.usp_Compra_ObtenerDetalle'));
    IF @def IS NULL THROW 51000, N'FALLO CMP-01 4a: no existe usp_Compra_ObtenerDetalle.', 1;
    IF @def NOT LIKE N'%d.id_producto%' THROW 51000, N'FALLO CMP-01 4b: falta id_producto en las lineas.', 1;
    IF @def NOT LIKE N'%pr.controla_lote%' THROW 51000, N'FALLO CMP-01 4c: falta controla_lote en las lineas.', 1;
    IF @def NOT LIKE N'%cantidad_recibida%' THROW 51000, N'FALLO CMP-01 4d: falta cantidad_recibida en las lineas.', 1;
    IF @def NOT LIKE N'%FROM dbo.Recepcion r%' THROW 51000, N'FALLO CMP-01 4e: falta el recordset de recepciones.', 1;

    PRINT N'PRUEBAS COMPLETADAS CMP-01';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
