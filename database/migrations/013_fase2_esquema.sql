USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* =====================================================================
   FARMACIA MAMAN - Migracion 013: Fase 2 (esquema unico)
   Decisiones D-01 a D-10 cerradas en docs/DECISIONES_NEGOCIO.md.

   Agrega SOLO columnas, tablas, permisos, parametros y cuentas nuevas.
   NO edita database/install/, NO cambia firmas de procedimientos,
   NO agrega campos SIAT (D-02), NO crea rol Owner (D-06).

   Idempotente: se puede ejecutar dos veces sin error ni duplicados.
   ===================================================================== */
SET NOCOUNT ON;
GO

/* ---------------- 1. PRODUCTO: atributos y dispensacion ---------------- */
IF COL_LENGTH(N'dbo.Producto', N'es_fraccionable') IS NULL
    ALTER TABLE dbo.Producto ADD es_fraccionable BIT NOT NULL CONSTRAINT DF_Producto_fraccionable DEFAULT 0;
GO
IF COL_LENGTH(N'dbo.Producto', N'unidad_base') IS NULL
    ALTER TABLE dbo.Producto ADD unidad_base NVARCHAR(30) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'tipo_dispensacion') IS NULL
    ALTER TABLE dbo.Producto ADD tipo_dispensacion NVARCHAR(20) NOT NULL
        CONSTRAINT DF_Producto_tipo_disp DEFAULT N'OTC'
        CONSTRAINT CK_Producto_tipo_disp
        CHECK (tipo_dispensacion IN (N'OTC', N'RecetaSimple', N'Psicotropico', N'Estupefaciente'));
GO
IF COL_LENGTH(N'dbo.Producto', N'principio_activo') IS NULL
    ALTER TABLE dbo.Producto ADD principio_activo NVARCHAR(120) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'concentracion') IS NULL
    ALTER TABLE dbo.Producto ADD concentracion NVARCHAR(60) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'forma_farmaceutica') IS NULL
    ALTER TABLE dbo.Producto ADD forma_farmaceutica NVARCHAR(60) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'laboratorio') IS NULL
    ALTER TABLE dbo.Producto ADD laboratorio NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'registro_sanitario') IS NULL
    ALTER TABLE dbo.Producto ADD registro_sanitario NVARCHAR(40) NULL;
GO
IF COL_LENGTH(N'dbo.Producto', N'cadena_frio') IS NULL
    ALTER TABLE dbo.Producto ADD cadena_frio BIT NOT NULL CONSTRAINT DF_Producto_cadena_frio DEFAULT 0;
GO
IF COL_LENGTH(N'dbo.Producto', N'es_medicamento') IS NULL
    ALTER TABLE dbo.Producto ADD es_medicamento BIT NOT NULL CONSTRAINT DF_Producto_es_med DEFAULT 1;
GO

/* ---------------- 2. TABLA PresentacionProducto (D-01) ---------------- */
IF OBJECT_ID(N'dbo.PresentacionProducto', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.PresentacionProducto(
        id_presentacion INT IDENTITY(1,1) NOT NULL,
        id_producto     INT NOT NULL,
        nombre          NVARCHAR(60) NOT NULL,
        factor          INT NOT NULL CONSTRAINT DF_Presentacion_factor DEFAULT 1,
        precio_venta    DECIMAL(12,2) NOT NULL,
        estado          NVARCHAR(15) NOT NULL CONSTRAINT DF_Presentacion_estado DEFAULT N'Habilitada',
        CONSTRAINT PK_PresentacionProducto PRIMARY KEY (id_presentacion),
        CONSTRAINT UQ_Presentacion_producto_nombre UNIQUE (id_producto, nombre),
        CONSTRAINT CK_Presentacion_factor CHECK (factor >= 1),
        CONSTRAINT CK_Presentacion_precio CHECK (precio_venta > 0),
        CONSTRAINT CK_Presentacion_estado CHECK (estado IN (N'Habilitada', N'Deshabilitada')),
        CONSTRAINT FK_Presentacion_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto));
    CREATE INDEX IX_Presentacion_producto ON dbo.PresentacionProducto(id_producto);
END;
GO
IF COL_LENGTH(N'dbo.CodigoProducto', N'id_presentacion') IS NULL
    ALTER TABLE dbo.CodigoProducto ADD id_presentacion INT NULL
        CONSTRAINT FK_Codigo_Presentacion
        FOREIGN KEY (id_presentacion) REFERENCES dbo.PresentacionProducto(id_presentacion);
