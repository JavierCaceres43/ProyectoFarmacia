/* =====================================================================
   FARMACIA MAMAN - Base de datos inicial (SQL Server 2019 o superior)
   Script 01: creación de la base de datos, tablas y restricciones
   Origen: diagrama de clases + casos de uso v2.0 (CU-01 a CU-65)
   Las columnas marcadas "-- AJUSTE" no estaban en el diagrama y fueron
   necesarias para que el modelo funcione (ver documento de hallazgos).
   ===================================================================== */
IF DB_ID(N'FarmaciaMaman') IS NULL
    CREATE DATABASE FarmaciaMaman COLLATE Modern_Spanish_CI_AS;
GO
USE FarmaciaMaman;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;   -- necesarios para los índices filtrados y la columna calculada
GO

/* ---------------- 1. SEGURIDAD Y ADMINISTRACIÓN ---------------- */
CREATE TABLE dbo.Rol(
    id_rol   INT IDENTITY(1,1) NOT NULL,
    nombre   NVARCHAR(50) NOT NULL,
    CONSTRAINT PK_Rol PRIMARY KEY (id_rol),
    CONSTRAINT UQ_Rol_nombre UNIQUE (nombre));
CREATE TABLE dbo.Permiso(
    id_permiso INT IDENTITY(1,1) NOT NULL,
    nombre     NVARCHAR(60) NOT NULL,
    CONSTRAINT PK_Permiso PRIMARY KEY (id_permiso),
    CONSTRAINT UQ_Permiso_nombre UNIQUE (nombre));
CREATE TABLE dbo.RolPermiso(      -- AJUSTE: tabla intermedia de la relación Rol *-* Permiso
    id_rol     INT NOT NULL,
    id_permiso INT NOT NULL,
    CONSTRAINT PK_RolPermiso PRIMARY KEY (id_rol,id_permiso),
    CONSTRAINT FK_RolPermiso_Rol FOREIGN KEY (id_rol) REFERENCES dbo.Rol(id_rol),
    CONSTRAINT FK_RolPermiso_Permiso FOREIGN KEY (id_permiso) REFERENCES dbo.Permiso(id_permiso));
CREATE TABLE dbo.Usuario(
    id_usuario         INT IDENTITY(1,1) NOT NULL,
    nombre             NVARCHAR(100) NOT NULL,
    usuario            NVARCHAR(50)  NOT NULL,
    contrasena_cifrada NVARCHAR(255) NOT NULL,
    estado             NVARCHAR(15)  NOT NULL CONSTRAINT DF_Usuario_estado DEFAULT N'Habilitado',
    intentos_fallidos  INT NOT NULL CONSTRAINT DF_Usuario_intentos DEFAULT 0,
    bloqueado_hasta    DATETIME2(0) NULL,
    debe_cambiar_clave BIT NOT NULL CONSTRAINT DF_Usuario_cambiar DEFAULT 1,
    id_rol             INT NOT NULL,
    CONSTRAINT PK_Usuario PRIMARY KEY (id_usuario),
    CONSTRAINT UQ_Usuario_usuario UNIQUE (usuario),
    CONSTRAINT CK_Usuario_estado CHECK (estado IN (N'Habilitado',N'Deshabilitado')),
    CONSTRAINT CK_Usuario_intentos CHECK (intentos_fallidos >= 0),
    CONSTRAINT FK_Usuario_Rol FOREIGN KEY (id_rol) REFERENCES dbo.Rol(id_rol));
CREATE TABLE dbo.HistorialActividad(
    id_historial BIGINT IDENTITY(1,1) NOT NULL,
    fecha_hora   DATETIME2(0) NOT NULL CONSTRAINT DF_Historial_fecha DEFAULT SYSDATETIME(),
    modulo       NVARCHAR(40)  NOT NULL,
    accion       NVARCHAR(100) NOT NULL,
    referencia   NVARCHAR(200) NULL,
    id_usuario   INT NULL,        -- NULL solo para acciones del sistema (procesos automáticos)
    CONSTRAINT PK_Historial PRIMARY KEY (id_historial),
    CONSTRAINT FK_Historial_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE INDEX IX_Historial_fecha ON dbo.HistorialActividad(fecha_hora DESC);
CREATE TABLE dbo.Parametro(
    clave       NVARCHAR(50)  NOT NULL,
    valor       NVARCHAR(200) NOT NULL,
    descripcion NVARCHAR(200) NULL,
    CONSTRAINT PK_Parametro PRIMARY KEY (clave));
GO

/* ---------------- 2. CATÁLOGO ---------------- */
CREATE TABLE dbo.Categoria(
    id_categoria INT IDENTITY(1,1) NOT NULL,
    nombre       NVARCHAR(80) NOT NULL,
    estado       NVARCHAR(15) NOT NULL CONSTRAINT DF_Categoria_estado DEFAULT N'Habilitada',
    CONSTRAINT PK_Categoria PRIMARY KEY (id_categoria),
    CONSTRAINT UQ_Categoria_nombre UNIQUE (nombre),
    CONSTRAINT CK_Categoria_estado CHECK (estado IN (N'Habilitada',N'Deshabilitada')));
CREATE TABLE dbo.Producto(
    id_producto  INT IDENTITY(1,1) NOT NULL,
    nombre       NVARCHAR(150) NOT NULL,
    marca        NVARCHAR(100) NOT NULL,
    presentacion NVARCHAR(100) NOT NULL,
    precio_costo DECIMAL(12,4) NOT NULL CONSTRAINT DF_Producto_costo DEFAULT 0,   -- 4 decimales: un flete repartido en productos baratos no debe perderse por redondeo
    precio_venta DECIMAL(12,2) NOT NULL,
    controla_lote BIT NOT NULL CONSTRAINT DF_Producto_lote DEFAULT 1,
    stock_minimo INT NOT NULL CONSTRAINT DF_Producto_stockmin DEFAULT 0,
    estado       NVARCHAR(15) NOT NULL CONSTRAINT DF_Producto_estado DEFAULT N'Habilitado',
    id_categoria INT NOT NULL,
    CONSTRAINT PK_Producto PRIMARY KEY (id_producto),
    CONSTRAINT UQ_Producto_identidad UNIQUE (nombre,marca,presentacion),
    CONSTRAINT CK_Producto_costo CHECK (precio_costo >= 0),
    CONSTRAINT CK_Producto_precio CHECK (precio_venta > 0),
    CONSTRAINT CK_Producto_stockmin CHECK (stock_minimo >= 0),
    CONSTRAINT CK_Producto_estado CHECK (estado IN (N'Habilitado',N'Deshabilitado')),
    CONSTRAINT FK_Producto_Categoria FOREIGN KEY (id_categoria) REFERENCES dbo.Categoria(id_categoria));
CREATE TABLE dbo.CodigoProducto(
    id_codigo    INT IDENTITY(1,1) NOT NULL,
    tipo         NVARCHAR(20) NOT NULL,
    codigo       NVARCHAR(60) NOT NULL,
    presentacion NVARCHAR(100) NULL,
    activo       BIT NOT NULL CONSTRAINT DF_Codigo_activo DEFAULT 1,
    id_producto  INT NOT NULL,
    CONSTRAINT PK_CodigoProducto PRIMARY KEY (id_codigo),
    CONSTRAINT UQ_CodigoProducto_codigo UNIQUE (codigo),
    CONSTRAINT CK_Codigo_tipo CHECK (tipo IN (N'Barras',N'QR comercial',N'QR interno')),
    CONSTRAINT FK_Codigo_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto));
