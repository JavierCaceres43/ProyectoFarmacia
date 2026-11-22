/* =====================================================================
   FARMACIA MAMAN - Script 09: migración para bases ya instaladas (reserva de stock)
   Úselo SOLO si ya creó la base con una versión anterior de los scripts 01 a 08.
   En una instalación nueva no hace falta: el script 01 ya trae estos cambios.
   Después de ejecutarlo, vuelva a ejecutar los scripts 03, 04, 05 y 06 (usan CREATE OR ALTER y se pueden repetir).
   ===================================================================== */
USE FarmaciaMaman;
GO
IF COL_LENGTH('dbo.Lote','cantidad_reservada') IS NULL
    ALTER TABLE dbo.Lote ADD cantidad_reservada INT NOT NULL CONSTRAINT DF_Lote_reservada DEFAULT 0;
GO
-- las ventas que ya estaban pendientes pasan a reservar sus unidades (solo si el lote las cubre)
UPDATE l SET cantidad_reservada = x.q
FROM dbo.Lote l
JOIN (SELECT d.id_lote, SUM(d.cantidad) AS q FROM dbo.DetalleVenta d
      JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Pendiente' GROUP BY d.id_lote) x ON x.id_lote = l.id_lote
WHERE x.q <= l.cantidad AND l.cantidad_reservada = 0;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Lote_reservada' AND parent_object_id = OBJECT_ID(N'dbo.Lote'))
    ALTER TABLE dbo.Lote ADD CONSTRAINT CK_Lote_reservada CHECK (cantidad_reservada >= 0 AND cantidad_reservada <= cantidad);
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Parametro WHERE clave = N'MINUTOS_RESERVA')
    INSERT dbo.Parametro(clave,valor,descripcion) VALUES (N'MINUTOS_RESERVA',N'30',N'Minutos que una venta pendiente sin cobros conserva las unidades reservadas antes de liberarse');
GO
SELECT N'Migración de reserva de stock aplicada. Ahora vuelva a ejecutar los scripts 03 a 06.' AS resultado;
GO