GO

/* ---------------- 3. LOTE y DETALLE DE VENTA (TRV-06, D-01, D-03) ---------------- */
IF COL_LENGTH(N'dbo.Lote', N'costo_unitario') IS NULL
    ALTER TABLE dbo.Lote ADD costo_unitario DECIMAL(12,4) NULL;
GO
IF COL_LENGTH(N'dbo.DetalleVenta', N'id_presentacion') IS NULL
    ALTER TABLE dbo.DetalleVenta ADD id_presentacion INT NULL
        CONSTRAINT FK_DetVenta_Presentacion
        FOREIGN KEY (id_presentacion) REFERENCES dbo.PresentacionProducto(id_presentacion);
GO
IF COL_LENGTH(N'dbo.DetalleVenta', N'cantidad_base') IS NULL
    ALTER TABLE dbo.DetalleVenta ADD cantidad_base INT NULL;
GO
IF COL_LENGTH(N'dbo.DetalleVenta', N'costo_unitario') IS NULL
    ALTER TABLE dbo.DetalleVenta ADD costo_unitario DECIMAL(12,4) NULL;
GO

/* ---------------- 4. CLIENTES (D-04, D-10) ---------------- */
/* documento pasa a opcional (clientes eventuales sin CI) */
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Cliente') AND name = N'documento' AND is_nullable = 0)
    ALTER TABLE dbo.Cliente ALTER COLUMN documento NVARCHAR(20) NULL;
GO
IF OBJECT_ID(N'dbo.UQ_Cliente_documento', N'UQ') IS NOT NULL OR
   EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Cliente') AND name = N'UQ_Cliente_documento')
BEGIN
    ALTER TABLE dbo.Cliente DROP CONSTRAINT UQ_Cliente_documento;
END;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Cliente') AND name = N'UX_Cliente_documento_activo')
    CREATE UNIQUE INDEX UX_Cliente_documento_activo ON dbo.Cliente(documento)
        WHERE documento IS NOT NULL AND documento <> N'';
GO
IF COL_LENGTH(N'dbo.Cliente', N'tipo_documento') IS NULL
    ALTER TABLE dbo.Cliente ADD tipo_documento NVARCHAR(12) NULL
        CONSTRAINT CK_Cliente_tipo_documento
        CHECK (tipo_documento IS NULL OR tipo_documento IN (N'CI', N'NIT', N'CEX', N'PAS', N'OTRO'));
GO
IF COL_LENGTH(N'dbo.Cliente', N'complemento') IS NULL
    ALTER TABLE dbo.Cliente ADD complemento NVARCHAR(5) NULL;
GO
IF COL_LENGTH(N'dbo.Cliente', N'razon_social') IS NULL
    ALTER TABLE dbo.Cliente ADD razon_social NVARCHAR(150) NULL;
GO
IF COL_LENGTH(N'dbo.Cliente', N'telefono') IS NULL
    ALTER TABLE dbo.Cliente ADD telefono NVARCHAR(30) NULL;
GO
IF COL_LENGTH(N'dbo.Cliente', N'direccion') IS NULL
    ALTER TABLE dbo.Cliente ADD direccion NVARCHAR(200) NULL;
GO
IF COL_LENGTH(N'dbo.Cliente', N'correo') IS NULL
    ALTER TABLE dbo.Cliente ADD correo NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'dbo.Cliente', N'dias_credito') IS NULL
    ALTER TABLE dbo.Cliente ADD dias_credito INT NULL
        CONSTRAINT CK_Cliente_dias_credito
        CHECK (dias_credito IS NULL OR dias_credito >= 0);
GO

/* ---------------- 5. PROVEEDOR (D-04, D-09) ---------------- */
IF COL_LENGTH(N'dbo.Proveedor', N'contacto') IS NULL
    ALTER TABLE dbo.Proveedor ADD contacto NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'dbo.Proveedor', N'telefono') IS NULL
    ALTER TABLE dbo.Proveedor ADD telefono NVARCHAR(30) NULL;
GO
IF COL_LENGTH(N'dbo.Proveedor', N'correo') IS NULL
    ALTER TABLE dbo.Proveedor ADD correo NVARCHAR(100) NULL;