CREATE INDEX IX_Codigo_producto ON dbo.CodigoProducto(id_producto);
GO

/* ---------------- 3. CONTABILIDAD (base) ---------------- */
CREATE TABLE dbo.CuentaContable(
    id_cuenta  INT IDENTITY(1,1) NOT NULL,
    codigo     NVARCHAR(20) NOT NULL,
    nombre     NVARCHAR(100) NOT NULL,
    tipo       NVARCHAR(12) NOT NULL,
    naturaleza NVARCHAR(10) NOT NULL,
    estado     NVARCHAR(10) NOT NULL CONSTRAINT DF_CuentaContable_estado DEFAULT N'Activa',
    CONSTRAINT PK_CuentaContable PRIMARY KEY (id_cuenta),
    CONSTRAINT UQ_CuentaContable_codigo UNIQUE (codigo),
    CONSTRAINT CK_CuentaContable_tipo CHECK (tipo IN (N'Activo',N'Pasivo',N'Patrimonio',N'Ingreso',N'Gasto')),
    CONSTRAINT CK_CuentaContable_nat CHECK (naturaleza IN (N'Deudora',N'Acreedora')),
    CONSTRAINT CK_CuentaContable_estado CHECK (estado IN (N'Activa',N'Bloqueada')));
CREATE TABLE dbo.ModeloContable(
    id_modelo      INT IDENTITY(1,1) NOT NULL,
    tipo_operacion NVARCHAR(20) NOT NULL,
    version        INT NOT NULL CONSTRAINT DF_Modelo_version DEFAULT 1,
    estado         NVARCHAR(10) NOT NULL CONSTRAINT DF_Modelo_estado DEFAULT N'Inactivo',
    CONSTRAINT PK_ModeloContable PRIMARY KEY (id_modelo),
    CONSTRAINT UQ_Modelo_tipo_version UNIQUE (tipo_operacion,version),
    CONSTRAINT CK_Modelo_tipo CHECK (tipo_operacion IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio')),
    CONSTRAINT CK_Modelo_estado CHECK (estado IN (N'Activo',N'Inactivo')));
CREATE UNIQUE INDEX UX_Modelo_un_activo ON dbo.ModeloContable(tipo_operacion) WHERE estado = N'Activo';
CREATE TABLE dbo.DetalleModeloContable(   -- AJUSTE: resuelve la relación CuentaContable *-* ModeloContable
    id_detalle INT IDENTITY(1,1) NOT NULL,
    id_modelo  INT NOT NULL,
    id_cuenta  INT NULL,                  -- NULL = usar la cuenta contable del medio de pago
    lado       CHAR(1) NOT NULL,
    base       NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_DetalleModelo PRIMARY KEY (id_detalle),
    CONSTRAINT CK_DetModelo_lado CHECK (lado IN ('D','H')),
    CONSTRAINT CK_DetModelo_base CHECK (base IN (N'TOTAL',N'COSTO',N'CREDITO',N'COBRADO',N'MERCADERIA',N'DURABLE',N'OTROS',N'MONTO',N'IMPORTE',N'DEPRECIACION')),
    CONSTRAINT CK_DetModelo_cuenta CHECK (id_cuenta IS NOT NULL OR base IN (N'COBRADO',N'MONTO',N'IMPORTE')),
    CONSTRAINT FK_DetModelo_Modelo FOREIGN KEY (id_modelo) REFERENCES dbo.ModeloContable(id_modelo),
    CONSTRAINT FK_DetModelo_Cuenta FOREIGN KEY (id_cuenta) REFERENCES dbo.CuentaContable(id_cuenta));
CREATE TABLE dbo.PeriodoContable(
    id_periodo INT IDENTITY(1,1) NOT NULL,
    mes        TINYINT NOT NULL,
    anio       SMALLINT NOT NULL,
    estado     NVARCHAR(10) NOT NULL CONSTRAINT DF_Periodo_estado DEFAULT N'Abierto',
    CONSTRAINT PK_PeriodoContable PRIMARY KEY (id_periodo),
    CONSTRAINT UQ_Periodo_mes_anio UNIQUE (anio,mes),
    CONSTRAINT CK_Periodo_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT CK_Periodo_anio CHECK (anio BETWEEN 2000 AND 2100),
    CONSTRAINT CK_Periodo_estado CHECK (estado IN (N'Abierto',N'Cerrado')));
CREATE TABLE dbo.Asiento(
    id_asiento  INT IDENTITY(1,1) NOT NULL,
    fecha       DATE NOT NULL,
    total_debe  DECIMAL(14,2) NOT NULL,
    total_haber DECIMAL(14,2) NOT NULL,
    tipo_origen NVARCHAR(20) NOT NULL,
    id_origen   INT NOT NULL,
    estado      NVARCHAR(15) NOT NULL CONSTRAINT DF_Asiento_estado DEFAULT N'Contabilizado',
    glosa       NVARCHAR(200) NULL,                 -- AJUSTE
    id_periodo  INT NOT NULL,
    id_modelo   INT NULL,
    id_asiento_revierte INT NULL,                   -- relación "revierte" (0..1 a 0..1)
    CONSTRAINT PK_Asiento PRIMARY KEY (id_asiento),
    CONSTRAINT UQ_Asiento_origen UNIQUE (tipo_origen,id_origen),   -- una operación no se contabiliza dos veces
    CONSTRAINT CK_Asiento_equilibrio CHECK (total_debe = total_haber AND total_debe > 0),
    CONSTRAINT CK_Asiento_estado CHECK (estado IN (N'Contabilizado',N'Revertido')),
    CONSTRAINT CK_Asiento_origen CHECK (tipo_origen IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'Reversion',N'Ajuste',N'CostoTercero',N'CostoPropio')),
    CONSTRAINT FK_Asiento_Periodo FOREIGN KEY (id_periodo) REFERENCES dbo.PeriodoContable(id_periodo),
    CONSTRAINT FK_Asiento_Modelo FOREIGN KEY (id_modelo) REFERENCES dbo.ModeloContable(id_modelo),
    CONSTRAINT FK_Asiento_Revierte FOREIGN KEY (id_asiento_revierte) REFERENCES dbo.Asiento(id_asiento));
