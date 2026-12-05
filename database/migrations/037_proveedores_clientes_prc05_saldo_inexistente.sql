USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

/* =====================================================================
   PRC-05 - Consultas de saldo devuelven vacio si el id no existe
   usp_Proveedor_ConsultarSaldo y usp_Cliente_ConsultarSaldo verifican
   que el id exista y lanzan 50001 con el mensaje del resto del sistema.
   No cambia la firma ni los permisos (AGENTS.md regla 2).
   ===================================================================== */

CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_ConsultarSaldo @id_proveedor INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar proveedores.', 1;
    -- PRC-05: un id inexistente ya no devuelve un resultado vacio.
    IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor)
        THROW 50001, N'El proveedor no existe.', 1;
    -- incluye lo que se le debe por compras y por costos adicionales que él cobra (por ejemplo, un transportista)
    SELECT p.id_proveedor, p.nombre,
           COALESCE((SELECT SUM(c.saldo_por_pagar) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada'),0)
         + COALESCE((SELECT SUM(x.saldo_por_pagar) FROM dbo.CostoAdicional x WHERE x.id_proveedor = p.id_proveedor AND x.cobrado_por = N'Tercero'),0) AS saldo_por_pagar,
           (SELECT COUNT(*) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada') AS compras
    FROM dbo.Proveedor p WHERE p.id_proveedor = @id_proveedor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_Cliente_ConsultarSaldo @id_cliente INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    -- PRC-05: un id inexistente ya no devuelve un resultado vacio.
    IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente)
        THROW 50001, N'El cliente no existe.', 1;
    SELECT c.id_cliente, c.nombre, c.limite_credito, COALESCE(SUM(x.saldo),0) AS saldo_adeudado, c.limite_credito - COALESCE(SUM(x.saldo),0) AS credito_disponible
    FROM dbo.Cliente c LEFT JOIN dbo.CuentaPorCobrar x ON x.id_cliente = c.id_cliente AND x.estado <> N'Pagada'
    WHERE c.id_cliente = @id_cliente GROUP BY c.id_cliente, c.nombre, c.limite_credito;
END;
GO
