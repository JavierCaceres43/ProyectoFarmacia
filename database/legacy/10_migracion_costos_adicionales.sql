/* =====================================================================
   FARMACIA MAMAN - Script 10: migración para bases ya instaladas (costos adicionales según quién cobra)
   Úselo SOLO si ya creó la base con una versión anterior de los scripts. En una instalación nueva no hace falta.
   Después de ejecutarlo, vuelva a ejecutar los scripts 03, 04, 05 y 06 (CREATE OR ALTER).
   ===================================================================== */
USE FarmaciaMaman;
GO
/* ---- CostoAdicional: quién cobra, deuda con el tercero y pago propio ---- */
IF COL_LENGTH('dbo.CostoAdicional','cobrado_por') IS NULL
    ALTER TABLE dbo.CostoAdicional ADD
        cobrado_por NVARCHAR(10) NOT NULL CONSTRAINT DF_Costo_cobrado DEFAULT N'Proveedor',
        id_proveedor INT NULL,
        saldo_por_pagar DECIMAL(14,2) NOT NULL CONSTRAINT DF_Costo_saldo DEFAULT 0,
        id_medio INT NULL,
        id_movimiento_caja INT NULL,
        respaldo NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Costo_cobrado')
    ALTER TABLE dbo.CostoAdicional ADD CONSTRAINT CK_Costo_cobrado CHECK (cobrado_por IN (N'Proveedor',N'Tercero',N'Propio'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Costo_coherencia')
    ALTER TABLE dbo.CostoAdicional ADD CONSTRAINT CK_Costo_coherencia CHECK (
           (cobrado_por = N'Proveedor' AND id_proveedor IS NULL AND id_medio IS NULL AND id_movimiento_caja IS NULL AND saldo_por_pagar = 0)
        OR (cobrado_por = N'Tercero'   AND id_proveedor IS NOT NULL AND id_medio IS NULL AND id_movimiento_caja IS NULL AND saldo_por_pagar BETWEEN 0 AND importe)
        OR (cobrado_por = N'Propio'    AND id_proveedor IS NULL AND id_medio IS NOT NULL AND saldo_por_pagar = 0));
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Costo_Proveedor')
    ALTER TABLE dbo.CostoAdicional ADD CONSTRAINT FK_Costo_Proveedor FOREIGN KEY (id_proveedor) REFERENCES dbo.Proveedor(id_proveedor);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Costo_Medio')
    ALTER TABLE dbo.CostoAdicional ADD CONSTRAINT FK_Costo_Medio FOREIGN KEY (id_medio) REFERENCES dbo.MedioPago(id_medio);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Costo_MovCaja')
    ALTER TABLE dbo.CostoAdicional ADD CONSTRAINT FK_Costo_MovCaja FOREIGN KEY (id_movimiento_caja) REFERENCES dbo.MovimientoCaja(id_movimiento);
GO
/* ---- PagoProveedor: puede pagar una compra o un costo adicional de un tercero ---- */
IF COL_LENGTH('dbo.PagoProveedor','id_costo') IS NULL
BEGIN
    ALTER TABLE dbo.PagoProveedor ALTER COLUMN id_compra INT NULL;
    ALTER TABLE dbo.PagoProveedor ADD id_costo INT NULL;
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Pago_destino')
    ALTER TABLE dbo.PagoProveedor ADD CONSTRAINT CK_Pago_destino CHECK ((id_compra IS NOT NULL AND id_costo IS NULL) OR (id_compra IS NULL AND id_costo IS NOT NULL));
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Pago_Costo')
    ALTER TABLE dbo.PagoProveedor ADD CONSTRAINT FK_Pago_Costo FOREIGN KEY (id_costo) REFERENCES dbo.CostoAdicional(id_costo);
GO
/* ---- Tipos de modelo contable y de origen de asiento ---- */
ALTER TABLE dbo.ModeloContable DROP CONSTRAINT CK_Modelo_tipo;
ALTER TABLE dbo.ModeloContable ADD CONSTRAINT CK_Modelo_tipo CHECK (tipo_operacion IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio'));
ALTER TABLE dbo.Asiento DROP CONSTRAINT CK_Asiento_origen;
ALTER TABLE dbo.Asiento ADD CONSTRAINT CK_Asiento_origen CHECK (tipo_origen IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'Reversion',N'Ajuste',N'CostoTercero',N'CostoPropio'));
GO
/* ---- Costo del producto con 4 decimales ---- */
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Producto_costo') ALTER TABLE dbo.Producto DROP CONSTRAINT CK_Producto_costo;
IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = N'DF_Producto_costo') ALTER TABLE dbo.Producto DROP CONSTRAINT DF_Producto_costo;
ALTER TABLE dbo.Producto ALTER COLUMN precio_costo DECIMAL(12,4) NOT NULL;
ALTER TABLE dbo.Producto ADD CONSTRAINT DF_Producto_costo DEFAULT 0 FOR precio_costo;
ALTER TABLE dbo.Producto ADD CONSTRAINT CK_Producto_costo CHECK (precio_costo >= 0);
GO
/* ---- Modelos contables nuevos y parámetro ---- */
INSERT dbo.ModeloContable(tipo_operacion,version,estado)
SELECT v.t, 1, N'Activo' FROM (VALUES (N'CostoTercero'),(N'CostoPropio')) v(t)
WHERE NOT EXISTS (SELECT 1 FROM dbo.ModeloContable m WHERE m.tipo_operacion = v.t AND m.version = 1);
INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base)
SELECT m.id_modelo, c.id_cuenta, v.lado, N'IMPORTE'
FROM (VALUES (N'CostoTercero',N'1.1.4','D'),(N'CostoTercero',N'2.1.1','H'),(N'CostoPropio',N'1.1.4','D'),(N'CostoPropio',N'','H')) v(op,cod,lado)
JOIN dbo.ModeloContable m ON m.tipo_operacion = v.op AND m.version = 1
LEFT JOIN dbo.CuentaContable c ON c.codigo = v.cod
WHERE NOT EXISTS (SELECT 1 FROM dbo.DetalleModeloContable d WHERE d.id_modelo = m.id_modelo);
IF NOT EXISTS (SELECT 1 FROM dbo.Parametro WHERE clave = N'MARGEN_MINIMO_PORC')
    INSERT dbo.Parametro(clave,valor,descripcion) VALUES (N'MARGEN_MINIMO_PORC',N'10',N'Margen mínimo sobre el costo: se avisa cuando el precio de venta no lo cubre');
GO
SELECT N'Migración de costos adicionales aplicada. Ahora vuelva a ejecutar los scripts 03 a 06.' AS resultado;
GO