CREATE TABLE dbo.DetalleAsiento(
    id_detalle INT IDENTITY(1,1) NOT NULL,
    id_asiento INT NOT NULL,
    id_cuenta  INT NOT NULL,
    debe       DECIMAL(14,2) NOT NULL CONSTRAINT DF_DetAsiento_debe DEFAULT 0,
    haber      DECIMAL(14,2) NOT NULL CONSTRAINT DF_DetAsiento_haber DEFAULT 0,
    CONSTRAINT PK_DetalleAsiento PRIMARY KEY (id_detalle),
    CONSTRAINT CK_DetAsiento_importe CHECK ((debe > 0 AND haber = 0) OR (debe = 0 AND haber > 0)),
    CONSTRAINT FK_DetAsiento_Asiento FOREIGN KEY (id_asiento) REFERENCES dbo.Asiento(id_asiento),
    CONSTRAINT FK_DetAsiento_Cuenta FOREIGN KEY (id_cuenta) REFERENCES dbo.CuentaContable(id_cuenta));
CREATE INDEX IX_DetAsiento_asiento ON dbo.DetalleAsiento(id_asiento);
CREATE INDEX IX_DetAsiento_cuenta ON dbo.DetalleAsiento(id_cuenta);
GO

/* ---------------- 4. MEDIOS DE PAGO Y BANCOS ---------------- */
CREATE TABLE dbo.CuentaBancaria(
    id_cuenta INT IDENTITY(1,1) NOT NULL,
    banco     NVARCHAR(80) NOT NULL,
    numero    NVARCHAR(30) NOT NULL,
    moneda    NVARCHAR(3)  NOT NULL,
    estado    NVARCHAR(10) NOT NULL CONSTRAINT DF_CtaBanc_estado DEFAULT N'Activa',
    id_cuenta_contable INT NOT NULL,
    CONSTRAINT PK_CuentaBancaria PRIMARY KEY (id_cuenta),
    CONSTRAINT UQ_CuentaBancaria UNIQUE (banco,numero),
    CONSTRAINT CK_CtaBanc_moneda CHECK (moneda IN (N'BOB',N'USD')),
    CONSTRAINT CK_CtaBanc_estado CHECK (estado IN (N'Activa',N'Inactiva')),
    CONSTRAINT FK_CtaBanc_Contable FOREIGN KEY (id_cuenta_contable) REFERENCES dbo.CuentaContable(id_cuenta));
CREATE TABLE dbo.MedioPago(
    id_medio   INT IDENTITY(1,1) NOT NULL,
    nombre     NVARCHAR(50) NOT NULL,
    tipo       NVARCHAR(12) NOT NULL,
    exige_referencia BIT NOT NULL CONSTRAINT DF_Medio_ref DEFAULT 0,
    estado     NVARCHAR(15) NOT NULL CONSTRAINT DF_Medio_estado DEFAULT N'Habilitado',
    id_cuenta_contable INT NOT NULL,
    id_cuenta_bancaria INT NULL,          -- relación "destino"
    CONSTRAINT PK_MedioPago PRIMARY KEY (id_medio),
    CONSTRAINT UQ_MedioPago_nombre UNIQUE (nombre),
    CONSTRAINT CK_Medio_tipo CHECK (tipo IN (N'Efectivo',N'NoEfectivo')),
    CONSTRAINT CK_Medio_estado CHECK (estado IN (N'Habilitado',N'Deshabilitado')),
    CONSTRAINT CK_Medio_efectivo_sin_banco CHECK (tipo <> N'Efectivo' OR id_cuenta_bancaria IS NULL),
    CONSTRAINT FK_Medio_Contable FOREIGN KEY (id_cuenta_contable) REFERENCES dbo.CuentaContable(id_cuenta),
    CONSTRAINT FK_Medio_Banco FOREIGN KEY (id_cuenta_bancaria) REFERENCES dbo.CuentaBancaria(id_cuenta));
GO

/* ---------------- 5. PROVEEDORES Y CLIENTES ---------------- */
CREATE TABLE dbo.Proveedor(
    id_proveedor INT IDENTITY(1,1) NOT NULL,
    nombre NVARCHAR(120) NOT NULL,
    nit    NVARCHAR(20)  NOT NULL,
    estado NVARCHAR(15) NOT NULL CONSTRAINT DF_Proveedor_estado DEFAULT N'Habilitado',
    CONSTRAINT PK_Proveedor PRIMARY KEY (id_proveedor),
    CONSTRAINT UQ_Proveedor_nit UNIQUE (nit),
    CONSTRAINT CK_Proveedor_estado CHECK (estado IN (N'Habilitado',N'Deshabilitado')));
CREATE TABLE dbo.Cliente(
    id_cliente INT IDENTITY(1,1) NOT NULL,
    nombre     NVARCHAR(120) NOT NULL,
    documento  NVARCHAR(20)  NOT NULL,
    limite_credito DECIMAL(12,2) NOT NULL CONSTRAINT DF_Cliente_limite DEFAULT 0,
    estado     NVARCHAR(15) NOT NULL CONSTRAINT DF_Cliente_estado DEFAULT N'Habilitado',
    CONSTRAINT PK_Cliente PRIMARY KEY (id_cliente),
    CONSTRAINT UQ_Cliente_documento UNIQUE (documento),
    CONSTRAINT CK_Cliente_limite CHECK (limite_credito >= 0),
    CONSTRAINT CK_Cliente_estado CHECK (estado IN (N'Habilitado',N'Deshabilitado')));
GO