GO
IF COL_LENGTH(N'dbo.Proveedor', N'direccion') IS NULL
    ALTER TABLE dbo.Proveedor ADD direccion NVARCHAR(200) NULL;
GO
IF COL_LENGTH(N'dbo.Proveedor', N'dias_credito') IS NULL
    ALTER TABLE dbo.Proveedor ADD dias_credito INT NULL
        CONSTRAINT CK_Proveedor_dias_credito
        CHECK (dias_credito IS NULL OR dias_credito >= 0);
GO

/* ---------------- 6. COMPRA (D-04) ---------------- */
IF COL_LENGTH(N'dbo.Compra', N'fecha_vencimiento') IS NULL
    ALTER TABLE dbo.Compra ADD fecha_vencimiento DATE NULL;
GO

/* ---------------- 7. CAJA / COBRO: USD como medio de pago (D-09) ---------------- */
IF COL_LENGTH(N'dbo.Cobro', N'monto_usd') IS NULL
    ALTER TABLE dbo.Cobro ADD monto_usd DECIMAL(14,2) NULL;
GO
IF COL_LENGTH(N'dbo.Cobro', N'tipo_cambio') IS NULL
    ALTER TABLE dbo.Cobro ADD tipo_cambio DECIMAL(12,4) NULL;
GO
IF COL_LENGTH(N'dbo.Cobro', N'monto_bob') IS NULL
    ALTER TABLE dbo.Cobro ADD monto_bob DECIMAL(14,2) NULL;
GO
IF COL_LENGTH(N'dbo.SesionCaja', N'saldo_inicial_usd') IS NULL
    ALTER TABLE dbo.SesionCaja ADD saldo_inicial_usd DECIMAL(14,2) NULL CONSTRAINT DF_Sesion_usd_ini DEFAULT 0;
GO
IF COL_LENGTH(N'dbo.SesionCaja', N'saldo_final_usd') IS NULL
    ALTER TABLE dbo.SesionCaja ADD saldo_final_usd DECIMAL(14,2) NULL;
GO
IF COL_LENGTH(N'dbo.SesionCaja', N'diferencia_usd') IS NULL
    ALTER TABLE dbo.SesionCaja ADD diferencia_usd DECIMAL(14,2) NULL;
GO
IF COL_LENGTH(N'dbo.SesionCaja', N'tipo_cambio_cierre') IS NULL
    ALTER TABLE dbo.SesionCaja ADD tipo_cambio_cierre DECIMAL(12,4) NULL;
GO
IF OBJECT_ID(N'dbo.TipoCambio', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.TipoCambio(
        fecha DATE NOT NULL,
        valor DECIMAL(12,4) NOT NULL,
        CONSTRAINT PK_TipoCambio PRIMARY KEY (fecha),
        CONSTRAINT CK_TipoCambio_valor CHECK (valor > 0));
END;
GO

/* ---------------- 8. TABLAS NUEVAS DE NEGOCIO ---------------- */
IF OBJECT_ID(N'dbo.RegistroRecetaControlada', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.RegistroRecetaControlada(
        id_registro    INT IDENTITY(1,1) NOT NULL,
        id_venta       INT NOT NULL,
        id_cliente     INT NULL,
        paciente       NVARCHAR(120) NOT NULL,
        ci_paciente    NVARCHAR(20) NULL,
        medico         NVARCHAR(120) NOT NULL,
        matricula      NVARCHAR(30) NOT NULL,
        fecha_receta   DATE NOT NULL,
        numero_receta  NVARCHAR(50) NOT NULL,
        tipo           NVARCHAR(20) NOT NULL,
        CONSTRAINT PK_RegistroReceta PRIMARY KEY (id_registro),
        CONSTRAINT UQ_Receta_venta UNIQUE (id_venta),
        CONSTRAINT CK_Receta_tipo CHECK (tipo IN (N'RecetaSimple', N'Psicotropico', N'Estupefaciente')),
        CONSTRAINT FK_Receta_Venta FOREIGN KEY (id_venta) REFERENCES dbo.Venta(id_venta),
        CONSTRAINT FK_Receta_Cliente FOREIGN KEY (id_cliente) REFERENCES dbo.Cliente(id_cliente));
END;
GO

IF OBJECT_ID(N'dbo.SolicitudCompra', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SolicitudCompra(
        id_solicitud INT IDENTITY(1,1) NOT NULL,
        fecha        DATETIME2(0) NOT NULL CONSTRAINT DF_SolicitudCompra_fecha DEFAULT SYSDATETIME(),
        id_usuario   INT NOT NULL,
        estado       NVARCHAR(15) NOT NULL CONSTRAINT DF_SolicitudCompra_estado DEFAULT N'Pendiente',
        observacion  NVARCHAR(200) NULL,
        CONSTRAINT PK_SolicitudCompra PRIMARY KEY (id_solicitud),
        CONSTRAINT CK_SolicitudCompra_estado CHECK (estado IN (N'Pendiente', N'Aprobada', N'Rechazada', N'Convertida')),
        CONSTRAINT FK_SolicitudCompra_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
    CREATE TABLE dbo.DetalleSolicitudCompra(
        id_detalle    INT IDENTITY(1,1) NOT NULL,
        id_solicitud  INT NOT NULL,
        id_producto   INT NOT NULL,
        cantidad      INT NOT NULL,
        CONSTRAINT PK_DetalleSolicitudCompra PRIMARY KEY (id_detalle),
        CONSTRAINT CK_DetalleSolicitud_cantidad CHECK (cantidad > 0),
        CONSTRAINT FK_DetSol_Solicitud FOREIGN KEY (id_solicitud) REFERENCES dbo.SolicitudCompra(id_solicitud),
        CONSTRAINT FK_DetSol_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto));
END;
GO

IF OBJECT_ID(N'dbo.HistorialPrecio', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.HistorialPrecio(
        id_historial_precio INT IDENTITY(1,1) NOT NULL,
        id_producto   INT NOT NULL,
        precio_anterior DECIMAL(12,2) NOT NULL,
        precio_nuevo  DECIMAL(12,2) NOT NULL,
        fecha         DATETIME2(0) NOT NULL CONSTRAINT DF_HistPrecio_fecha DEFAULT SYSDATETIME(),
        id_usuario    INT NULL,
        CONSTRAINT PK_HistorialPrecio PRIMARY KEY (id_historial_precio),
        CONSTRAINT FK_HistPrecio_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto),
        CONSTRAINT FK_HistPrecio_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
END;
GO

IF OBJECT_ID(N'dbo.SaldoFavorCliente', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SaldoFavorCliente(
        id_saldo   INT IDENTITY(1,1) NOT NULL,
        id_cliente INT NOT NULL,
        id_devolucion INT NULL,
        monto      DECIMAL(14,2) NOT NULL,
        saldo      DECIMAL(14,2) NOT NULL,
        estado     NVARCHAR(15) NOT NULL CONSTRAINT DF_SaldoFavor_estado DEFAULT N'Vigente',
        fecha      DATETIME2(0) NOT NULL CONSTRAINT DF_SaldoFavor_fecha DEFAULT SYSDATETIME(),
        CONSTRAINT PK_SaldoFavorCliente PRIMARY KEY (id_saldo),
        CONSTRAINT CK_SaldoFavor_monto CHECK (monto > 0 AND saldo >= 0 AND saldo <= monto),
        CONSTRAINT CK_SaldoFavor_estado CHECK (estado IN (N'Vigente', N'Agotado', N'Anulado')),
        CONSTRAINT FK_SaldoFavor_Cliente FOREIGN KEY (id_cliente) REFERENCES dbo.Cliente(id_cliente),
        CONSTRAINT FK_SaldoFavor_Devol FOREIGN KEY (id_devolucion) REFERENCES dbo.DevolucionVenta(id_devolucion));
END;
GO

IF OBJECT_ID(N'dbo.CobroRevertido', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CobroRevertido(
        id_cobro_revertido INT IDENTITY(1,1) NOT NULL,
        id_cobro     INT NOT NULL,
        id_venta     INT NOT NULL,
        id_medio     INT NOT NULL,
        monto        DECIMAL(14,2) NOT NULL,
        referencia   NVARCHAR(60) NULL,
        fecha_cobro  DATETIME2(0) NOT NULL,
        fecha_reversion DATETIME2(0) NOT NULL CONSTRAINT DF_CobroRev_fecha DEFAULT SYSDATETIME(),
        motivo       NVARCHAR(200) NOT NULL,
        id_usuario   INT NULL,
        CONSTRAINT PK_CobroRevertido PRIMARY KEY (id_cobro_revertido));
END;
GO

IF OBJECT_ID(N'dbo.DepreciacionActivo', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DepreciacionActivo(
        id_depreciacion INT IDENTITY(1,1) NOT NULL,
        id_activo    INT NOT NULL,
        anio         SMALLINT NOT NULL,
        mes          TINYINT NOT NULL,
        cuota        DECIMAL(14,2) NOT NULL,
        id_asiento   INT NULL,
        CONSTRAINT PK_DepreciacionActivo PRIMARY KEY (id_depreciacion),
        CONSTRAINT UQ_Depreciacion_activo_periodo UNIQUE (id_activo, anio, mes),
        CONSTRAINT CK_Depreciacion_mes CHECK (mes BETWEEN 1 AND 12),
        CONSTRAINT FK_Depreciacion_Activo FOREIGN KEY (id_activo) REFERENCES dbo.ActivoFijo(id_activo),
        CONSTRAINT FK_Depreciacion_Asiento FOREIGN KEY (id_asiento) REFERENCES dbo.Asiento(id_asiento));
END;
GO

IF OBJECT_ID(N'dbo.PromocionAlcance', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.PromocionAlcance(
        id_alcance    INT IDENTITY(1,1) NOT NULL,
        id_promocion  INT NOT NULL,
        tipo          NVARCHAR(12) NOT NULL,
        id_referencia INT NOT NULL,
        excluido      BIT NOT NULL CONSTRAINT DF_PromoAlcance_excluido DEFAULT 0,
        CONSTRAINT PK_PromocionAlcance PRIMARY KEY (id_alcance),
        CONSTRAINT UQ_PromoAlcance UNIQUE (id_promocion, tipo, id_referencia),
        CONSTRAINT CK_PromoAlcance_tipo CHECK (tipo IN (N'Producto', N'Categoria', N'Marca')),
        CONSTRAINT FK_PromoAlcance_Promo FOREIGN KEY (id_promocion) REFERENCES dbo.Promocion(id_promocion));
END;
GO

IF OBJECT_ID(N'dbo.SolicitudAjusteInventario', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SolicitudAjusteInventario(
        id_ajuste          INT IDENTITY(1,1) NOT NULL,
        id_lote            INT NOT NULL,
        tipo               NVARCHAR(15) NOT NULL,
        cantidad           INT NOT NULL,
        valor_bs           DECIMAL(14,2) NOT NULL,
        motivo             NVARCHAR(200) NOT NULL,
        estado             NVARCHAR(20) NOT NULL CONSTRAINT DF_Ajuste_estado DEFAULT N'BORRADOR',
        id_usuario_solicita INT NOT NULL,
        id_usuario_aprueba  INT NULL,
        fecha_solicitud    DATETIME2(0) NOT NULL CONSTRAINT DF_Ajuste_fecha_sol DEFAULT SYSDATETIME(),
        fecha_aprobacion   DATETIME2(0) NULL,
        autoaprobado       BIT NOT NULL CONSTRAINT DF_Ajuste_auto DEFAULT 0,
        CONSTRAINT PK_SolicitudAjusteInventario PRIMARY KEY (id_ajuste),
        CONSTRAINT CK_Ajuste_cantidad CHECK (cantidad <> 0),
        CONSTRAINT CK_Ajuste_valor CHECK (valor_bs >= 0),
        CONSTRAINT CK_Ajuste_estado CHECK (estado IN (N'BORRADOR', N'PENDIENTE_APROBACION', N'APROBADO', N'RECHAZADO')),
        CONSTRAINT FK_Ajuste_Lote FOREIGN KEY (id_lote) REFERENCES dbo.Lote(id_lote),
        CONSTRAINT FK_Ajuste_Solicita FOREIGN KEY (id_usuario_solicita) REFERENCES dbo.Usuario(id_usuario),
        CONSTRAINT FK_Ajuste_Aprueba FOREIGN KEY (id_usuario_aprueba) REFERENCES dbo.Usuario(id_usuario));
END;
GO

/* ---------------- 9. PERMISOS NUEVOS (D-04, D-06) ---------------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'CLIENTES_LIMITE_CREDITO')
    INSERT dbo.Permiso(nombre) VALUES (N'CLIENTES_LIMITE_CREDITO');
GO
IF NOT EXISTS (SELECT 1 FROM dbo.Permiso WHERE nombre = N'AJUSTES_APROBAR')
    INSERT dbo.Permiso(nombre) VALUES (N'AJUSTES_APROBAR');
GO
INSERT dbo.RolPermiso(id_rol, id_permiso)
SELECT r.id_rol, p.id_permiso
FROM dbo.Rol r
JOIN dbo.Permiso p ON p.nombre IN (N'CLIENTES_LIMITE_CREDITO', N'AJUSTES_APROBAR')
WHERE r.nombre = N'Administradora'
  AND NOT EXISTS (SELECT 1 FROM dbo.RolPermiso rp WHERE rp.id_rol = r.id_rol AND rp.id_permiso = p.id_permiso);
GO

/* ---------------- 10. PARAMETROS NUEVOS ---------------- */
INSERT dbo.Parametro(clave, valor, descripcion, tipo, valor_min, valor_max, unidad)
SELECT v.clave, v.valor, v.descripcion, v.tipo, v.valor_min, v.valor_max, v.unidad
FROM (VALUES
    (N'IVA_PORC', N'13', N'Porcentaje de IVA incluido en precios al publico', N'DEC', CAST(0 AS DECIMAL(18,4)), CAST(100 AS DECIMAL(18,4)), N'%'),
    (N'IT_PORC', N'3', N'Porcentaje del Impuesto a las Transacciones sobre ingresos brutos', N'DEC', CAST(0 AS DECIMAL(18,4)), CAST(100 AS DECIMAL(18,4)), N'%'),
    (N'IUE_PORC', N'25', N'Porcentaje del Impuesto a las Utilidades de las Empresas', N'DEC', CAST(0 AS DECIMAL(18,4)), CAST(100 AS DECIMAL(18,4)), N'%'),
    (N'BLOQUEAR_CREDITO_POR_MORA', N'1', N'Bloquear venta a credito si el cliente tiene deuda vencida', N'INT', CAST(0 AS DECIMAL(18,4)), CAST(1 AS DECIMAL(18,4)), NULL),
    (N'INVENTARIO_PERMITE_AUTOAPROBACION', N'1', N'Permitir autoaprobacion de ajustes por Administradora hasta el tope', N'INT', CAST(0 AS DECIMAL(18,4)), CAST(1 AS DECIMAL(18,4)), NULL),
    (N'MONTO_MAX_AUTOAPROBACION_INV', N'200', N'Monto maximo en Bs para autoaprobacion de ajustes por Administradora', N'DEC', CAST(0 AS DECIMAL(18,4)), CAST(999999999 AS DECIMAL(18,4)), N'Bs'),
    (N'PROMO_PERMITE_BAJO_COSTO', N'0', N'Permitir promociones por debajo del costo solo con autorizacion', N'INT', CAST(0 AS DECIMAL(18,4)), CAST(1 AS DECIMAL(18,4)), NULL)
) v(clave, valor, descripcion, tipo, valor_min, valor_max, unidad)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Parametro p WHERE p.clave = v.clave);
GO

/* ---------------- 11. CUENTAS CONTABLES DE IMPUESTOS (D-02) ---------------- */
INSERT dbo.CuentaContable(codigo, nombre, tipo, naturaleza)
SELECT v.codigo, v.nombre, v.tipo, v.naturaleza
FROM (VALUES
    (N'1.1.5', N'IVA credito fiscal', N'Activo', N'Deudora'),
    (N'1.1.6', N'Saldo a favor de clientes', N'Activo', N'Deudora'),
    (N'2.1.5', N'IVA debito fiscal', N'Pasivo', N'Acreedora'),
    (N'2.1.6', N'IT por pagar', N'Pasivo', N'Acreedora'),
    (N'2.1.7', N'Diferencias de caja', N'Pasivo', N'Acreedora'),
    (N'5.2.4', N'Perdida por merma o vencimiento', N'Gasto', N'Deudora'),
    (N'4.1.2', N'Devoluciones sobre ventas', N'Ingreso', N'Acreedora')
) v(codigo, nombre, tipo, naturaleza)
WHERE NOT EXISTS (SELECT 1 FROM dbo.CuentaContable c WHERE c.codigo = v.codigo);
GO

PRINT N'Migracion 013 aplicada correctamente (idempotente).';
GO
