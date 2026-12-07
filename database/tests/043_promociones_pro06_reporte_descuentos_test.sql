/* =====================================================================
   FARMACIA MAMAN - Prueba PRO-06 (usp_Promocion_ReporteDescuentos)

   El reporte agrupaba por NOMBRE y no por id, y no comparaba con el
   periodo anterior. Se corrige la agrupacion por id_promocion /
   id_producto y se agrega el comparativo contra un periodo anterior
   de igual duracion. Misma firma.

   Casos:
     1. Promocion con venta en el periodo actual: 1 fila con
        id_promocion / id_producto / promocion / producto / marca /
        presentacion; unidades, descuento_promocion, ventas_netas,
        descuento_total correctos; periodo anterior vacio.
     2. Venta en el periodo anterior: unidades_anterior y
        ventas_netas_anterior correctos; variacion_unidades_pct y
        variacion_ventas_pct (+100.00); longitud del periodo previo
        igual a la del actual.
     3. Dos productos con el mismo nombre y distinta presentacion:
        2 filas (antes se sumaban en una); cada una con sus unidades.
     4. Rango sin movimientos -> 0 filas.
     5. @id_promocion filtra: solo la promocion pedida.
     6. Fechas invalidas (@desde > @hasta) -> 50001, mensaje exacto.
     7. Usuario sin REPORTES_VER -> 50003, mensaje exacto.
     8. Venta sin descuento en el rango no cuenta; periodo anterior
        solo suma ventas con descuento.

   Cada caso que falla va en su propio BEGIN TRAN con el ROLLBACK
   fuera del CATCH. Todo ocurre dentro de transacciones que se
   revierten: no deja datos. Los CATCH internos solo capturan numero
   y mensaje; el CATCH exterior revierte y relanza. SET XACT_ABORT OFF.
   Columnas de texto en tablas temporales con COLLATE DATABASE_DEFAULT.
   Sin % en los mensajes. UTF-8 con BOM.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
DECLARE @rolPersonal INT = (SELECT id_rol FROM dbo.Rol WHERE nombre = N'Personal de atención');
IF @admin IS NULL THROW 51000, N'FALLÓ PRO-06: no existe el usuario admin.', 1;

DECLARE @hoy DATE, @ini DATE, @fin DATE;
DECLARE @cat INT, @p1 INT, @p2 INT, @camp INT, @promo INT, @promo2 INT;
DECLARE @j NVARCHAR(MAX), @vend INT, @caja INT, @ses INT, @venta INT;
DECLARE @n INT, @msg NVARCHAR(400), @cnt INT;
DECLARE @monto DECIMAL(12,2); DECLARE @medio INT;

DECLARE @desde DATE, @hasta DATE;

CREATE TABLE #r (
    id_promocion INT NULL,
    promocion NVARCHAR(100) COLLATE DATABASE_DEFAULT NULL,
    id_producto INT NULL,
    producto NVARCHAR(300) COLLATE DATABASE_DEFAULT NULL,
    marca NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    presentacion NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    unidades INT NULL,
    descuento_promocion DECIMAL(12,2) NULL,
    descuento_manual DECIMAL(12,2) NULL,
    descuento_total DECIMAL(12,2) NULL,
    ventas_netas DECIMAL(12,2) NULL,
    unidades_anterior INT NULL,
    ventas_netas_anterior DECIMAL(12,2) NULL,
    variacion_unidades_pct DECIMAL(9,2) NULL,
    variacion_ventas_pct DECIMAL(9,2) NULL
);

SET @hoy = CAST(SYSDATETIME() AS DATE);
SET @ini = DATEADD(DAY,-1,@hoy);
SET @fin = DATEADD(DAY,30,@hoy);
SET @medio = (SELECT id_medio FROM dbo.MedioPago WHERE nombre = N'Efectivo');

BEGIN TRY
    /* ---------- Caso 1: periodo actual con venta con promoción ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO06 cat1', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO06 cat1');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 P1', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 P1');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p1, N'PRO06-L1', 100);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO06 camp1', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO06 camp1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO06 promo1',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO06 promo1');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO06 vend1', @usuario = N'pro06_vend1',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro06_vend1');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO06 caja1', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO06 caja1');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":2}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;

        SET @desde = DATEADD(DAY,-3,@hoy); SET @hasta = @hoy;
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #r WHERE id_promocion = @promo AND id_producto = @p1) <> 1
            THROW 51000, N'FALLÓ PRO-06 1a: se esperaba 1 fila para la promoción/producto.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo AND id_producto = @p1
                       AND promocion = N'PRO06 promo1' AND producto = N'PRO06 P1'
                       AND marca = N'Marca' AND presentacion = N'U')
            THROW 51000, N'FALLÓ PRO-06 1b: ids, nombre, marca o presentación incorrectos.', 1;
        IF (SELECT unidades FROM #r WHERE id_promocion = @promo AND id_producto = @p1) <> 2
            THROW 51000, N'FALLÓ PRO-06 1c: unidades incorrectas.', 1;
        IF (SELECT descuento_promocion FROM #r WHERE id_promocion = @promo AND id_producto = @p1) <> 20.00
            THROW 51000, N'FALLÓ PRO-06 1d: descuento_promocion incorrecto.', 1;
        IF (SELECT ventas_netas FROM #r WHERE id_promocion = @promo AND id_producto = @p1) <> 180.00
            THROW 51000, N'FALLÓ PRO-06 1e: ventas_netas incorrectas.', 1;
        IF (SELECT descuento_total FROM #r WHERE id_promocion = @promo AND id_producto = @p1) <> 20.00
            THROW 51000, N'FALLÓ PRO-06 1f: descuento_total incorrecto.', 1;
        IF EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo AND id_producto = @p1
                   AND (unidades_anterior IS NOT NULL OR ventas_netas_anterior IS NOT NULL
                        OR variacion_unidades_pct IS NOT NULL OR variacion_ventas_pct IS NOT NULL))
            THROW 51000, N'FALLÓ PRO-06 1g: periodo anterior vacío debía ser NULL.', 1;
    ROLLBACK;

    /* ---------- Caso 2: comparativo contra periodo anterior de igual duración ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO06 cat2', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO06 cat2');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 P2', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 P2');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p1, N'PRO06-L2', 100);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO06 camp2', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO06 camp2');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO06 promo2',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO06 promo2');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO06 vend2', @usuario = N'pro06_vend2',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro06_vend2');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO06 caja2', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO06 caja2');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');

        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":2}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);   -- periodo actual (hoy)
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":1}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @n = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);       -- periodo anterior
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @n);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @n, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @n, @id_usuario = @vend;
        UPDATE dbo.Venta SET fecha = DATEADD(DAY,-1,fecha) WHERE id_venta = @n;        -- ayer = periodo anterior

        SET @desde = @hoy; SET @hasta = @hoy;    -- periodo actual de 1 dia; anterior = ayer
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_promocion = @promo, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #r) <> 1
            THROW 51000, N'FALLÓ PRO-06 2a: se esperaba 1 fila.', 1;
        IF (SELECT unidades FROM #r) <> 2 THROW 51000, N'FALLÓ PRO-06 2b: unidades del periodo actual.', 1;
        IF (SELECT ventas_netas FROM #r) <> 180.00 THROW 51000, N'FALLÓ PRO-06 2c: ventas netas actuales.', 1;
        IF (SELECT unidades_anterior FROM #r) <> 1 THROW 51000, N'FALLÓ PRO-06 2d: unidades_anterior.', 1;
        IF (SELECT ventas_netas_anterior FROM #r) <> 90.00 THROW 51000, N'FALLÓ PRO-06 2e: ventas_netas_anterior.', 1;
        IF (SELECT variacion_unidades_pct FROM #r) <> 100.00
            THROW 51000, N'FALLÓ PRO-06 2f: variacion_unidades_pct debía ser +100.00.', 1;
        IF (SELECT variacion_ventas_pct FROM #r) <> 100.00
            THROW 51000, N'FALLÓ PRO-06 2g: variacion_ventas_pct debía ser +100.00.', 1;
    ROLLBACK;

    /* ---------- Caso 3: mismo nombre, distinta presentación = 2 filas ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO06 cat3', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO06 cat3');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 mismo', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 mismo' AND presentacion = N'U');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 mismo', @marca = N'Marca', @presentacion = N'B',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p2 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 mismo' AND presentacion = N'B');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p1, N'PRO06-L3a', 100);
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p2, N'PRO06-L3b', 100);
        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO06 camp3', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO06 camp3');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO06 promo3',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO06 promo3');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false},{"id_producto":', @p2, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO06 vend3', @usuario = N'pro06_vend3',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro06_vend3');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO06 caja3', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO06 caja3');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":1},{"id_producto":', @p2, N',"cantidad":1}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;

        SET @desde = @hoy; SET @hasta = @hoy;
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_promocion = @promo, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #r WHERE producto = N'PRO06 mismo') <> 2
            THROW 51000, N'FALLÓ PRO-06 3a: productos con mismo nombre debían ser 2 filas.', 1;
        IF (SELECT COUNT(DISTINCT id_producto) FROM #r WHERE producto = N'PRO06 mismo') <> 2
            THROW 51000, N'FALLÓ PRO-06 3b: ids de producto distintos.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_producto = @p1 AND presentacion = N'U' AND unidades = 1)
            THROW 51000, N'FALLÓ PRO-06 3c: fila de presentación U con 1 unidad.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_producto = @p2 AND presentacion = N'B' AND unidades = 1)
            THROW 51000, N'FALLÓ PRO-06 3d: fila de presentación B con 1 unidad.', 1;
    ROLLBACK;

    /* ---------- Caso 4: rango sin movimientos ---------- */
    BEGIN TRAN;
        SET @desde = DATEADD(DAY,-400,@hoy); SET @hasta = DATEADD(DAY,-300,@hoy);
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_usuario_consulta = @admin;
        IF (SELECT COUNT(*) FROM #r) <> 0 THROW 51000, N'FALLÓ PRO-06 4: rango sin movimientos debía dar 0 filas.', 1;
    ROLLBACK;

    /* ---------- Caso 5: @id_promocion filtra ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO06 cat5', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO06 cat5');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 P5a', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 P5a');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 P5b', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p2 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 P5b');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p1, N'PRO06-L5a', 100);
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p2, N'PRO06-L5b', 100);

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO06 ca1', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO06 ca1');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO06 promo1',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO06 promo1' AND id_campana = @camp);
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Campana_Registrar @nombre = N'PRO06 ca2', @tipo = N'Descuento',
             @fecha_inicio = @ini, @fecha_fin = @fin, @id_usuario = @admin;
        SET @camp = (SELECT id_campana FROM dbo.Campana WHERE nombre = N'PRO06 ca2');
        EXEC dbo.usp_Promocion_Registrar @id_campana = @camp, @nombre = N'PRO06 promo2b',
             @tipo_descuento = N'Porcentaje', @valor = 10, @id_usuario = @admin;
        SET @promo2 = (SELECT id_promocion FROM dbo.Promocion WHERE nombre = N'PRO06 promo2b');
        SET @j = CONCAT(N'[{"id_producto":', @p2, N',"excluido":false}]');
        EXEC dbo.usp_Promocion_AsignarProductos @id_promocion = @promo2, @productos = @j, @id_usuario = @admin;
        EXEC dbo.usp_Campana_Activar @id_campana = @camp, @id_usuario = @admin;

        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO06 vend5', @usuario = N'pro06_vend5',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro06_vend5');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO06 caja5', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO06 caja5');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');

        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":1}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;
        SET @j = CONCAT(N'[{"id_producto":', @p2, N',"cantidad":1}]');
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;

        SET @desde = @hoy; SET @hasta = @hoy;
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_promocion = @promo, @id_usuario_consulta = @admin;

        IF (SELECT COUNT(*) FROM #r) <> 1 THROW 51000, N'FALLÓ PRO-06 5a: filtrar por promoción debía dar 1 fila.', 1;
        IF NOT EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo AND id_producto = @p1)
            THROW 51000, N'FALLÓ PRO-06 5b: fila incorrecta.', 1;
        IF EXISTS (SELECT 1 FROM #r WHERE id_promocion = @promo2) THROW 51000, N'FALLÓ PRO-06 5c: no debía aparecer otra promoción.', 1;
    ROLLBACK;

    /* ---------- Caso 6: fechas invalidas -> 50001 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        SET @desde = @hoy; SET @hasta = DATEADD(DAY,-1,@hoy);
        BEGIN TRY
            EXEC dbo.usp_Promocion_ReporteDescuentos
                 @desde = @desde, @hasta = @hasta, @id_usuario_consulta = @admin;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50001 THROW 51000, N'FALLÓ PRO-06 6a: fechas invalidas debían fallar con 50001.', 1;
        IF @msg <> N'El rango de fechas no es válido.' THROW 51000, N'FALLÓ PRO-06 6b: el mensaje no es el esperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 7: usuario sin REPORTES_VER -> 50003 ---------- */
    BEGIN TRAN;
        SET @n = 0; SET @msg = NULL;
        BEGIN TRY
            EXEC dbo.usp_Promocion_ReporteDescuentos
                 @desde = @hoy, @hasta = @hoy, @id_usuario_consulta = 0;
        END TRY
        BEGIN CATCH SET @n = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH

        IF @n <> 50003 THROW 51000, N'FALLÓ PRO-06 7a: usuario sin permiso debía fallar con 50003.', 1;
        IF @msg <> N'No tiene permiso para ver reportes.' THROW 51000, N'FALLÓ PRO-06 7b: el mensaje no es el esperado.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    /* ---------- Caso 8: ventas sin descuento no cuentan ---------- */
    BEGIN TRAN;
        EXEC dbo.usp_Categoria_Registrar @nombre = N'PRO06 cat8', @id_usuario = @admin;
        SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'PRO06 cat8');
        EXEC dbo.usp_Producto_Registrar @nombre = N'PRO06 P8', @marca = N'Marca', @presentacion = N'U',
             @precio_costo = 20, @precio_venta = 100, @controla_lote = 0, @stock_minimo = 0,
             @id_categoria = @cat, @id_usuario = @admin;
        SET @p1 = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'PRO06 P8');
        INSERT dbo.Lote(id_producto, numero_lote, cantidad) VALUES (@p1, N'PRO06-L8', 100);
        EXEC dbo.usp_Usuario_Registrar @nombre = N'PRO06 vend8', @usuario = N'pro06_vend8',
             @contrasena_cifrada = N'HASH_DE_PRUEBA', @id_rol = @rolPersonal, @id_usuario_admin = @admin;
        SET @vend = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'pro06_vend8');
        EXEC dbo.usp_Caja_Registrar @nombre = N'PRO06 caja8', @id_usuario = @admin;
        SET @caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'PRO06 caja8');
        EXEC dbo.usp_SesionCaja_Abrir @id_caja = @caja, @saldo_inicial = 0, @id_usuario = @vend;
        SET @ses = (SELECT id_sesion FROM dbo.SesionCaja WHERE id_usuario = @vend AND estado = N'Abierta');
        SET @j = CONCAT(N'[{"id_producto":', @p1, N',"cantidad":1}]');   -- sin promoción, sin descuento manual
        EXEC dbo.usp_Venta_Registrar @id_usuario = @vend, @id_sesion = @ses, @detalle = @j;
        SET @venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_usuario = @vend);
        SET @monto = (SELECT total FROM dbo.Venta WHERE id_venta = @venta);
        EXEC dbo.usp_Cobro_Registrar @id_venta = @venta, @id_medio = @medio, @monto = @monto, @id_usuario = @vend;
        EXEC dbo.usp_Venta_Confirmar @id_venta = @venta, @id_usuario = @vend;

        SET @desde = DATEADD(DAY,-1,@hoy); SET @hasta = @hoy;
        DELETE FROM #r;
        INSERT INTO #r EXEC dbo.usp_Promocion_ReporteDescuentos
             @desde = @desde, @hasta = @hasta, @id_usuario_consulta = @admin;
        IF EXISTS (SELECT 1 FROM #r WHERE id_producto = @p1)
            THROW 51000, N'FALLÓ PRO-06 8a: venta sin descuento no debía contar.', 1;
    IF @@TRANCOUNT > 0 ROLLBACK;

    PRINT N'PRUEBAS COMPLETADAS PRO-06';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