/* ---------------- 6. CAJA ---------------- */
CREATE TABLE dbo.Caja(
    id_caja INT IDENTITY(1,1) NOT NULL,
    nombre  NVARCHAR(50) NOT NULL,
    estado  NVARCHAR(10) NOT NULL CONSTRAINT DF_Caja_estado DEFAULT N'Activa',
    CONSTRAINT PK_Caja PRIMARY KEY (id_caja),
    CONSTRAINT UQ_Caja_nombre UNIQUE (nombre),
    CONSTRAINT CK_Caja_estado CHECK (estado IN (N'Activa',N'Inactiva')));
CREATE TABLE dbo.SesionCaja(
    id_sesion     INT IDENTITY(1,1) NOT NULL,
    id_caja       INT NOT NULL,
    id_usuario    INT NOT NULL,
    apertura      DATETIME2(0) NOT NULL CONSTRAINT DF_Sesion_apertura DEFAULT SYSDATETIME(),
    cierre        DATETIME2(0) NULL,
    saldo_inicial DECIMAL(14,2) NOT NULL,
    saldo_final   DECIMAL(14,2) NULL,
    diferencia    DECIMAL(14,2) NULL,
    estado        NVARCHAR(10) NOT NULL CONSTRAINT DF_Sesion_estado DEFAULT N'Abierta',
    CONSTRAINT PK_SesionCaja PRIMARY KEY (id_sesion),
    CONSTRAINT CK_Sesion_estado CHECK (estado IN (N'Abierta',N'Cerrada')),
    CONSTRAINT CK_Sesion_saldo_ini CHECK (saldo_inicial >= 0),
    CONSTRAINT CK_Sesion_cierre CHECK ((estado = N'Abierta' AND cierre IS NULL AND saldo_final IS NULL)
                                    OR (estado = N'Cerrada' AND cierre IS NOT NULL AND saldo_final IS NOT NULL AND diferencia IS NOT NULL)),
    CONSTRAINT FK_Sesion_Caja FOREIGN KEY (id_caja) REFERENCES dbo.Caja(id_caja),
    CONSTRAINT FK_Sesion_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE UNIQUE INDEX UX_Sesion_una_abierta_por_caja ON dbo.SesionCaja(id_caja) WHERE estado = N'Abierta';
CREATE TABLE dbo.MovimientoCaja(
    id_movimiento INT IDENTITY(1,1) NOT NULL,
    id_sesion     INT NOT NULL,
    tipo          NVARCHAR(10) NOT NULL,
    monto         DECIMAL(14,2) NOT NULL,
    concepto      NVARCHAR(200) NOT NULL,
    fecha         DATETIME2(0) NOT NULL CONSTRAINT DF_MovCaja_fecha DEFAULT SYSDATETIME(),
    CONSTRAINT PK_MovimientoCaja PRIMARY KEY (id_movimiento),
    CONSTRAINT CK_MovCaja_tipo CHECK (tipo IN (N'Ingreso',N'Egreso')),
    CONSTRAINT CK_MovCaja_monto CHECK (monto > 0),
    CONSTRAINT FK_MovCaja_Sesion FOREIGN KEY (id_sesion) REFERENCES dbo.SesionCaja(id_sesion));
GO

/* ---------------- 7. COMPRAS Y GASTOS ---------------- */
CREATE TABLE dbo.Compra(
    id_compra       INT IDENTITY(1,1) NOT NULL,
    fecha           DATE NOT NULL,
    documento_ref   NVARCHAR(50) NOT NULL,
    condicion_pago  NVARCHAR(10) NOT NULL,
    total           DECIMAL(14,2) NOT NULL,
    saldo_por_pagar DECIMAL(14,2) NOT NULL,
    estado          NVARCHAR(20) NOT NULL CONSTRAINT DF_Compra_estado DEFAULT N'Registrada',
    id_proveedor    INT NOT NULL,
    id_usuario      INT NOT NULL,
    CONSTRAINT PK_Compra PRIMARY KEY (id_compra),
    CONSTRAINT UQ_Compra_documento UNIQUE (id_proveedor,documento_ref),
    CONSTRAINT CK_Compra_condicion CHECK (condicion_pago IN (N'Contado',N'Credito')),
    CONSTRAINT CK_Compra_total CHECK (total >= 0),
    CONSTRAINT CK_Compra_saldo CHECK (saldo_por_pagar >= 0 AND saldo_por_pagar <= total),
    CONSTRAINT CK_Compra_estado CHECK (estado IN (N'Registrada',N'Recibida parcial',N'Recibida',N'Anulada')),
    CONSTRAINT FK_Compra_Proveedor FOREIGN KEY (id_proveedor) REFERENCES dbo.Proveedor(id_proveedor),
    CONSTRAINT FK_Compra_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE TABLE dbo.DetalleCompra(
    id_detalle     INT IDENTITY(1,1) NOT NULL,
    id_compra      INT NOT NULL,
    id_producto    INT NOT NULL,
    cantidad       INT NOT NULL,
    costo_unitario DECIMAL(12,4) NOT NULL,
    destino        NVARCHAR(12) NOT NULL CONSTRAINT DF_DetCompra_destino DEFAULT N'Mercaderia',
    costo_ajustado DECIMAL(12,4) NULL,
    CONSTRAINT PK_DetalleCompra PRIMARY KEY (id_detalle),
    CONSTRAINT UQ_DetCompra_producto UNIQUE (id_compra,id_producto),
    CONSTRAINT CK_DetCompra_cantidad CHECK (cantidad > 0),
    CONSTRAINT CK_DetCompra_costo CHECK (costo_unitario >= 0),
    CONSTRAINT CK_DetCompra_destino CHECK (destino IN (N'Mercaderia',N'Suministro',N'Gasto',N'BienDurable')),
    CONSTRAINT FK_DetCompra_Compra FOREIGN KEY (id_compra) REFERENCES dbo.Compra(id_compra),
    CONSTRAINT FK_DetCompra_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto));
CREATE TABLE dbo.CostoAdicional(
    id_costo  INT IDENTITY(1,1) NOT NULL,
    id_compra INT NOT NULL,
    tipo      NVARCHAR(50) NOT NULL,
    importe   DECIMAL(14,2) NOT NULL,
    fecha     DATE NOT NULL,
    cobrado_por NVARCHAR(10) NOT NULL CONSTRAINT DF_Costo_cobrado DEFAULT N'Proveedor',   -- AJUSTE: quién cobra este costo
    id_proveedor INT NULL,                 -- AJUSTE: empresa que lo cobra (solo si es un tercero, por ejemplo un transportista)
    saldo_por_pagar DECIMAL(14,2) NOT NULL CONSTRAINT DF_Costo_saldo DEFAULT 0,           -- AJUSTE: deuda con ese tercero
    id_medio INT NULL,                     -- AJUSTE: medio con el que pagó la propia farmacia (viaje con su movilidad, etc.)
    id_movimiento_caja INT NULL,
    respaldo NVARCHAR(100) NULL,
    CONSTRAINT PK_CostoAdicional PRIMARY KEY (id_costo),
    CONSTRAINT UQ_Costo_no_duplicado UNIQUE (id_compra,tipo,importe,fecha),
    CONSTRAINT CK_Costo_importe CHECK (importe > 0),
    CONSTRAINT CK_Costo_cobrado CHECK (cobrado_por IN (N'Proveedor',N'Tercero',N'Propio')),
    CONSTRAINT CK_Costo_coherencia CHECK (
           (cobrado_por = N'Proveedor' AND id_proveedor IS NULL AND id_medio IS NULL AND id_movimiento_caja IS NULL AND saldo_por_pagar = 0)
        OR (cobrado_por = N'Tercero'   AND id_proveedor IS NOT NULL AND id_medio IS NULL AND id_movimiento_caja IS NULL AND saldo_por_pagar BETWEEN 0 AND importe)
        OR (cobrado_por = N'Propio'    AND id_proveedor IS NULL AND id_medio IS NOT NULL AND saldo_por_pagar = 0)),
    CONSTRAINT FK_Costo_Compra FOREIGN KEY (id_compra) REFERENCES dbo.Compra(id_compra),
    CONSTRAINT FK_Costo_Proveedor FOREIGN KEY (id_proveedor) REFERENCES dbo.Proveedor(id_proveedor),
    CONSTRAINT FK_Costo_Medio FOREIGN KEY (id_medio) REFERENCES dbo.MedioPago(id_medio),
    CONSTRAINT FK_Costo_MovCaja FOREIGN KEY (id_movimiento_caja) REFERENCES dbo.MovimientoCaja(id_movimiento));
CREATE TABLE dbo.DistribucionCosto(
    id_distribucion   INT IDENTITY(1,1) NOT NULL,
    id_costo          INT NOT NULL,
    id_detalle_compra INT NOT NULL,
    criterio          NVARCHAR(10) NOT NULL,
    monto_asignado    DECIMAL(14,4) NOT NULL,
    CONSTRAINT PK_DistribucionCosto PRIMARY KEY (id_distribucion),
    CONSTRAINT UQ_Distrib_costo_detalle UNIQUE (id_costo,id_detalle_compra),
    CONSTRAINT CK_Distrib_criterio CHECK (criterio IN (N'Valor',N'Cantidad')),  -- 'Peso' exigiría un atributo peso en Producto
    CONSTRAINT CK_Distrib_monto CHECK (monto_asignado >= 0),
    CONSTRAINT FK_Distrib_Costo FOREIGN KEY (id_costo) REFERENCES dbo.CostoAdicional(id_costo),
    CONSTRAINT FK_Distrib_Detalle FOREIGN KEY (id_detalle_compra) REFERENCES dbo.DetalleCompra(id_detalle));
CREATE TABLE dbo.Recepcion(
    id_recepcion INT IDENTITY(1,1) NOT NULL,
    id_compra    INT NOT NULL,
    fecha        DATE NOT NULL,
    estado       NVARCHAR(10) NOT NULL CONSTRAINT DF_Recepcion_estado DEFAULT N'Pendiente',
    id_usuario   INT NOT NULL,           -- AJUSTE: quién recibe
    CONSTRAINT PK_Recepcion PRIMARY KEY (id_recepcion),
    CONSTRAINT CK_Recepcion_estado CHECK (estado IN (N'Pendiente',N'Confirmada')),
    CONSTRAINT FK_Recepcion_Compra FOREIGN KEY (id_compra) REFERENCES dbo.Compra(id_compra),
    CONSTRAINT FK_Recepcion_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE TABLE dbo.DetalleRecepcion(
    id_detalle        INT IDENTITY(1,1) NOT NULL,
    id_recepcion      INT NOT NULL,
    id_detalle_compra INT NOT NULL,
    cant_recibida     INT NOT NULL,
    cant_danada       INT NOT NULL CONSTRAINT DF_DetRecep_danada DEFAULT 0,
    numero_lote       NVARCHAR(50) NULL,   -- AJUSTE: el lote nace de aquí y el diagrama no tenía estos datos
    fecha_vencimiento DATE NULL,           -- AJUSTE
    CONSTRAINT PK_DetalleRecepcion PRIMARY KEY (id_detalle),
    CONSTRAINT UQ_DetRecep UNIQUE (id_recepcion,id_detalle_compra),
    CONSTRAINT CK_DetRecep_cant CHECK (cant_recibida >= 0 AND cant_danada >= 0 AND cant_danada <= cant_recibida),
    CONSTRAINT FK_DetRecep_Recepcion FOREIGN KEY (id_recepcion) REFERENCES dbo.Recepcion(id_recepcion),
    CONSTRAINT FK_DetRecep_DetCompra FOREIGN KEY (id_detalle_compra) REFERENCES dbo.DetalleCompra(id_detalle));
CREATE TABLE dbo.PagoProveedor(
    id_pago    INT IDENTITY(1,1) NOT NULL,
    id_compra  INT NULL,                 -- pago de una compra...
    id_costo   INT NULL,                 -- AJUSTE: ...o pago del costo adicional que cobra un tercero (exactamente uno de los dos)
    monto      DECIMAL(14,2) NOT NULL,
    fecha      DATE NOT NULL,
    referencia NVARCHAR(60) NULL,
    id_medio   INT NOT NULL,
    id_movimiento_caja INT NULL,         -- relación "genera" (solo pagos en efectivo)
    CONSTRAINT PK_PagoProveedor PRIMARY KEY (id_pago),
    CONSTRAINT CK_Pago_monto CHECK (monto > 0),
    CONSTRAINT CK_Pago_destino CHECK ((id_compra IS NOT NULL AND id_costo IS NULL) OR (id_compra IS NULL AND id_costo IS NOT NULL)),
    CONSTRAINT FK_Pago_Compra FOREIGN KEY (id_compra) REFERENCES dbo.Compra(id_compra),
    CONSTRAINT FK_Pago_Costo FOREIGN KEY (id_costo) REFERENCES dbo.CostoAdicional(id_costo),
    CONSTRAINT FK_Pago_Medio FOREIGN KEY (id_medio) REFERENCES dbo.MedioPago(id_medio),
    CONSTRAINT FK_Pago_MovCaja FOREIGN KEY (id_movimiento_caja) REFERENCES dbo.MovimientoCaja(id_movimiento));
CREATE TABLE dbo.DevolucionProveedor(
    id_devolucion INT IDENTITY(1,1) NOT NULL,
    id_compra     INT NOT NULL,
    fecha         DATE NOT NULL,
    motivo        NVARCHAR(200) NOT NULL,
    compensacion  NVARCHAR(15) NOT NULL,
    CONSTRAINT PK_DevolucionProveedor PRIMARY KEY (id_devolucion),
    CONSTRAINT CK_DevProv_comp CHECK (compensacion IN (N'Reembolso',N'NotaCredito',N'Reposicion')),
    CONSTRAINT FK_DevProv_Compra FOREIGN KEY (id_compra) REFERENCES dbo.Compra(id_compra));
CREATE TABLE dbo.Gasto(
    id_gasto      INT IDENTITY(1,1) NOT NULL,
    tipo          NVARCHAR(15) NOT NULL,
    clasificacion NVARCHAR(80) NOT NULL,
    importe       DECIMAL(14,2) NOT NULL,
    fecha         DATE NOT NULL,
    respaldo      NVARCHAR(100) NOT NULL,
    id_proveedor  INT NULL,
    id_medio      INT NOT NULL,
    id_usuario    INT NOT NULL,          -- AJUSTE: quién registra
    id_movimiento_caja INT NULL,
    CONSTRAINT PK_Gasto PRIMARY KEY (id_gasto),
    CONSTRAINT CK_Gasto_tipo CHECK (tipo IN (N'Operativo',N'CompraInterna')),
    CONSTRAINT CK_Gasto_importe CHECK (importe > 0),
    CONSTRAINT FK_Gasto_Proveedor FOREIGN KEY (id_proveedor) REFERENCES dbo.Proveedor(id_proveedor),
    CONSTRAINT FK_Gasto_Medio FOREIGN KEY (id_medio) REFERENCES dbo.MedioPago(id_medio),
    CONSTRAINT FK_Gasto_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario),
    CONSTRAINT FK_Gasto_MovCaja FOREIGN KEY (id_movimiento_caja) REFERENCES dbo.MovimientoCaja(id_movimiento));
GO

/* ---------------- 8. INVENTARIO ---------------- */
CREATE TABLE dbo.Lote(
    id_lote           INT IDENTITY(1,1) NOT NULL,
    id_producto       INT NOT NULL,
    numero_lote       NVARCHAR(50) NOT NULL,
    fecha_ingreso     DATE NOT NULL CONSTRAINT DF_Lote_ingreso DEFAULT CAST(SYSDATETIME() AS DATE),
    fecha_vencimiento DATE NULL,         -- NULL solo en productos que no controlan lote
    cantidad          INT NOT NULL,
    cantidad_reservada INT NOT NULL CONSTRAINT DF_Lote_reservada DEFAULT 0,   -- AJUSTE: unidades apartadas por ventas pendientes; disponible = cantidad - cantidad_reservada
    estado            NVARCHAR(12) NOT NULL CONSTRAINT DF_Lote_estado DEFAULT N'Disponible',
    id_detalle_recepcion INT NULL,
    CONSTRAINT PK_Lote PRIMARY KEY (id_lote),
    CONSTRAINT UQ_Lote_producto_numero UNIQUE (id_producto,numero_lote),
    CONSTRAINT CK_Lote_cantidad CHECK (cantidad >= 0),
    CONSTRAINT CK_Lote_reservada CHECK (cantidad_reservada >= 0 AND cantidad_reservada <= cantidad),
    CONSTRAINT CK_Lote_estado CHECK (estado IN (N'Disponible',N'Bloqueado',N'Vencido',N'Agotado')),
    CONSTRAINT FK_Lote_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto),
    CONSTRAINT FK_Lote_DetRecep FOREIGN KEY (id_detalle_recepcion) REFERENCES dbo.DetalleRecepcion(id_detalle));
