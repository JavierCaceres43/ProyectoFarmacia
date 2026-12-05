/* =====================================================================
   FARMACIA MAMAN - Prueba VEN-03 (usp_Venta_Detalle_Listar)
   Requiere una base con datos de prueba (rebuild.ps1 -ConPrueba).

   Casos:
     1. Venta confirmada existente -> devuelve líneas con id_detalle y
        cantidad_disponible > 0 en al menos una de ellas.
     2. Venta inexistente -> 0 filas.
     3. Usuario sin permisos -> 50003 con el mensaje esperado.

   Todo dentro de BEGIN TRAN ... ROLLBACK. CATCH interno solo captura
   número y mensaje; el CATCH externo revierte y relanza.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @id_venta INT, @n INT, @msg NVARCHAR(400);

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ VEN-03: no existe el usuario admin.', 1;
    SET @id_venta = (SELECT TOP 1 id_venta FROM dbo.Venta WHERE estado = N'Confirmada' ORDER BY id_venta);
    IF @id_venta IS NULL THROW 51000, N'FALLÓ VEN-03: ejecute rebuild.ps1 -ConPrueba.', 1;

    /* ---------- Caso 1: venta confirmada -> líneas con id_detalle ---------- */
    BEGIN TRAN;
        CREATE TABLE #det1(id_detalle INT, id_producto INT, producto NVARCHAR(150) COLLATE DATABASE_DEFAULT,
                           cantidad INT, cantidad_disponible INT, subtotal DECIMAL(14,2));
        INSERT #det1 EXEC dbo.usp_Venta_Detalle_Listar @id_venta = @id_venta, @id_usuario_consulta = @admin;
        IF NOT EXISTS (SELECT 1 FROM #det1 WHERE id_detalle > 0)
            THROW 51000, N'FALLÓ VEN-03 1a: debía devolver líneas con id_detalle.', 1;
        IF NOT EXISTS (SELECT 1 FROM #det1 WHERE cantidad_disponible > 0)
            THROW 51000, N'FALLÓ VEN-03 1b: debía haber cantidad disponible para devolver.', 1;
    ROLLBACK;

    /* ---------- Caso 2: venta inexistente -> 0 filas ---------- */
    BEGIN TRAN;
        CREATE TABLE #det2(id_detalle INT, id_producto INT, producto NVARCHAR(150) COLLATE DATABASE_DEFAULT,
                           cantidad INT, cantidad_disponible INT, subtotal DECIMAL(14,2));
        INSERT #det2 EXEC dbo.usp_Venta_Detalle_Listar @id_venta = -1, @id_usuario_consulta = @admin;
        IF EXISTS (SELECT 1 FROM #det2)
            THROW 51000, N'FALLÓ VEN-03 2a: una venta inexistente no debía devolver líneas.', 1;
    ROLLBACK;

    /* ---------- Caso 3: usuario sin permisos -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Venta_Detalle_Listar @id_venta = @id_venta, @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH
            SET @n = ERROR_NUMBER();
            SET @msg = ERROR_MESSAGE();
            IF XACT_STATE() <> 0 ROLLBACK;
        END CATCH
        IF @n <> 50003
            THROW 51000, N'FALLÓ VEN-03 3a: debía fallar con 50003.', 1;
        IF ISNULL(@msg, N'') <> N'No tiene permiso para consultar el detalle de ventas.'
            THROW 51000, N'FALLÓ VEN-03 3b: el mensaje de permiso no es el esperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS VEN-03';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO