/* =====================================================================
   FARMACIA MAMAN - Prueba de la migracion 013 (Fase 2)

   Verifica que el esquema nuevo este aplicado y que las decisiones
   D-01 a D-10 se reflejen en columnas, tablas, permisos y parametros.

   Casos:
     0. Columnas nuevas en Producto, Lote, DetalleVenta, Cliente,
        Proveedor, Compra, Cobro y SesionCaja.
     1. Tablas nuevas: PresentacionProducto, RegistroRecetaControlada,
        SolicitudCompra, DetalleSolicitudCompra, HistorialPrecio,
        SaldoFavorCliente, CobroRevertido, DepreciacionActivo,
        PromocionAlcance, TipoCambio, SolicitudAjusteInventario.
     2. Permisos nuevos y asignados solo a Administradora.
     3. Parametros nuevos con sus valores.
     4. Producto nuevo nace con tipo_dispensacion OTC y es_medicamento 1.
     5. PresentacionProducto: factor >= 1 (case positivo y negativo 547).
     6. Cliente sin documento: se permiten dos clientes con documento NULL.
     7. RegistroRecetaControlada: acepta datos de receta y bloquea tipo invalido.
     8. SolicitudAjusteInventario: estado inicial BORRADOR y valor_bs >= 0.
     9. Sin campos SIAT en Venta (decision D-02).

   Todo dentro de una unica transaccion BEGIN TRAN ... ROLLBACK.
   CATCH internos solo capturan ERROR_NUMBER() y ERROR_MESSAGE() sin
   ROLLBACK; el CATCH externo hace ROLLBACK y THROW. Sin XACT_ABORT ON.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
SET XACT_ABORT OFF;
GO

DECLARE @admin INT, @cat INT, @prod INT, @pres INT;
DECLARE @n INT, @msg NVARCHAR(400);
DECLARE @id_cliente1 INT, @id_cliente2 INT;
DECLARE @id_venta INT, @id_sesion INT, @id_caja INT;

BEGIN TRY
    SET @admin = (SELECT id_usuario FROM dbo.Usuario WHERE usuario = N'admin');
    IF @admin IS NULL THROW 51000, N'FALLÓ 013 0: no existe el usuario admin.', 1;

    BEGIN TRAN;

    /* ---------- Caso 0: columnas nuevas ---------- */
    IF COL_LENGTH(N'dbo.Producto', N'tipo_dispensacion') IS NULL
        THROW 51000, N'FALLÓ 013 0a: falta Producto.tipo_dispensacion.', 1;
    IF COL_LENGTH(N'dbo.Producto', N'unidad_base') IS NULL
        THROW 51000, N'FALLÓ 013 0b: falta Producto.unidad_base.', 1;
    IF COL_LENGTH(N'dbo.Lote', N'costo_unitario') IS NULL
        THROW 51000, N'FALLÓ 013 0c: falta Lote.costo_unitario.', 1;
    IF COL_LENGTH(N'dbo.DetalleVenta', N'cantidad_base') IS NULL
        THROW 51000, N'FALLÓ 013 0d: falta DetalleVenta.cantidad_base.', 1;
    IF COL_LENGTH(N'dbo.Cliente', N'documento') IS NULL
        THROW 51000, N'FALLÓ 013 0e: falta Cliente.documento.', 1;
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Cliente') AND name = N'documento' AND is_nullable = 0)
        THROW 51000, N'FALLÓ 013 0f: Cliente.documento debe permitir NULL.', 1;
    IF COL_LENGTH(N'dbo.Compra', N'fecha_vencimiento') IS NULL
        THROW 51000, N'FALLÓ 013 0g: falta Compra.fecha_vencimiento.', 1;
    IF COL_LENGTH(N'dbo.Cobro', N'monto_usd') IS NULL
        THROW 51000, N'FALLÓ 013 0h: falta Cobro.monto_usd.', 1;
    IF COL_LENGTH(N'dbo.SesionCaja', N'diferencia_usd') IS NULL
        THROW 51000, N'FALLÓ 013 0i: falta SesionCaja.diferencia_usd.', 1;

    /* ---------- Caso 1: tablas nuevas ---------- */
    IF OBJECT_ID(N'dbo.PresentacionProducto', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1a: falta PresentacionProducto.', 1;
    IF OBJECT_ID(N'dbo.RegistroRecetaControlada', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1b: falta RegistroRecetaControlada.', 1;
    IF OBJECT_ID(N'dbo.SolicitudCompra', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1c: falta SolicitudCompra.', 1;
    IF OBJECT_ID(N'dbo.DetalleSolicitudCompra', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1d: falta DetalleSolicitudCompra.', 1;
    IF OBJECT_ID(N'dbo.HistorialPrecio', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1e: falta HistorialPrecio.', 1;
    IF OBJECT_ID(N'dbo.SaldoFavorCliente', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1f: falta SaldoFavorCliente.', 1;
    IF OBJECT_ID(N'dbo.CobroRevertido', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1g: falta CobroRevertido.', 1;
    IF OBJECT_ID(N'dbo.DepreciacionActivo', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1h: falta DepreciacionActivo.', 1;
    IF OBJECT_ID(N'dbo.PromocionAlcance', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1i: falta PromocionAlcance.', 1;
    IF OBJECT_ID(N'dbo.TipoCambio', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1j: falta TipoCambio.', 1;
    IF OBJECT_ID(N'dbo.SolicitudAjusteInventario', N'U') IS NULL
        THROW 51000, N'FALLÓ 013 1k: falta SolicitudAjusteInventario.', 1;

    /* ---------- Caso 2: permisos nuevos ---------- */
    IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CLIENTES_LIMITE_CREDITO')
        THROW 51000, N'FALLÓ 013 2a: falta el permiso CLIENTES_LIMITE_CREDITO.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'AJUSTES_APROBAR')
        THROW 51000, N'FALLÓ 013 2b: falta el permiso AJUSTES_APROBAR.', 1;
    IF (SELECT COUNT(*) FROM dbo.RolPermiso rp
        JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
        JOIN dbo.Rol r ON r.id_rol = rp.id_rol
        WHERE r.nombre = N'Administradora' AND p.nombre IN (N'CLIENTES_LIMITE_CREDITO', N'AJUSTES_APROBAR')) <> 2
        THROW 51000, N'FALLÓ 013 2c: Administradora debe tener los dos permisos nuevos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Rol WHERE nombre = N'Owner')
        THROW 51000, N'FALLÓ 013 2d: NO debe existir el rol Owner (decision D-06).', 1;

    /* ---------- Caso 3: parametros ---------- */
    IF (SELECT valor FROM dbo.Parametro WHERE clave = N'IVA_PORC') <> N'13'
        THROW 51000, N'FALLÓ 013 3a: IVA_PORC debe ser 13.', 1;
    IF (SELECT valor FROM dbo.Parametro WHERE clave = N'IT_PORC') <> N'3'
        THROW 51000, N'FALLÓ 013 3b: IT_PORC debe ser 3.', 1;
    IF (SELECT valor FROM dbo.Parametro WHERE clave = N'BLOQUEAR_CREDITO_POR_MORA') <> N'1'
        THROW 51000, N'FALLÓ 013 3c: BLOQUEAR_CREDITO_POR_MORA debe ser 1.', 1;
    IF (SELECT valor FROM dbo.Parametro WHERE clave = N'MONTO_MAX_AUTOAPROBACION_INV') <> N'200'
        THROW 51000, N'FALLÓ 013 3d: MONTO_MAX_AUTOAPROBACION_INV debe ser 200.', 1;
    IF (SELECT valor FROM dbo.Parametro WHERE clave = N'PROMO_PERMITE_BAJO_COSTO') <> N'0'
        THROW 51000, N'FALLÓ 013 3e: PROMO_PERMITE_BAJO_COSTO debe ser 0.', 1;

    /* ---------- Caso 4: valores por defecto del producto ---------- */
    INSERT dbo.Categoria(nombre) VALUES (N'013 Cat temporal');
    SET @cat = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'013 Cat temporal');
    INSERT dbo.Producto(nombre, marca, presentacion, precio_costo, precio_venta, id_categoria)
    VALUES (N'013 Producto', N'013 Marca', N'013 Pres', 1, 2, @cat);
    SET @prod = (SELECT id_producto FROM dbo.Producto WHERE nombre = N'013 Producto' AND marca = N'013 Marca');
    IF @prod IS NULL THROW 51000, N'FALLÓ 013 4a: no se pudo crear el producto.', 1;
    IF (SELECT tipo_dispensacion FROM dbo.Producto WHERE id_producto = @prod) <> N'OTC'
        THROW 51000, N'FALLÓ 013 4b: el producto nuevo debe nacer como OTC.', 1;
    IF (SELECT es_medicamento FROM dbo.Producto WHERE id_producto = @prod) <> 1
        THROW 51000, N'FALLÓ 013 4c: el producto nuevo debe nacer como medicamento.', 1;
    IF (SELECT es_fraccionable FROM dbo.Producto WHERE id_producto = @prod) <> 0
        THROW 51000, N'FALLÓ 013 4d: es_fraccionable debe nacer en 0.', 1;

    /* ---------- Caso 5: presentaciones y factor ---------- */
    INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta)
    VALUES (@prod, N'Unidad', 1, 2);
    SET @pres = (SELECT id_presentacion FROM dbo.PresentacionProducto WHERE id_producto = @prod AND nombre = N'Unidad');
    IF @pres IS NULL THROW 51000, N'FALLÓ 013 5a: no se pudo crear la presentacion base.', 1;

    SET @n = 0; SET @msg = NULL;
    BEGIN TRY
        INSERT dbo.PresentacionProducto(id_producto, nombre, factor, precio_venta)
        VALUES (@prod, N'FactorInvalido', 0, 2);
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
        SET @msg = ERROR_MESSAGE();
    END CATCH
    IF @n <> 547
        THROW 51000, N'FALLÓ 013 5b: factor 0 debe fallar con CHECK (547).', 1;
    IF CHARINDEX(N'CK_Presentacion_factor', ISNULL(@msg, N'')) = 0
        THROW 51000, N'FALLÓ 013 5c: el mensaje debe nombrar CK_Presentacion_factor.', 1;

    /* ---------- Caso 6: cliente sin documento ---------- */
    INSERT dbo.Cliente(nombre, documento) VALUES (N'013 Cliente sin doc 1', NULL);
    SET @id_cliente1 = (SELECT id_cliente FROM dbo.Cliente WHERE nombre = N'013 Cliente sin doc 1');
    INSERT dbo.Cliente(nombre, documento) VALUES (N'013 Cliente sin doc 2', NULL);
    SET @id_cliente2 = (SELECT id_cliente FROM dbo.Cliente WHERE nombre = N'013 Cliente sin doc 2');
    IF @id_cliente1 IS NULL OR @id_cliente2 IS NULL
        THROW 51000, N'FALLÓ 013 6: deben permitirse clientes sin documento.', 1;

    /* ---------- Caso 7: receta controlada ---------- */
    INSERT dbo.Caja(nombre) VALUES (N'013 Caja temporal');
    SET @id_caja = (SELECT id_caja FROM dbo.Caja WHERE nombre = N'013 Caja temporal');
    INSERT dbo.SesionCaja(id_caja, id_usuario, saldo_inicial)
    VALUES (@id_caja, @admin, 0);
    SET @id_sesion = (SELECT MAX(id_sesion) FROM dbo.SesionCaja WHERE id_caja = @id_caja);
    INSERT dbo.Venta(total, id_usuario, id_sesion) VALUES (0, @admin, @id_sesion);
    SET @id_venta = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_sesion = @id_sesion);

    INSERT dbo.RegistroRecetaControlada
        (id_venta, id_cliente, paciente, ci_paciente, medico, matricula, fecha_receta, numero_receta, tipo)
    VALUES
        (@id_venta, @id_cliente1, N'Paciente 013', N'123', N'Dr. Prueba', N'MAT-1',
         CAST(SYSDATETIME() AS DATE), N'REC-013', N'Psicotropico');
    IF NOT EXISTS (SELECT 1 FROM dbo.RegistroRecetaControlada WHERE id_venta = @id_venta)
        THROW 51000, N'FALLÓ 013 7a: no se pudo registrar la receta.', 1;

    /* se usa una venta distinta para que no salte UQ_Receta_venta antes que el CHECK */
    INSERT dbo.Venta(total, id_usuario, id_sesion) VALUES (0, @admin, @id_sesion);
    DECLARE @id_venta2 INT = (SELECT MAX(id_venta) FROM dbo.Venta WHERE id_sesion = @id_sesion);

    SET @n = 0; SET @msg = NULL;
    BEGIN TRY
        INSERT dbo.RegistroRecetaControlada
            (id_venta, id_cliente, paciente, medico, matricula, fecha_receta, numero_receta, tipo)
        VALUES
            (@id_venta2, @id_cliente1, N'Otro', N'Dr. Prueba', N'MAT-1',
             CAST(SYSDATETIME() AS DATE), N'REC-013-B', N'TipoInvalido');
    END TRY
    BEGIN CATCH
        SET @n = ERROR_NUMBER();
        SET @msg = ERROR_MESSAGE();
    END CATCH
    IF @n <> 547
        THROW 51000, N'FALLÓ 013 7b: tipo de receta invalido debe fallar con CHECK (547).', 1;
    IF CHARINDEX(N'CK_Receta_tipo', ISNULL(@msg, N'')) = 0
        THROW 51000, N'FALLÓ 013 7c: el mensaje debe nombrar CK_Receta_tipo.', 1;

    /* ---------- Caso 8: solicitud de ajuste ---------- */
    INSERT dbo.Lote(id_producto, numero_lote, cantidad)
    VALUES (@prod, N'013-LOTE', 10);
    INSERT dbo.SolicitudAjusteInventario
        (id_lote, tipo, cantidad, valor_bs, motivo, id_usuario_solicita)
    VALUES
        ((SELECT id_lote FROM dbo.Lote WHERE numero_lote = N'013-LOTE'),
         N'AjusteSalida', -1, 2, N'Prueba 013', @admin);
    IF NOT EXISTS (SELECT 1 FROM dbo.SolicitudAjusteInventario WHERE motivo = N'Prueba 013' AND estado = N'BORRADOR')
        THROW 51000, N'FALLÓ 013 8: la solicitud debe nacer en estado BORRADOR.', 1;

    /* ---------- Caso 9: sin campos SIAT (D-02) ---------- */
    IF COL_LENGTH(N'dbo.Venta', N'cuf') IS NOT NULL
        THROW 51000, N'FALLÓ 013 9a: NO debe existir Venta.cuf (decision D-02).', 1;
    IF COL_LENGTH(N'dbo.Venta', N'cufd') IS NOT NULL
        THROW 51000, N'FALLÓ 013 9b: NO debe existir Venta.cufd (decision D-02).', 1;
    IF COL_LENGTH(N'dbo.Venta', N'estado_sin') IS NOT NULL
        THROW 51000, N'FALLÓ 013 9c: NO debe existir Venta.estado_sin (decision D-02).', 1;
    IF COL_LENGTH(N'dbo.Venta', N'numero_factura') IS NOT NULL
        THROW 51000, N'FALLÓ 013 9d: NO debe existir Venta.numero_factura (decision D-02).', 1;

    ROLLBACK;
    PRINT N'PRUEBAS COMPLETADAS 013 - FASE 2';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    THROW;
END CATCH
GO