CREATE INDEX IX_Lote_fefo ON dbo.Lote(id_producto, fecha_vencimiento) INCLUDE (cantidad, estado);
CREATE TABLE dbo.MovimientoInventario(
    id_movimiento INT IDENTITY(1,1) NOT NULL,
    id_lote       INT NOT NULL,
    tipo          NVARCHAR(15) NOT NULL,
    cantidad      INT NOT NULL,
    fecha         DATETIME2(0) NOT NULL CONSTRAINT DF_MovInv_fecha DEFAULT SYSDATETIME(),
    motivo        NVARCHAR(200) NOT NULL,
    tipo_origen   NVARCHAR(20) NULL,
    id_origen     INT NULL,
    aprobado_por  INT NULL,              -- AJUSTE: en el diagrama es string; aquí es FK a Usuario
    id_usuario    INT NOT NULL,
    CONSTRAINT PK_MovimientoInventario PRIMARY KEY (id_movimiento),
    CONSTRAINT CK_MovInv_tipo CHECK (tipo IN (N'Entrada',N'Salida',N'AjusteEntrada',N'AjusteSalida')),
    CONSTRAINT CK_MovInv_cantidad CHECK (cantidad > 0),
    CONSTRAINT FK_MovInv_Lote FOREIGN KEY (id_lote) REFERENCES dbo.Lote(id_lote),
    CONSTRAINT FK_MovInv_Aprobador FOREIGN KEY (aprobado_por) REFERENCES dbo.Usuario(id_usuario),
    CONSTRAINT FK_MovInv_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE INDEX IX_MovInv_lote ON dbo.MovimientoInventario(id_lote, fecha);
CREATE TABLE dbo.DetalleDevProveedor(
    id_detalle    INT IDENTITY(1,1) NOT NULL,
    id_devolucion INT NOT NULL,
    id_lote       INT NOT NULL,
    cantidad      INT NOT NULL,
    CONSTRAINT PK_DetalleDevProveedor PRIMARY KEY (id_detalle),
    CONSTRAINT UQ_DetDevProv UNIQUE (id_devolucion,id_lote),
    CONSTRAINT CK_DetDevProv_cant CHECK (cantidad > 0),
    CONSTRAINT FK_DetDevProv_Dev FOREIGN KEY (id_devolucion) REFERENCES dbo.DevolucionProveedor(id_devolucion),
    CONSTRAINT FK_DetDevProv_Lote FOREIGN KEY (id_lote) REFERENCES dbo.Lote(id_lote));
GO

/* ---------------- 9. PROMOCIONES ---------------- */
CREATE TABLE dbo.Campana(
    id_campana   INT IDENTITY(1,1) NOT NULL,
    nombre       NVARCHAR(100) NOT NULL,
    tipo         NVARCHAR(40)  NOT NULL,
    fecha_inicio DATE NOT NULL,
    fecha_fin    DATE NOT NULL,
    estado       NVARCHAR(12) NOT NULL CONSTRAINT DF_Campana_estado DEFAULT N'Pendiente',
    CONSTRAINT PK_Campana PRIMARY KEY (id_campana),
    CONSTRAINT CK_Campana_fechas CHECK (fecha_fin >= fecha_inicio),
    CONSTRAINT CK_Campana_estado CHECK (estado IN (N'Pendiente',N'Vigente',N'Finalizada',N'Desactivada')));
CREATE TABLE dbo.Promocion(
    id_promocion   INT IDENTITY(1,1) NOT NULL,
    id_campana     INT NOT NULL,
    nombre         NVARCHAR(100) NOT NULL,          -- AJUSTE (CU-37)
    tipo_descuento NVARCHAR(12) NOT NULL,
    valor          DECIMAL(12,2) NOT NULL,
    estado         NVARCHAR(10) NOT NULL CONSTRAINT DF_Promocion_estado DEFAULT N'Activa',  -- AJUSTE (CU-44)
    CONSTRAINT PK_Promocion PRIMARY KEY (id_promocion),
    CONSTRAINT CK_Promocion_tipo CHECK (tipo_descuento IN (N'Porcentaje',N'Monto')),
    CONSTRAINT CK_Promocion_valor CHECK (valor > 0 AND (tipo_descuento <> N'Porcentaje' OR valor <= 100)),
    CONSTRAINT CK_Promocion_estado CHECK (estado IN (N'Activa',N'Inactiva')),
    CONSTRAINT FK_Promocion_Campana FOREIGN KEY (id_campana) REFERENCES dbo.Campana(id_campana));
CREATE TABLE dbo.ProductoPromocion(
    id           INT IDENTITY(1,1) NOT NULL,
    id_promocion INT NOT NULL,
    id_producto  INT NOT NULL,
    excluido     BIT NOT NULL CONSTRAINT DF_ProdPromo_excl DEFAULT 0,
    CONSTRAINT PK_ProductoPromocion PRIMARY KEY (id),
    CONSTRAINT UQ_ProdPromo UNIQUE (id_promocion,id_producto),
    CONSTRAINT FK_ProdPromo_Promocion FOREIGN KEY (id_promocion) REFERENCES dbo.Promocion(id_promocion),
    CONSTRAINT FK_ProdPromo_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto));
GO

/* ---------------- 10. VENTAS ---------------- */
CREATE TABLE dbo.Venta(
    id_venta         INT IDENTITY(1,1) NOT NULL,
    fecha            DATETIME2(0) NOT NULL CONSTRAINT DF_Venta_fecha DEFAULT SYSDATETIME(),
    total            DECIMAL(14,2) NOT NULL CONSTRAINT DF_Venta_total DEFAULT 0,
    descuento_total  DECIMAL(14,2) NOT NULL CONSTRAINT DF_Venta_desc DEFAULT 0,
    estado           NVARCHAR(12) NOT NULL CONSTRAINT DF_Venta_estado DEFAULT N'Pendiente',
    motivo_anulacion NVARCHAR(200) NULL,
    condicion        NVARCHAR(10) NOT NULL CONSTRAINT DF_Venta_condicion DEFAULT N'Contado',  -- AJUSTE
    id_usuario       INT NOT NULL,
    id_sesion        INT NOT NULL,
    id_cliente       INT NULL,
    CONSTRAINT PK_Venta PRIMARY KEY (id_venta),
    CONSTRAINT CK_Venta_total CHECK (total >= 0 AND descuento_total >= 0),
    CONSTRAINT CK_Venta_estado CHECK (estado IN (N'Pendiente',N'Confirmada',N'Anulada')),
    CONSTRAINT CK_Venta_condicion CHECK (condicion IN (N'Contado',N'Credito')),
    CONSTRAINT CK_Venta_anulacion CHECK (estado <> N'Anulada' OR motivo_anulacion IS NOT NULL),
    CONSTRAINT CK_Venta_credito_cliente CHECK (condicion <> N'Credito' OR id_cliente IS NOT NULL),
    CONSTRAINT FK_Venta_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario),
    CONSTRAINT FK_Venta_Sesion FOREIGN KEY (id_sesion) REFERENCES dbo.SesionCaja(id_sesion),
    CONSTRAINT FK_Venta_Cliente FOREIGN KEY (id_cliente) REFERENCES dbo.Cliente(id_cliente));
CREATE INDEX IX_Venta_fecha ON dbo.Venta(fecha);
CREATE INDEX IX_Venta_sesion ON dbo.Venta(id_sesion);
CREATE TABLE dbo.DetalleVenta(
    id_detalle       INT IDENTITY(1,1) NOT NULL,
    id_venta         INT NOT NULL,
    id_producto      INT NOT NULL,
    id_lote          INT NOT NULL,
    cantidad         INT NOT NULL,
    precio_original  DECIMAL(12,2) NOT NULL,
    descuento_promo  DECIMAL(12,2) NOT NULL CONSTRAINT DF_DetVenta_promo DEFAULT 0,   -- importe total de la línea
    descuento_manual DECIMAL(12,2) NOT NULL CONSTRAINT DF_DetVenta_manual DEFAULT 0,  -- importe total de la línea
    subtotal AS (CAST(cantidad * precio_original - descuento_promo - descuento_manual AS DECIMAL(14,2))) PERSISTED,
    id_promocion     INT NULL,
    CONSTRAINT PK_DetalleVenta PRIMARY KEY (id_detalle),
    CONSTRAINT CK_DetVenta_cantidad CHECK (cantidad > 0),
    CONSTRAINT CK_DetVenta_precio CHECK (precio_original >= 0),
    CONSTRAINT CK_DetVenta_descuentos CHECK (descuento_promo >= 0 AND descuento_manual >= 0
                                         AND descuento_promo + descuento_manual <= cantidad * precio_original),
    CONSTRAINT FK_DetVenta_Venta FOREIGN KEY (id_venta) REFERENCES dbo.Venta(id_venta),
    CONSTRAINT FK_DetVenta_Producto FOREIGN KEY (id_producto) REFERENCES dbo.Producto(id_producto),
    CONSTRAINT FK_DetVenta_Lote FOREIGN KEY (id_lote) REFERENCES dbo.Lote(id_lote),
    CONSTRAINT FK_DetVenta_Promocion FOREIGN KEY (id_promocion) REFERENCES dbo.Promocion(id_promocion));
CREATE INDEX IX_DetVenta_venta ON dbo.DetalleVenta(id_venta);
CREATE TABLE dbo.Cobro(
    id_cobro   INT IDENTITY(1,1) NOT NULL,
    id_venta   INT NOT NULL,
    id_medio   INT NOT NULL,
    id_sesion  INT NULL,                 -- obligatorio cuando el medio es efectivo (lo valida el procedimiento)
    monto      DECIMAL(14,2) NOT NULL,
    fecha      DATETIME2(0) NOT NULL CONSTRAINT DF_Cobro_fecha DEFAULT SYSDATETIME(),
    referencia NVARCHAR(60) NULL,
    posterior  BIT NOT NULL CONSTRAINT DF_Cobro_posterior DEFAULT 0,   -- AJUSTE: 1 = cobro de un saldo a crédito
    CONSTRAINT PK_Cobro PRIMARY KEY (id_cobro),
    CONSTRAINT CK_Cobro_monto CHECK (monto > 0),
    CONSTRAINT FK_Cobro_Venta FOREIGN KEY (id_venta) REFERENCES dbo.Venta(id_venta),
    CONSTRAINT FK_Cobro_Medio FOREIGN KEY (id_medio) REFERENCES dbo.MedioPago(id_medio),
    CONSTRAINT FK_Cobro_Sesion FOREIGN KEY (id_sesion) REFERENCES dbo.SesionCaja(id_sesion));
CREATE INDEX IX_Cobro_venta ON dbo.Cobro(id_venta);
CREATE TABLE dbo.CuentaPorCobrar(
    id_cuenta      INT IDENTITY(1,1) NOT NULL,
    id_cliente     INT NOT NULL,
    id_venta       INT NOT NULL,
    monto_original DECIMAL(14,2) NOT NULL,   -- AJUSTE
    saldo          DECIMAL(14,2) NOT NULL,
    vencimiento    DATE NOT NULL,
    estado         NVARCHAR(10) NOT NULL CONSTRAINT DF_CxC_estado DEFAULT N'Pendiente',
    CONSTRAINT PK_CuentaPorCobrar PRIMARY KEY (id_cuenta),
    CONSTRAINT UQ_CxC_venta UNIQUE (id_venta),
    CONSTRAINT CK_CxC_montos CHECK (monto_original > 0 AND saldo >= 0 AND saldo <= monto_original),
    CONSTRAINT CK_CxC_estado CHECK (estado IN (N'Pendiente',N'Pagada',N'Vencida')),
    CONSTRAINT FK_CxC_Cliente FOREIGN KEY (id_cliente) REFERENCES dbo.Cliente(id_cliente),
    CONSTRAINT FK_CxC_Venta FOREIGN KEY (id_venta) REFERENCES dbo.Venta(id_venta));
CREATE TABLE dbo.DevolucionVenta(
    id_devolucion INT IDENTITY(1,1) NOT NULL,
    id_venta      INT NOT NULL,
    fecha         DATE NOT NULL,
    motivo        NVARCHAR(200) NOT NULL,
    tipo_efecto   NVARCHAR(15) NOT NULL,
    id_usuario    INT NOT NULL,          -- AJUSTE
    CONSTRAINT PK_DevolucionVenta PRIMARY KEY (id_devolucion),
    CONSTRAINT CK_DevVenta_efecto CHECK (tipo_efecto IN (N'Reembolso',N'Cambio',N'NotaCredito')),
    CONSTRAINT FK_DevVenta_Venta FOREIGN KEY (id_venta) REFERENCES dbo.Venta(id_venta),
    CONSTRAINT FK_DevVenta_Usuario FOREIGN KEY (id_usuario) REFERENCES dbo.Usuario(id_usuario));
CREATE TABLE dbo.DetalleDevVenta(
    id_detalle       INT IDENTITY(1,1) NOT NULL,
    id_devolucion    INT NOT NULL,
    id_detalle_venta INT NOT NULL,
    cantidad         INT NOT NULL,
    estado_producto  NVARCHAR(12) NOT NULL,
    CONSTRAINT PK_DetalleDevVenta PRIMARY KEY (id_detalle),
    CONSTRAINT CK_DetDevVenta_cant CHECK (cantidad > 0),
    CONSTRAINT CK_DetDevVenta_estado CHECK (estado_producto IN (N'Reutilizable',N'Danado')),
    CONSTRAINT FK_DetDevVenta_Dev FOREIGN KEY (id_devolucion) REFERENCES dbo.DevolucionVenta(id_devolucion),
    CONSTRAINT FK_DetDevVenta_DetVenta FOREIGN KEY (id_detalle_venta) REFERENCES dbo.DetalleVenta(id_detalle));
GO

/* ---------------- 11. ACTIVOS FIJOS ---------------- */
CREATE TABLE dbo.ActivoFijo(
    id_activo           INT IDENTITY(1,1) NOT NULL,
    descripcion         NVARCHAR(150) NOT NULL,
    costo               DECIMAL(14,2) NOT NULL,
    fecha_adquisicion   DATE NOT NULL,
    vida_util           INT NOT NULL,          -- en meses
    metodo_depreciacion NVARCHAR(15) NOT NULL CONSTRAINT DF_Activo_metodo DEFAULT N'LineaRecta',
    estado              NVARCHAR(12) NOT NULL CONSTRAINT DF_Activo_estado DEFAULT N'EnUso',
    depreciacion_acumulada DECIMAL(14,2) NOT NULL CONSTRAINT DF_Activo_dep DEFAULT 0,   -- AJUSTE
    id_detalle_compra   INT NULL,
    CONSTRAINT PK_ActivoFijo PRIMARY KEY (id_activo),
    CONSTRAINT CK_Activo_costo CHECK (costo > 0),
    CONSTRAINT CK_Activo_vida CHECK (vida_util > 0),
    CONSTRAINT CK_Activo_metodo CHECK (metodo_depreciacion IN (N'LineaRecta')),
    CONSTRAINT CK_Activo_estado CHECK (estado IN (N'EnUso',N'DadoDeBaja')),
    CONSTRAINT CK_Activo_dep CHECK (depreciacion_acumulada >= 0 AND depreciacion_acumulada <= costo),
    CONSTRAINT FK_Activo_DetCompra FOREIGN KEY (id_detalle_compra) REFERENCES dbo.DetalleCompra(id_detalle));
GO
