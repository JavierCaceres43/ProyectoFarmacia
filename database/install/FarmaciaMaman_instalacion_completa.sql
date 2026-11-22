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

/* =====================================================================
   FARMACIA MAMAN - Script 02: datos iniciales
   Roles, permisos, parámetros, administradora, caja, medios de pago,
   plan de cuentas de ejemplo, modelos contables y periodos 2026.
   IMPORTANTE: el plan de cuentas es un ejemplo; debe ajustarlo el contador.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;

/* Roles */
INSERT dbo.Rol(nombre) VALUES (N'Administradora'),(N'Personal de atención'),(N'Responsable contable');

/* Permisos */
INSERT dbo.Permiso(nombre) VALUES
(N'USUARIOS_GESTIONAR'),(N'ROLES_GESTIONAR'),(N'PARAMETROS_GESTIONAR'),(N'HISTORIAL_VER'),(N'RESPALDO_GENERAR'),
(N'PRODUCTOS_GESTIONAR'),(N'PRODUCTOS_CONSULTAR'),(N'PROVEEDORES_GESTIONAR'),(N'CLIENTES_GESTIONAR'),
(N'COMPRAS_REGISTRAR'),(N'COMPRAS_PAGAR'),(N'COMPRAS_CONSULTAR'),(N'RECEPCION_REGISTRAR'),(N'GASTOS_REGISTRAR'),
(N'INVENTARIO_CONSULTAR'),(N'INVENTARIO_AJUSTAR'),(N'INVENTARIO_AJUSTE_APROBAR'),
(N'VENTAS_REGISTRAR'),(N'VENTAS_CONSULTAR'),(N'VENTAS_ANULAR'),(N'VENTAS_DEVOLVER'),(N'DESCUENTO_MANUAL'),(N'CREDITO_GESTIONAR'),
(N'PROMOCIONES_GESTIONAR'),(N'CAJA_OPERAR'),(N'CAJA_CONSULTAR'),(N'MEDIOS_PAGO_GESTIONAR'),
(N'CONTABILIDAD_GESTIONAR'),(N'CONTABILIDAD_CONSULTAR'),(N'PERIODOS_GESTIONAR'),(N'ACTIVOS_GESTIONAR'),(N'REPORTES_VER');

/* Administradora: todos los permisos */
INSERT dbo.RolPermiso SELECT r.id_rol, p.id_permiso FROM dbo.Rol r CROSS JOIN dbo.Permiso p WHERE r.nombre = N'Administradora';
/* Personal de atención */
INSERT dbo.RolPermiso SELECT r.id_rol, p.id_permiso FROM dbo.Rol r JOIN dbo.Permiso p ON p.nombre IN
 (N'PRODUCTOS_CONSULTAR',N'CLIENTES_GESTIONAR',N'VENTAS_REGISTRAR',N'VENTAS_CONSULTAR',N'VENTAS_DEVOLVER',
  N'INVENTARIO_CONSULTAR',N'INVENTARIO_AJUSTAR',N'RECEPCION_REGISTRAR',N'GASTOS_REGISTRAR',N'CAJA_OPERAR',N'CREDITO_GESTIONAR')
 WHERE r.nombre = N'Personal de atención';
/* Responsable contable */
INSERT dbo.RolPermiso SELECT r.id_rol, p.id_permiso FROM dbo.Rol r JOIN dbo.Permiso p ON p.nombre IN
 (N'CONTABILIDAD_GESTIONAR',N'CONTABILIDAD_CONSULTAR',N'PERIODOS_GESTIONAR',N'ACTIVOS_GESTIONAR',N'MEDIOS_PAGO_GESTIONAR',
  N'REPORTES_VER',N'COMPRAS_CONSULTAR',N'VENTAS_CONSULTAR',N'CAJA_CONSULTAR',N'INVENTARIO_CONSULTAR',N'HISTORIAL_VER')
 WHERE r.nombre = N'Responsable contable';

/* Parámetros */
INSERT dbo.Parametro(clave,valor,descripcion) VALUES
(N'MAX_INTENTOS_FALLIDOS',N'3',N'Intentos de ingreso fallidos antes de bloquear la cuenta'),
(N'MINUTOS_BLOQUEO',N'15',N'Minutos de bloqueo tras superar los intentos fallidos'),
(N'DIAS_ALERTA_VENCIMIENTO',N'60',N'Días de anticipación para alertar productos por vencer'),
(N'DESCUENTO_MANUAL_MAX_PORC',N'10',N'Porcentaje máximo de descuento manual por línea sin permiso especial'),
(N'DESCUENTO_PROMO_MAX_PORC',N'50',N'Porcentaje máximo de descuento permitido en una promoción'),
(N'MINUTOS_RESERVA',N'30',N'Minutos que una venta pendiente sin cobros conserva las unidades reservadas antes de liberarse'),
(N'MARGEN_MINIMO_PORC',N'10',N'Margen mínimo sobre el costo: se avisa cuando el precio de venta no lo cubre'),
(N'DIAS_CREDITO_DEFECTO',N'30',N'Plazo de crédito por defecto para ventas a crédito'),
(N'MINUTOS_INACTIVIDAD',N'15',N'Minutos de inactividad antes de cerrar la sesión (lo aplica la aplicación)');

/* Administradora inicial: la aplicación debe reemplazar el hash y exigir el cambio de clave */
INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,debe_cambiar_clave,id_rol)
SELECT N'Administradora',N'admin',N'REEMPLAZAR_POR_HASH_GENERADO_POR_LA_APLICACION',1,id_rol FROM dbo.Rol WHERE nombre = N'Administradora';

/* Plan de cuentas de ejemplo */
INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES
(N'1.1.1',N'Caja',N'Activo',N'Deudora'),
(N'1.1.2',N'Bancos',N'Activo',N'Deudora'),
(N'1.1.3',N'Cuentas por cobrar clientes',N'Activo',N'Deudora'),
(N'1.1.4',N'Inventario de mercaderías',N'Activo',N'Deudora'),
(N'1.2.1',N'Activos fijos',N'Activo',N'Deudora'),
(N'1.2.2',N'Depreciación acumulada',N'Activo',N'Acreedora'),
(N'2.1.1',N'Cuentas por pagar proveedores',N'Pasivo',N'Acreedora'),
(N'3.1.1',N'Capital',N'Patrimonio',N'Acreedora'),
(N'4.1.1',N'Ventas',N'Ingreso',N'Acreedora'),
(N'5.1.1',N'Costo de ventas',N'Gasto',N'Deudora'),
(N'5.2.1',N'Gastos operativos',N'Gasto',N'Deudora'),
(N'5.2.2',N'Suministros y otros gastos de compras',N'Gasto',N'Deudora'),
(N'5.2.3',N'Gasto por depreciación',N'Gasto',N'Deudora');

/* Medios de pago */
INSERT dbo.MedioPago(nombre,tipo,exige_referencia,id_cuenta_contable)
SELECT v.n, v.t, v.r, c.id_cuenta FROM (VALUES
 (N'Efectivo',N'Efectivo',0,N'1.1.1'),(N'Transferencia bancaria',N'NoEfectivo',1,N'1.1.2'),
 (N'QR',N'NoEfectivo',1,N'1.1.2'),(N'Tarjeta',N'NoEfectivo',1,N'1.1.2')) v(n,t,r,cod)
JOIN dbo.CuentaContable c ON c.codigo = v.cod;

/* Caja */
INSERT dbo.Caja(nombre) VALUES (N'Caja principal');

/* Modelos contables v1 (activos) */
INSERT dbo.ModeloContable(tipo_operacion,version,estado) VALUES
(N'Venta',1,N'Activo'),(N'Compra',1,N'Activo'),(N'PagoProveedor',1,N'Activo'),
(N'Gasto',1,N'Activo'),(N'CobroCredito',1,N'Activo'),(N'Depreciacion',1,N'Activo'),
(N'CostoTercero',1,N'Activo'),(N'CostoPropio',1,N'Activo');

INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base)
SELECT m.id_modelo, c.id_cuenta, v.lado, v.base
FROM (VALUES
 (N'Venta',N'',        'D',N'COBRADO'),   -- cuenta = la del medio de pago
 (N'Venta',N'1.1.3',   'D',N'CREDITO'),
 (N'Venta',N'4.1.1',   'H',N'TOTAL'),
 (N'Venta',N'5.1.1',   'D',N'COSTO'),
 (N'Venta',N'1.1.4',   'H',N'COSTO'),
 (N'Compra',N'1.1.4',  'D',N'MERCADERIA'),
 (N'Compra',N'1.2.1',  'D',N'DURABLE'),
 (N'Compra',N'5.2.2',  'D',N'OTROS'),
 (N'Compra',N'2.1.1',  'H',N'TOTAL'),
 (N'PagoProveedor',N'2.1.1','D',N'MONTO'),
 (N'PagoProveedor',N'','H',N'MONTO'),
 (N'Gasto',N'5.2.1',   'D',N'IMPORTE'),
 (N'Gasto',N'',        'H',N'IMPORTE'),
 (N'CobroCredito',N'', 'D',N'MONTO'),
 (N'CobroCredito',N'1.1.3','H',N'MONTO'),
 (N'Depreciacion',N'5.2.3','D',N'DEPRECIACION'),
 (N'Depreciacion',N'1.2.2','H',N'DEPRECIACION'),
 (N'CostoTercero',N'1.1.4','D',N'IMPORTE'),   -- el flete cobrado por un tercero se suma al inventario y queda como deuda con él
 (N'CostoTercero',N'2.1.1','H',N'IMPORTE'),
 (N'CostoPropio',N'1.1.4','D',N'IMPORTE'),    -- lo que paga la propia farmacia se suma al inventario y sale del medio de pago
 (N'CostoPropio',N'','H',N'IMPORTE')) v(op,cod,lado,base)
JOIN dbo.ModeloContable m ON m.tipo_operacion = v.op AND m.version = 1
LEFT JOIN dbo.CuentaContable c ON c.codigo = v.cod;

/* Periodos contables 2026 */
INSERT dbo.PeriodoContable(mes,anio)
SELECT n, 2026 FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) m(n);
GO
SELECT N'Datos iniciales cargados' AS resultado,
       (SELECT COUNT(*) FROM dbo.Permiso) AS permisos,
       (SELECT COUNT(*) FROM dbo.CuentaContable) AS cuentas,
       (SELECT COUNT(*) FROM dbo.DetalleModeloContable) AS lineas_modelo;
GO

/* =====================================================================
   FARMACIA MAMAN - Script 03: funciones auxiliares y procedimientos de
   Seguridad (CU-01..05, 63..65), Catálogo (CU-06..11) y Terceros (CU-12, 13)
   Convención: usp_<Entidad>_<Acción>. Los errores de negocio usan THROW 50001+.
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Funciones auxiliares ---------- */
CREATE OR ALTER FUNCTION dbo.fn_TienePermiso(@id_usuario INT, @permiso NVARCHAR(60))
RETURNS BIT AS
BEGIN
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM dbo.Usuario u
        JOIN dbo.RolPermiso rp ON rp.id_rol = u.id_rol
        JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso
        WHERE u.id_usuario = @id_usuario AND u.estado = N'Habilitado' AND p.nombre = @permiso) THEN 1 ELSE 0 END;
END;
GO
-- Verdadero si el usuario tiene al menos uno de los dos permisos (para operaciones que admiten dos roles distintos)
CREATE OR ALTER FUNCTION dbo.fn_TieneAlgunPermiso(@id_usuario INT, @permiso1 NVARCHAR(60), @permiso2 NVARCHAR(60))
RETURNS BIT AS
BEGIN
    RETURN CASE WHEN dbo.fn_TienePermiso(@id_usuario, @permiso1) = 1 OR dbo.fn_TienePermiso(@id_usuario, @permiso2) = 1 THEN 1 ELSE 0 END;
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_ParametroInt(@clave NVARCHAR(50), @defecto INT)
RETURNS INT AS
BEGIN
    DECLARE @v NVARCHAR(200) = (SELECT valor FROM dbo.Parametro WHERE clave = @clave);
    RETURN COALESCE(TRY_CAST(@v AS INT), @defecto);
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Historial_Registrar
    @id_usuario INT, @modulo NVARCHAR(40), @accion NVARCHAR(100), @referencia NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.HistorialActividad(modulo,accion,referencia,id_usuario) VALUES (@modulo,@accion,@referencia,@id_usuario);
END;
GO

/* ================= SEGURIDAD ================= */
-- CU-01: la aplicación obtiene el hash, lo verifica y luego informa el resultado con usp_Usuario_RegistrarIngreso
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_ObtenerCredencial @usuario NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.id_usuario, u.nombre, u.contrasena_cifrada, u.estado, u.debe_cambiar_clave, u.id_rol, r.nombre AS rol,
           CAST(CASE WHEN u.bloqueado_hasta > SYSDATETIME() THEN 1 ELSE 0 END AS BIT) AS bloqueado, u.bloqueado_hasta
    FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol
    WHERE u.usuario = @usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_RegistrarIngreso @id_usuario INT, @exitoso BIT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @max INT = dbo.fn_ParametroInt(N'MAX_INTENTOS_FALLIDOS',3), @min INT = dbo.fn_ParametroInt(N'MINUTOS_BLOQUEO',15);
    DECLARE @intentos INT, @estado NVARCHAR(15), @bloqueado BIT = 0;
    SELECT @intentos = intentos_fallidos, @estado = estado FROM dbo.Usuario WHERE id_usuario = @id_usuario;
    IF @estado IS NULL THROW 50001, N'El usuario no existe.', 1;
    IF @estado <> N'Habilitado' THROW 50001, N'El usuario está deshabilitado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND bloqueado_hasta > SYSDATETIME())
        THROW 50001, N'La cuenta está bloqueada temporalmente.', 1;
    IF @exitoso = 1
    BEGIN
        UPDATE dbo.Usuario SET intentos_fallidos = 0, bloqueado_hasta = NULL WHERE id_usuario = @id_usuario;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Inicio de sesión', NULL;
    END
    ELSE
    BEGIN
        SET @intentos += 1;
        IF @intentos >= @max
        BEGIN
            UPDATE dbo.Usuario SET intentos_fallidos = 0, bloqueado_hasta = DATEADD(MINUTE,@min,SYSDATETIME()) WHERE id_usuario = @id_usuario;
            SET @bloqueado = 1;
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Cuenta bloqueada por intentos fallidos', NULL;
        END
        ELSE
        BEGIN
            UPDATE dbo.Usuario SET intentos_fallidos = @intentos WHERE id_usuario = @id_usuario;
            EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Intento de ingreso fallido', NULL;
        END
    END
    SELECT @bloqueado AS bloqueado, CASE WHEN @exitoso = 1 THEN @max ELSE CASE WHEN @bloqueado = 1 THEN 0 ELSE @max - @intentos END END AS intentos_restantes;
END;
GO
-- CU-02
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_CerrarSesion @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Seguridad', N'Cierre de sesión', NULL;
END;
GO
-- CU-03: la aplicación valida antes la contraseña actual y la política; aquí solo se guarda el nuevo hash
-- Cambio propio (el usuario elige su contraseña) o restablecimiento por quien gestiona usuarios, que obliga a elegir otra en el siguiente ingreso
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_CambiarContrasena @id_usuario INT, @nueva_hash NVARCHAR(255), @id_usuario_actor INT
AS BEGIN
    SET NOCOUNT ON;
    IF @id_usuario_actor <> @id_usuario AND dbo.fn_TienePermiso(@id_usuario_actor, N'USUARIOS_GESTIONAR') = 0
        THROW 50003, N'Solo el propio usuario o quien gestiona usuarios puede cambiar la contraseña.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Usuario WHERE id_usuario = @id_usuario AND estado = N'Habilitado') THROW 50001, N'Usuario inexistente o deshabilitado.', 1;
    IF NULLIF(LTRIM(RTRIM(@nueva_hash)),N'') IS NULL THROW 50001, N'La contraseña no puede estar vacía.', 1;
    UPDATE dbo.Usuario SET contrasena_cifrada = @nueva_hash, debe_cambiar_clave = CASE WHEN @id_usuario_actor = @id_usuario THEN 0 ELSE 1 END WHERE id_usuario = @id_usuario;
    EXEC dbo.usp_Historial_Registrar @id_usuario_actor, N'Seguridad', CASE WHEN @id_usuario_actor = @id_usuario THEN N'Cambio de contraseña' ELSE N'Restablecimiento de contraseña' END, @id_usuario;
END;
GO
-- CU-04
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Registrar
    @nombre NVARCHAR(100), @usuario NVARCHAR(50), @contrasena_cifrada NVARCHAR(255), @id_rol INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Usuario WHERE usuario = @usuario) THROW 50001, N'Ya existe un usuario con ese nombre de acceso.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol indicado no existe.', 1;
    INSERT dbo.Usuario(nombre,usuario,contrasena_cifrada,debe_cambiar_clave,id_rol) VALUES (@nombre,@usuario,@contrasena_cifrada,1,@id_rol);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario registrado', @usuario;
    SELECT @id AS id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Modificar @id_usuario INT, @nombre NVARCHAR(100), @id_rol INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol indicado no existe.', 1;
    UPDATE dbo.Usuario SET nombre = @nombre, id_rol = @id_rol WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario modificado', @id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Habilitar @id_usuario INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    UPDATE dbo.Usuario SET estado = N'Habilitado', intentos_fallidos = 0, bloqueado_hasta = NULL WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario habilitado', @id_usuario;
END;
GO
-- RN: no se puede deshabilitar a la única administradora activa
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Deshabilitar @id_usuario INT, @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar usuarios.', 1;
    IF dbo.fn_TienePermiso(@id_usuario, N'USUARIOS_GESTIONAR') = 1
       AND NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.id_usuario <> @id_usuario AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
        THROW 50001, N'No se puede deshabilitar a la única administradora activa.', 1;
    UPDATE dbo.Usuario SET estado = N'Deshabilitado' WHERE id_usuario = @id_usuario;
    IF @@ROWCOUNT = 0 THROW 50001, N'El usuario no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Usuario deshabilitado', @id_usuario;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_Listar @estado NVARCHAR(15) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'USUARIOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los usuarios.', 1;
    SELECT u.id_usuario, u.nombre, u.usuario, u.estado, r.nombre AS rol, u.bloqueado_hasta
    FROM dbo.Usuario u JOIN dbo.Rol r ON r.id_rol = u.id_rol WHERE @estado IS NULL OR u.estado = @estado ORDER BY u.nombre;
END;
GO
-- CU-05
CREATE OR ALTER PROCEDURE dbo.usp_Usuario_TienePermiso @id_usuario INT, @permiso NVARCHAR(60)
AS BEGIN SET NOCOUNT ON; SELECT dbo.fn_TienePermiso(@id_usuario,@permiso) AS tiene_permiso; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Rol_Registrar @nombre NVARCHAR(50), @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar roles.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Rol WHERE nombre = @nombre) THROW 50001, N'Ya existe un rol con ese nombre.', 1;
    INSERT dbo.Rol(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_rol;
END;
GO
-- @ids_permisos: lista separada por comas, por ejemplo N'1,2,5'. Reemplaza los permisos actuales del rol.
CREATE OR ALTER PROCEDURE dbo.usp_Rol_AsignarPermisos @id_rol INT, @ids_permisos NVARCHAR(MAX), @id_usuario_admin INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario_admin, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar roles.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rol WHERE id_rol = @id_rol) THROW 50001, N'El rol no existe.', 1;
    BEGIN TRAN;
        DELETE dbo.RolPermiso WHERE id_rol = @id_rol;
        INSERT dbo.RolPermiso(id_rol,id_permiso)
        SELECT DISTINCT @id_rol, p.id_permiso FROM STRING_SPLIT(@ids_permisos, N',') s
        JOIN dbo.Permiso p ON p.id_permiso = TRY_CAST(LTRIM(RTRIM(s.value)) AS INT);
        -- la administradora no puede quedarse sin gestionar usuarios
        IF NOT EXISTS (SELECT 1 FROM dbo.Usuario u WHERE u.estado = N'Habilitado' AND dbo.fn_TienePermiso(u.id_usuario, N'USUARIOS_GESTIONAR') = 1)
            THROW 50001, N'El cambio dejaría al sistema sin ningún usuario que pueda gestionar usuarios.', 1;
        EXEC dbo.usp_Historial_Registrar @id_usuario_admin, N'Seguridad', N'Permisos de rol actualizados', @id_rol;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Rol_ConsultarPermisos @id_rol INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los roles.', 1;
    SELECT p.id_permiso, p.nombre FROM dbo.RolPermiso rp JOIN dbo.Permiso p ON p.id_permiso = rp.id_permiso WHERE rp.id_rol = @id_rol ORDER BY p.nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Permiso_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'ROLES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los permisos.', 1; SELECT id_permiso, nombre FROM dbo.Permiso ORDER BY nombre; END;
GO
-- CU-63
CREATE OR ALTER PROCEDURE dbo.usp_Historial_Consultar
    @id_usuario_consulta INT, @desde DATETIME2 = NULL, @hasta DATETIME2 = NULL, @id_usuario INT = NULL, @modulo NVARCHAR(40) = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'HISTORIAL_VER') = 0 THROW 50003, N'No tiene permiso para ver el historial.', 1;
    SELECT TOP (1000) h.id_historial, h.fecha_hora, u.usuario, h.modulo, h.accion, h.referencia
    FROM dbo.HistorialActividad h LEFT JOIN dbo.Usuario u ON u.id_usuario = h.id_usuario
    WHERE (@desde IS NULL OR h.fecha_hora >= @desde) AND (@hasta IS NULL OR h.fecha_hora < @hasta)
      AND (@id_usuario IS NULL OR h.id_usuario = @id_usuario) AND (@modulo IS NULL OR h.modulo = @modulo)
    ORDER BY h.fecha_hora DESC, h.id_historial DESC;
END;
GO
-- CU-65
CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para ver los parámetros.', 1; SELECT clave, valor, descripcion FROM dbo.Parametro ORDER BY clave; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Parametro_Modificar @clave NVARCHAR(50), @valor NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para modificar parámetros.', 1;
    IF NULLIF(LTRIM(RTRIM(@valor)),N'') IS NULL THROW 50001, N'El valor no puede estar vacío.', 1;
    UPDATE dbo.Parametro SET valor = @valor WHERE clave = @clave;
    IF @@ROWCOUNT = 0 THROW 50001, N'El parámetro no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Parámetro modificado', @clave;
END;
GO
-- CU-64: @carpeta debe terminar en \ y ser accesible por la cuenta del servicio de SQL Server
CREATE OR ALTER PROCEDURE dbo.usp_Respaldo_Generar @carpeta NVARCHAR(260), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RESPALDO_GENERAR') = 0 THROW 50003, N'No tiene permiso para generar respaldos.', 1;
    DECLARE @archivo NVARCHAR(400) = @carpeta + N'FarmaciaMaman_' + FORMAT(SYSDATETIME(), N'yyyyMMdd_HHmmss') + N'.bak';
    BACKUP DATABASE FarmaciaMaman TO DISK = @archivo WITH INIT, CHECKSUM;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Administración', N'Respaldo generado', @archivo;
    SELECT @archivo AS archivo;
END;
GO

/* ================= CATÁLOGO ================= */
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Registrar @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    INSERT dbo.Categoria(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_categoria;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Modificar @id_categoria INT, @nombre NVARCHAR(80), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Categoria WHERE nombre = @nombre AND id_categoria <> @id_categoria) THROW 50001, N'Ya existe una categoría con ese nombre.', 1;
    UPDATE dbo.Categoria SET nombre = @nombre WHERE id_categoria = @id_categoria;
    IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Deshabilitar @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Categoria SET estado = N'Deshabilitada' WHERE id_categoria = @id_categoria;
    IF @@ROWCOUNT = 0 THROW 50001, N'La categoría no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Categoria_Listar @solo_habilitadas BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1; SELECT id_categoria, nombre, estado FROM dbo.Categoria WHERE @solo_habilitadas = 0 OR estado = N'Habilitada' ORDER BY nombre; END;
GO
-- CU-07
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Registrar
    @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2),
    @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Categoria WHERE id_categoria = @id_categoria AND estado = N'Habilitada') THROW 50001, N'La categoría no existe o está deshabilitada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion) THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    INSERT dbo.Producto(nombre,marca,presentacion,precio_costo,precio_venta,controla_lote,stock_minimo,id_categoria)
    VALUES (@nombre,@marca,@presentacion,COALESCE(@precio_costo,0),@precio_venta,@controla_lote,COALESCE(@stock_minimo,0),@id_categoria);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto registrado', @id;
    SELECT @id AS id_producto;
END;
GO
-- CU-09: los cambios de precio no alteran ventas pasadas (DetalleVenta guarda su precio_original)
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Modificar
    @id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4),
    @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF @precio_venta IS NULL OR @precio_venta <= 0 THROW 50001, N'El precio de venta debe ser mayor que cero.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre = @nombre AND marca = @marca AND presentacion = @presentacion AND id_producto <> @id_producto)
        THROW 50001, N'Ya existe ese producto con la misma marca y presentación.', 1;
    IF @controla_lote = 0 AND EXISTS (SELECT 1 FROM dbo.Lote WHERE id_producto = @id_producto AND fecha_vencimiento IS NOT NULL AND cantidad > 0)
        THROW 50001, N'No se puede dejar de controlar lote mientras existan lotes con vencimiento y stock.', 1;
    UPDATE dbo.Producto SET nombre=@nombre, marca=@marca, presentacion=@presentacion, precio_costo=COALESCE(@precio_costo,0),
        precio_venta=@precio_venta, controla_lote=@controla_lote, stock_minimo=COALESCE(@stock_minimo,0), id_categoria=@id_categoria
    WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto modificado', @id_producto;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Deshabilitar @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Producto SET estado = N'Deshabilitado' WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Catálogo', N'Producto deshabilitado', @id_producto;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Habilitar @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    UPDATE dbo.Producto SET estado = N'Habilitado' WHERE id_producto = @id_producto;
    IF @@ROWCOUNT = 0 THROW 50001, N'El producto no existe.', 1;
END;
GO
-- CU-08: stock disponible = lotes disponibles y no vencidos
CREATE OR ALTER PROCEDURE dbo.usp_Producto_Buscar @texto NVARCHAR(150) = NULL, @id_categoria INT = NULL, @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre AS categoria, p.precio_venta, p.stock_minimo, p.estado,
           COALESCE((SELECT SUM(l.cantidad - l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto AND l.estado = N'Disponible'
                      AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0) AS stock_disponible,
           COALESCE((SELECT SUM(l.cantidad_reservada) FROM dbo.Lote l WHERE l.id_producto = p.id_producto),0) AS stock_reservado
    FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria
    WHERE (@solo_habilitados = 0 OR p.estado = N'Habilitado')
      AND (@id_categoria IS NULL OR p.id_categoria = @id_categoria)
      AND (@texto IS NULL OR p.nombre LIKE N'%' + @texto + N'%' OR p.marca LIKE N'%' + @texto + N'%'
           OR EXISTS (SELECT 1 FROM dbo.CodigoProducto cp WHERE cp.id_producto = p.id_producto AND cp.codigo = @texto AND cp.activo = 1))
    ORDER BY p.nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Producto_ObtenerPorCodigo @codigo NVARCHAR(60), @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar productos.', 1;
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_venta, p.estado
    FROM dbo.CodigoProducto cp JOIN dbo.Producto p ON p.id_producto = cp.id_producto WHERE cp.codigo = @codigo AND cp.activo = 1;
END;
GO
-- Ayuda a fijar el precio de venta: muestra el costo unitario real (con flete, viajes y demás costos sumados), el margen actual
-- y el precio sugerido para cubrirlo con el margen indicado (por defecto el parámetro MARGEN_MINIMO_PORC).
CREATE OR ALTER PROCEDURE dbo.usp_Producto_SugerirPrecios @margen_porc DECIMAL(6,2) = NULL, @solo_problemas BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_GESTIONAR', N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar costos y precios.', 1;
    DECLARE @m DECIMAL(6,2) = COALESCE(@margen_porc, dbo.fn_ParametroInt(N'MARGEN_MINIMO_PORC',10));
    SELECT p.id_producto, p.nombre, p.marca, p.presentacion, p.precio_costo, p.precio_venta,
           CAST(CASE WHEN p.precio_costo > 0 THEN (p.precio_venta - p.precio_costo) * 100.0 / p.precio_costo END AS DECIMAL(8,2)) AS margen_actual_porc,
           CAST(ROUND(p.precio_costo * (1 + @m / 100.0), 2) AS DECIMAL(12,2)) AS precio_sugerido,
           CAST(CASE WHEN p.precio_venta >= p.precio_costo * (1 + @m / 100.0) THEN 1 ELSE 0 END AS BIT) AS cubre_costo
    FROM dbo.Producto p
    WHERE p.estado = N'Habilitado' AND p.precio_costo > 0 AND (@solo_problemas = 0 OR p.precio_venta < p.precio_costo * (1 + @m / 100.0))
    ORDER BY p.nombre;
END;
GO
-- CU-10
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Asociar @id_producto INT, @tipo NVARCHAR(20), @codigo NVARCHAR(60), @presentacion NVARCHAR(100) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto) THROW 50001, N'El producto no existe.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @codigo) THROW 50001, N'Ese código ya está asociado a un producto.', 1;
    INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) VALUES (@tipo,@codigo,@presentacion,@id_producto);
    SELECT SCOPE_IDENTITY() AS id_codigo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CodigoProducto_Reemplazar @id_codigo INT, @nuevo_codigo NVARCHAR(60), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @nuevo_codigo) THROW 50001, N'El nuevo código ya está asociado a un producto.', 1;
    BEGIN TRAN;
        INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) SELECT tipo,@nuevo_codigo,presentacion,id_producto FROM dbo.CodigoProducto WHERE id_codigo = @id_codigo;
        IF @@ROWCOUNT = 0 THROW 50001, N'El código a reemplazar no existe.', 1;
        DECLARE @nuevo INT = SCOPE_IDENTITY();
        UPDATE dbo.CodigoProducto SET activo = 0 WHERE id_codigo = @id_codigo;
    COMMIT;
    SELECT @nuevo AS id_codigo;
END;
GO
-- CU-11
CREATE OR ALTER PROCEDURE dbo.usp_Producto_GenerarQRInterno @id_producto INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PRODUCTOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar productos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE id_producto = @id_producto) THROW 50001, N'El producto no existe.', 1;
    DECLARE @codigo NVARCHAR(60) = N'FM-' + RIGHT(N'000000' + CAST(@id_producto AS NVARCHAR(10)), 6);
    IF NOT EXISTS (SELECT 1 FROM dbo.CodigoProducto WHERE codigo = @codigo)
        INSERT dbo.CodigoProducto(tipo,codigo,presentacion,id_producto) VALUES (N'QR interno',@codigo,NULL,@id_producto);
    SELECT @codigo AS codigo;
END;
GO

/* ================= PROVEEDORES Y CLIENTES ================= */
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Registrar @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    INSERT dbo.Proveedor(nombre,nit) VALUES (@nombre,@nit);
    SELECT SCOPE_IDENTITY() AS id_proveedor;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Modificar @id_proveedor INT, @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit = @nit AND id_proveedor <> @id_proveedor) THROW 50001, N'Ya existe un proveedor con ese NIT.', 1;
    UPDATE dbo.Proveedor SET nombre = @nombre, nit = @nit WHERE id_proveedor = @id_proveedor;
    IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Deshabilitar @id_proveedor INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar proveedores.', 1;
    UPDATE dbo.Proveedor SET estado = N'Deshabilitado' WHERE id_proveedor = @id_proveedor;
    IF @@ROWCOUNT = 0 THROW 50001, N'El proveedor no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_Listar @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar proveedores.', 1; SELECT id_proveedor, nombre, nit, estado FROM dbo.Proveedor WHERE @solo_habilitados = 0 OR estado = N'Habilitado' ORDER BY nombre; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Proveedor_ConsultarSaldo @id_proveedor INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR', N'PROVEEDORES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar proveedores.', 1;
    -- incluye lo que se le debe por compras y por costos adicionales que él cobra (por ejemplo, un transportista)
    SELECT p.id_proveedor, p.nombre,
           COALESCE((SELECT SUM(c.saldo_por_pagar) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada'),0)
         + COALESCE((SELECT SUM(x.saldo_por_pagar) FROM dbo.CostoAdicional x WHERE x.id_proveedor = p.id_proveedor AND x.cobrado_por = N'Tercero'),0) AS saldo_por_pagar,
           (SELECT COUNT(*) FROM dbo.Compra c WHERE c.id_proveedor = p.id_proveedor AND c.estado <> N'Anulada') AS compras
    FROM dbo.Proveedor p WHERE p.id_proveedor = @id_proveedor;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Registrar @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2) = 0, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    INSERT dbo.Cliente(nombre,documento,limite_credito) VALUES (@nombre,@documento,COALESCE(@limite_credito,0));
    SELECT SCOPE_IDENTITY() AS id_cliente;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Modificar @id_cliente INT, @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    IF COALESCE(@limite_credito,0) < 0 THROW 50001, N'El límite de crédito no puede ser negativo.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento = @documento AND id_cliente <> @id_cliente) THROW 50001, N'Ya existe un cliente con ese documento.', 1;
    UPDATE dbo.Cliente SET nombre = @nombre, documento = @documento, limite_credito = COALESCE(@limite_credito,0) WHERE id_cliente = @id_cliente;
    IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Deshabilitar @id_cliente INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CLIENTES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar clientes.', 1;
    UPDATE dbo.Cliente SET estado = N'Deshabilitado' WHERE id_cliente = @id_cliente;
    IF @@ROWCOUNT = 0 THROW 50001, N'El cliente no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_Listar @solo_habilitados BIT = 1, @texto NVARCHAR(120) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    SELECT id_cliente, nombre, documento, limite_credito, estado FROM dbo.Cliente
    WHERE (@solo_habilitados = 0 OR estado = N'Habilitado') AND (@texto IS NULL OR nombre LIKE N'%' + @texto + N'%' OR documento = @texto) ORDER BY nombre;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Cliente_ConsultarSaldo @id_cliente INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CLIENTES_GESTIONAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para consultar clientes.', 1;
    SELECT c.id_cliente, c.nombre, c.limite_credito, COALESCE(SUM(x.saldo),0) AS saldo_adeudado, c.limite_credito - COALESCE(SUM(x.saldo),0) AS credito_disponible
    FROM dbo.Cliente c LEFT JOIN dbo.CuentaPorCobrar x ON x.id_cliente = c.id_cliente AND x.estado <> N'Pagada'
    WHERE c.id_cliente = @id_cliente GROUP BY c.id_cliente, c.nombre, c.limite_credito;
END;
GO

/* =====================================================================
   FARMACIA MAMAN - Script 04: Compras y gastos (CU-14..22) e Inventario (CU-23..27)
   Los detalles se reciben como JSON (OPENJSON). Ejemplo para una compra:
   N'[{"id_producto":1,"cantidad":10,"costo_unitario":5.50,"destino":"Mercaderia"}]'
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Auxiliar interno: aplica un movimiento sobre un lote (debe llamarse dentro de una transacción) ----------
   Reglas por estado del lote:
   - Disponible: admite todas las operaciones autorizadas.
   - Agotado:    no admite salidas; una entrada válida lo vuelve a dejar Disponible.
   - Bloqueado:  no se vende (salida con origen Venta). Sí admite salidas de retiro (devolución a proveedor, merma aprobada)
                 y solo recibe entradas que reviertan una venta (anulación o devolución de cliente); sigue Bloqueado.
   - Vencido:    no se vende y NUNCA vuelve a Disponible por una entrada. Admite salidas de retiro y solo recibe
                 reversiones de ventas o ajustes aprobados, y sigue Vencido. Para recuperarlo hay que corregir
                 su fecha con usp_Lote_CorregirVencimiento (acción autorizada).
   Un lote cuya fecha ya pasó se trata como Vencido aunque el proceso programado todavía no lo haya marcado.
   Reservas: las unidades reservadas por ventas pendientes (cantidad_reservada) no se pueden sacar por otra vía
   (devolución a proveedor, ajuste, otra venta). La confirmación de la propia venta las consume con @desde_reserva = 1.
   Errores: 50002 cuando el estado del lote o las reservas no permiten la operación. */
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoInventario_Registrar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200),
    @tipo_origen NVARCHAR(20) = NULL, @id_origen INT = NULL, @aprobado_por INT = NULL, @id_usuario INT, @desde_reserva BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @actual INT, @reservada INT, @estado NVARCHAR(12), @vence DATE, @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT @actual = cantidad, @reservada = cantidad_reservada, @estado = estado, @vence = fecha_vencimiento
    FROM dbo.Lote WITH (UPDLOCK, HOLDLOCK) WHERE id_lote = @id_lote;
    IF @actual IS NULL THROW 50001, N'El lote no existe.', 1;
    IF @tipo NOT IN (N'Entrada',N'Salida',N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'Tipo de movimiento inválido.', 1;
    IF @cantidad IS NULL OR @cantidad <= 0 THROW 50001, N'La cantidad debe ser mayor que cero.', 1;
    IF @tipo IN (N'AjusteEntrada',N'AjusteSalida') AND @aprobado_por IS NULL THROW 50003, N'Todo ajuste de inventario requiere aprobación.', 1;
    IF @desde_reserva = 1 AND (@tipo <> N'Salida' OR @tipo_origen IS NULL OR @tipo_origen <> N'Venta')
        THROW 50001, N'Solo la salida de una venta puede consumir una reserva.', 1;

    -- un lote con la fecha vencida es Vencido, lo haya marcado ya el proceso programado o no
    IF @vence IS NOT NULL AND @vence < @hoy AND @estado <> N'Vencido'
    BEGIN
        UPDATE dbo.Lote SET estado = N'Vencido' WHERE id_lote = @id_lote;
        SET @estado = N'Vencido';
    END
    -- entradas que solo deshacen una venta: anulación de venta o devolución de un cliente
    DECLARE @es_reversion BIT = CASE WHEN @tipo_origen IN (N'Venta',N'DevVenta') THEN 1 ELSE 0 END;

    IF @tipo IN (N'Salida',N'AjusteSalida')
    BEGIN
        IF @estado = N'Agotado' THROW 50002, N'El lote está agotado: no tiene unidades para esta salida.', 1;
        IF @tipo = N'Salida' AND @tipo_origen = N'Venta'
        BEGIN
            IF @estado = N'Bloqueado' THROW 50002, N'El lote está bloqueado y no se puede vender.', 1;
            IF @estado = N'Vencido' THROW 50002, N'El lote está vencido y no se puede vender.', 1;
        END
        IF @desde_reserva = 1
        BEGIN
            IF @cantidad > @reservada THROW 50002, N'La venta no tiene reservadas tantas unidades en este lote.', 1;
        END
        ELSE
        BEGIN
            IF @cantidad > @actual THROW 50002, N'Stock insuficiente en el lote.', 1;
            IF @cantidad > @actual - @reservada THROW 50002, N'Stock insuficiente: parte del lote está reservada por ventas pendientes.', 1;
        END
        UPDATE dbo.Lote SET cantidad = cantidad - @cantidad,
               cantidad_reservada = cantidad_reservada - CASE WHEN @desde_reserva = 1 THEN @cantidad ELSE 0 END,
               estado = CASE WHEN cantidad - @cantidad = 0 AND estado = N'Disponible' THEN N'Agotado' ELSE estado END
        WHERE id_lote = @id_lote;
    END
    ELSE
    BEGIN
        IF @tipo = N'Entrada' AND @estado = N'Bloqueado' AND @es_reversion = 0
            THROW 50002, N'El lote está bloqueado: solo admite la reversión de una venta o una devolución de cliente. Use otro número de lote o desbloquéelo.', 1;
        IF @tipo = N'Entrada' AND @estado = N'Vencido' AND @es_reversion = 0
            THROW 50002, N'El lote está vencido: una entrada ordinaria no lo puede volver a dejar disponible. Corrija su fecha con una acción autorizada o use otro lote.', 1;
        UPDATE dbo.Lote SET cantidad = cantidad + @cantidad,
               estado = CASE WHEN estado = N'Agotado' THEN N'Disponible' ELSE estado END   -- Bloqueado y Vencido conservan su estado
        WHERE id_lote = @id_lote;
    END
    INSERT dbo.MovimientoInventario(id_lote,tipo,cantidad,motivo,tipo_origen,id_origen,aprobado_por,id_usuario)
    VALUES (@id_lote,@tipo,@cantidad,@motivo,@tipo_origen,@id_origen,@aprobado_por,@id_usuario);
END;
GO

/* ================= COMPRAS ================= */
-- CU-14 (y pago inmediato si es contado y se indica el medio de pago)
CREATE OR ALTER PROCEDURE dbo.usp_Compra_Registrar
    @id_proveedor INT, @fecha DATE, @documento_ref NVARCHAR(50), @condicion_pago NVARCHAR(10), @detalle NVARCHAR(MAX),
    @id_usuario INT, @id_medio_pago INT = NULL, @referencia_pago NVARCHAR(60) = NULL, @id_sesion INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @condicion_pago NOT IN (N'Contado',N'Credito') THROW 50001, N'La condición de pago debe ser Contado o Credito.', 1;
    IF @condicion_pago = N'Contado'
    BEGIN
        IF @id_medio_pago IS NULL THROW 50001, N'Una compra al contado requiere el medio de pago con el que se paga.', 1;
        IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'Una compra al contado incluye el pago: requiere permiso para pagar a proveedores.', 1;
    END
    ELSE IF @id_medio_pago IS NOT NULL THROW 50001, N'Una compra a crédito no lleva pago inmediato: regístrela sin medio de pago y pague después.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor AND estado = N'Habilitado') THROW 50001, N'El proveedor no existe o está deshabilitado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Compra WHERE id_proveedor = @id_proveedor AND documento_ref = @documento_ref) THROW 50001, N'Ya existe una compra de ese proveedor con ese documento.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #det(id_producto INT, cantidad INT, costo_unitario DECIMAL(12,4), destino NVARCHAR(12));
    INSERT #det SELECT id_producto, cantidad, costo_unitario, COALESCE(destino,N'Mercaderia')
    FROM OPENJSON(@detalle) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad', costo_unitario DECIMAL(12,4) '$.costo_unitario', destino NVARCHAR(12) '$.destino');
    IF NOT EXISTS (SELECT 1 FROM #det) THROW 50001, N'La compra debe tener al menos un producto.', 1;
    IF EXISTS (SELECT 1 FROM #det WHERE id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo_unitario IS NULL OR costo_unitario < 0)
        THROW 50001, N'Hay líneas con producto, cantidad o costo inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #det WHERE destino NOT IN (N'Mercaderia',N'Suministro',N'Gasto',N'BienDurable')) THROW 50001, N'Hay líneas con un destino inválido.', 1;
    IF EXISTS (SELECT id_producto FROM #det GROUP BY id_producto HAVING COUNT(*) > 1) THROW 50001, N'Un producto no puede repetirse en la misma compra.', 1;
    IF EXISTS (SELECT 1 FROM #det d LEFT JOIN dbo.Producto p ON p.id_producto = d.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    DECLARE @id INT, @total DECIMAL(14,2) = (SELECT SUM(cantidad * costo_unitario) FROM #det);
    BEGIN TRAN;
        INSERT dbo.Compra(fecha,documento_ref,condicion_pago,total,saldo_por_pagar,id_proveedor,id_usuario)
        VALUES (@fecha,@documento_ref,@condicion_pago,@total,@total,@id_proveedor,@id_usuario);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleCompra(id_compra,id_producto,cantidad,costo_unitario,destino,costo_ajustado)
        SELECT @id,id_producto,cantidad,costo_unitario,destino,costo_unitario FROM #det;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Compra registrada', @id;
        IF @condicion_pago = N'Contado'
        BEGIN
            EXEC dbo.usp_PagoProveedor_Registrar @id, @total, @fecha, @id_medio_pago, @referencia_pago, @id_sesion, @id_usuario;
            -- el saldo final debe corresponder a la operación: una compra al contado no puede quedar con deuda
            IF (SELECT saldo_por_pagar FROM dbo.Compra WHERE id_compra = @id) <> 0
                THROW 50001, N'La compra al contado debe quedar sin saldo por pagar.', 1;
        END
    COMMIT;
    IF @condicion_pago = N'Contado'
    BEGIN
        DECLARE @pago INT = (SELECT TOP 1 id_pago FROM dbo.PagoProveedor WHERE id_compra = @id ORDER BY id_pago);
        EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @pago, @id_usuario;
    END
    SELECT @id AS id_compra, @total AS total;
END;
GO
-- CU-15
CREATE OR ALTER PROCEDURE dbo.usp_DetalleCompra_ClasificarDestino @id_detalle INT, @destino NVARCHAR(12), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @destino NOT IN (N'Mercaderia',N'Suministro',N'Gasto',N'BienDurable') THROW 50001, N'Destino inválido.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion r ON r.id_recepcion = dr.id_recepcion
               WHERE dr.id_detalle_compra = @id_detalle AND r.estado = N'Confirmada')
        THROW 50001, N'La línea ya fue recibida; no se puede cambiar su destino.', 1;
    UPDATE dbo.DetalleCompra SET destino = @destino WHERE id_detalle = @id_detalle;
    IF @@ROWCOUNT = 0 THROW 50001, N'La línea de compra no existe.', 1;
END;
GO
-- CU-16: costo extra de la compra (flete, encomienda, viaje, aduana). Todo lo que cuesta traer la mercadería se suma al costo del producto.
-- @cobrado_por: Proveedor (lo cobra el mismo proveedor: se suma a lo que se le debe),
--               Tercero   (lo cobra otra empresa, por ejemplo un transportista: queda como deuda con ella; @id_proveedor),
--               Propio    (lo paga la propia farmacia, por ejemplo un viaje con su movilidad: se paga ahora; @id_medio y @id_sesion si es efectivo).
-- Debe registrarse antes de recibir la mercadería y repartirse con usp_DistribucionCosto_Calcular.
CREATE OR ALTER PROCEDURE dbo.usp_CostoAdicional_Registrar
    @id_compra INT, @tipo NVARCHAR(50), @importe DECIMAL(14,2), @fecha DATE, @id_usuario INT,
    @cobrado_por NVARCHAR(10) = N'Proveedor', @id_proveedor INT = NULL, @id_medio INT = NULL, @id_sesion INT = NULL, @respaldo NVARCHAR(100) = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Recepcion WHERE id_compra = @id_compra AND estado = N'Confirmada')
        THROW 50001, N'La compra ya tiene recepciones confirmadas: los costos adicionales se registran antes de recibir la mercadería.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.DetalleCompra WHERE id_compra = @id_compra AND destino = N'Mercaderia')
        THROW 50001, N'La compra no tiene líneas de mercadería a las que sumar el costo.', 1;
    IF NULLIF(LTRIM(RTRIM(@tipo)),N'') IS NULL THROW 50001, N'El tipo de costo es obligatorio.', 1;
    IF @importe IS NULL OR @importe <= 0 THROW 50001, N'El importe debe ser mayor que cero.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional WHERE id_compra = @id_compra AND tipo = @tipo AND importe = @importe AND fecha = @fecha)
        THROW 50001, N'Ese costo ya fue registrado para la compra.', 1;
    IF @cobrado_por NOT IN (N'Proveedor',N'Tercero',N'Propio') THROW 50001, N'Indique quién cobra el costo: Proveedor, Tercero o Propio.', 1;
    IF @cobrado_por = N'Proveedor' AND (@id_proveedor IS NOT NULL OR @id_medio IS NOT NULL)
        THROW 50001, N'Si lo cobra el mismo proveedor no se indican empresa ni medio de pago.', 1;
    IF @cobrado_por = N'Tercero'
    BEGIN
        IF @id_proveedor IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor AND estado = N'Habilitado')
            THROW 50001, N'Indique la empresa que cobra el costo (un proveedor existente y habilitado).', 1;
        IF @id_medio IS NOT NULL THROW 50001, N'Si lo cobra un tercero queda como deuda y se paga después con usp_PagoCostoAdicional_Registrar: no indique medio de pago.', 1;
    END
    DECLARE @tipo_medio NVARCHAR(12), @exige BIT;
    IF @cobrado_por = N'Propio'
    BEGIN
        IF @id_proveedor IS NOT NULL THROW 50001, N'Si lo paga la propia farmacia no se indica una empresa.', 1;
        IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'COMPRAS_PAGAR', N'GASTOS_REGISTRAR') = 0 THROW 50003, N'Registrar un costo pagado por la farmacia requiere permiso para pagar.', 1;
        SELECT @tipo_medio = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
        IF @tipo_medio IS NULL THROW 50001, N'Indique el medio con el que se pagó (existente y habilitado).', 1;
        IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@respaldo)),N'') IS NULL THROW 50001, N'Este medio de pago exige un comprobante o referencia en el respaldo.', 1;
        IF @tipo_medio = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta')
            THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
    END
    DECLARE @id INT, @mov INT = NULL;
    BEGIN TRAN;
        IF @cobrado_por = N'Propio' AND @tipo_medio = N'Efectivo'
        BEGIN
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@importe,LEFT(N'Costo de compra ' + CAST(@id_compra AS NVARCHAR(10)) + N': ' + @tipo,200));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.CostoAdicional(id_compra,tipo,importe,fecha,cobrado_por,id_proveedor,saldo_por_pagar,id_medio,id_movimiento_caja,respaldo)
        VALUES (@id_compra,@tipo,@importe,@fecha,@cobrado_por,@id_proveedor,CASE WHEN @cobrado_por = N'Tercero' THEN @importe ELSE 0 END,@id_medio,@mov,@respaldo);
        SET @id = SCOPE_IDENTITY();
        -- lo que cobra el mismo proveedor forma parte de la factura: sube el total y la deuda con él
        IF @cobrado_por = N'Proveedor'
            UPDATE dbo.Compra SET total = total + @importe, saldo_por_pagar = saldo_por_pagar + @importe WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Costo adicional registrado', @id;
    COMMIT;
    IF @cobrado_por = N'Tercero' EXEC dbo.usp_Asiento_ContabilizarAuto N'CostoTercero', @id, @id_usuario;
    IF @cobrado_por = N'Propio'  EXEC dbo.usp_Asiento_ContabilizarAuto N'CostoPropio', @id, @id_usuario;
    SELECT @id AS id_costo;
END;
GO
-- Paga lo que se le debe a la empresa que cobró un costo adicional (por ejemplo, el transportista)
CREATE OR ALTER PROCEDURE dbo.usp_PagoCostoAdicional_Registrar
    @id_costo INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'No tiene permiso para registrar pagos a proveedores.', 1;
    DECLARE @saldo DECIMAL(14,2) = (SELECT saldo_por_pagar FROM dbo.CostoAdicional WITH (UPDLOCK) WHERE id_costo = @id_costo AND cobrado_por = N'Tercero');
    IF @saldo IS NULL THROW 50001, N'El costo no existe o no lo cobra una empresa externa.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El pago supera el saldo pendiente del costo.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    DECLARE @mov INT = NULL, @id INT;
    BEGIN TRAN;
        IF @tipo = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@monto,N'Pago de costo adicional ' + CAST(@id_costo AS NVARCHAR(10)));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.PagoProveedor(id_costo,monto,fecha,referencia,id_medio,id_movimiento_caja) VALUES (@id_costo,@monto,@fecha,@referencia,@id_medio,@mov);
        SET @id = SCOPE_IDENTITY();
        UPDATE dbo.CostoAdicional SET saldo_por_pagar = saldo_por_pagar - @monto WHERE id_costo = @id_costo;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Pago de costo adicional registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @id, @id_usuario;
    SELECT @id AS id_pago, @saldo - @monto AS saldo_restante;
END;
GO
-- CU-17: reparte el costo entre las líneas de mercadería; recalcula costo_ajustado de toda la compra
CREATE OR ALTER PROCEDURE dbo.usp_DistribucionCosto_Calcular @id_costo INT, @criterio NVARCHAR(10), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar compras.', 1;
    IF @criterio NOT IN (N'Valor',N'Cantidad') THROW 50001, N'El criterio debe ser Valor o Cantidad.', 1;
    DECLARE @id_compra INT, @importe DECIMAL(14,2);
    SELECT @id_compra = id_compra, @importe = importe FROM dbo.CostoAdicional WHERE id_costo = @id_costo;
    IF @id_compra IS NULL THROW 50001, N'El costo adicional no existe.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Recepcion WHERE id_compra = @id_compra AND estado = N'Confirmada')
        THROW 50001, N'La compra ya fue recibida; el costo no se puede redistribuir.', 1;
    CREATE TABLE #base(id_detalle INT PRIMARY KEY, peso DECIMAL(18,4));
    INSERT #base SELECT id_detalle, CASE WHEN @criterio = N'Valor' THEN cantidad * costo_unitario ELSE cantidad END
                 FROM dbo.DetalleCompra WHERE id_compra = @id_compra AND destino = N'Mercaderia';
    DECLARE @suma DECIMAL(18,4) = (SELECT SUM(peso) FROM #base);
    IF COALESCE(@suma,0) <= 0 THROW 50001, N'La compra no tiene líneas de mercadería sobre las cuales distribuir.', 1;
    BEGIN TRAN;
        DELETE dbo.DistribucionCosto WHERE id_costo = @id_costo;
        INSERT dbo.DistribucionCosto(id_costo,id_detalle_compra,criterio,monto_asignado)
        SELECT @id_costo, id_detalle, @criterio, ROUND(@importe * peso / @suma, 4) FROM #base;
        DECLARE @dif DECIMAL(14,4) = @importe - (SELECT SUM(monto_asignado) FROM dbo.DistribucionCosto WHERE id_costo = @id_costo);
        IF @dif <> 0
            UPDATE dbo.DistribucionCosto SET monto_asignado = monto_asignado + @dif
            WHERE id_distribucion = (SELECT TOP 1 id_distribucion FROM dbo.DistribucionCosto WHERE id_costo = @id_costo ORDER BY monto_asignado DESC, id_distribucion);
        UPDATE d SET costo_ajustado = d.costo_unitario + COALESCE(x.total,0) / d.cantidad
        FROM dbo.DetalleCompra d
        LEFT JOIN (SELECT id_detalle_compra, SUM(monto_asignado) AS total FROM dbo.DistribucionCosto GROUP BY id_detalle_compra) x ON x.id_detalle_compra = d.id_detalle
        WHERE d.id_compra = @id_compra;
    COMMIT;
    SELECT d.id_detalle_compra, d.monto_asignado, dc.costo_unitario, dc.costo_ajustado
    FROM dbo.DistribucionCosto d JOIN dbo.DetalleCompra dc ON dc.id_detalle = d.id_detalle_compra WHERE d.id_costo = @id_costo;
END;
GO
-- CU-18 (paso 1): registra la recepción en estado Pendiente
CREATE OR ALTER PROCEDURE dbo.usp_Recepcion_Registrar @id_compra INT, @fecha DATE, @detalle NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RECEPCION_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar recepciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional c WHERE c.id_compra = @id_compra AND NOT EXISTS (SELECT 1 FROM dbo.DistribucionCosto d WHERE d.id_costo = c.id_costo))
        THROW 50001, N'Hay costos adicionales sin repartir: calcule su distribución (usp_DistribucionCosto_Calcular) antes de recibir la mercadería.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #rec(id_detalle_compra INT, cant_recibida INT, cant_danada INT, numero_lote NVARCHAR(50), fecha_vencimiento DATE);
    INSERT #rec SELECT id_detalle_compra, cant_recibida, COALESCE(cant_danada,0), NULLIF(LTRIM(RTRIM(numero_lote)),N''), fecha_vencimiento
    FROM OPENJSON(@detalle) WITH (id_detalle_compra INT '$.id_detalle_compra', cant_recibida INT '$.cant_recibida', cant_danada INT '$.cant_danada',
                                  numero_lote NVARCHAR(50) '$.numero_lote', fecha_vencimiento DATE '$.fecha_vencimiento');
    IF NOT EXISTS (SELECT 1 FROM #rec) THROW 50001, N'La recepción debe tener al menos una línea.', 1;
    IF EXISTS (SELECT 1 FROM #rec r LEFT JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra AND d.id_compra = @id_compra WHERE d.id_detalle IS NULL)
        THROW 50001, N'Hay líneas que no pertenecen a la compra.', 1;
    IF EXISTS (SELECT 1 FROM #rec WHERE cant_recibida < 0 OR cant_danada < 0 OR cant_danada > cant_recibida) THROW 50001, N'Cantidades recibidas o dañadas inválidas.', 1;
    -- no se puede recibir más de lo comprado (contando lo ya confirmado)
    IF EXISTS (SELECT 1 FROM #rec r JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra
               WHERE r.cant_recibida + COALESCE((SELECT SUM(dr.cant_recibida) FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion rc ON rc.id_recepcion = dr.id_recepcion
                                                  WHERE dr.id_detalle_compra = d.id_detalle AND rc.estado = N'Confirmada'),0) > d.cantidad)
        THROW 50001, N'Se está recibiendo más de lo comprado.', 1;
    -- productos que controlan lote exigen número de lote y vencimiento futuro
    IF EXISTS (SELECT 1 FROM #rec r JOIN dbo.DetalleCompra d ON d.id_detalle = r.id_detalle_compra JOIN dbo.Producto p ON p.id_producto = d.id_producto
               WHERE d.destino = N'Mercaderia' AND p.controla_lote = 1 AND r.cant_recibida - r.cant_danada > 0
                 AND (r.numero_lote IS NULL OR r.fecha_vencimiento IS NULL))
        THROW 50001, N'Los productos con control de lote exigen número de lote y fecha de vencimiento.', 1;
    IF EXISTS (SELECT 1 FROM #rec WHERE fecha_vencimiento IS NOT NULL AND fecha_vencimiento <= CAST(SYSDATETIME() AS DATE) AND cant_recibida - cant_danada > 0)
        THROW 50001, N'No se puede recibir mercadería ya vencida; regístrela como dañada.', 1;
    BEGIN TRAN;
        INSERT dbo.Recepcion(id_compra,fecha,id_usuario) VALUES (@id_compra,@fecha,@id_usuario);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleRecepcion(id_recepcion,id_detalle_compra,cant_recibida,cant_danada,numero_lote,fecha_vencimiento)
        SELECT @id,id_detalle_compra,cant_recibida,cant_danada,numero_lote,fecha_vencimiento FROM #rec;
    COMMIT;
    SELECT @id AS id_recepcion;
END;
GO
-- CU-18 (paso 2): confirma, crea lotes, suma stock y actualiza el costo del producto
CREATE OR ALTER PROCEDURE dbo.usp_Recepcion_Confirmar @id_recepcion INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'RECEPCION_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar recepciones.', 1;
    DECLARE @id_compra INT, @estado NVARCHAR(10);
    SELECT @id_compra = id_compra, @estado = estado FROM dbo.Recepcion WHERE id_recepcion = @id_recepcion;
    IF @id_compra IS NULL THROW 50001, N'La recepción no existe.', 1;
    IF @estado = N'Confirmada' THROW 50001, N'La recepción ya fue confirmada.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CostoAdicional c WHERE c.id_compra = @id_compra AND NOT EXISTS (SELECT 1 FROM dbo.DistribucionCosto d WHERE d.id_costo = c.id_costo))
        THROW 50001, N'Hay costos adicionales sin repartir: calcule su distribución (usp_DistribucionCosto_Calcular) antes de recibir la mercadería.', 1;
    CREATE TABLE #r(id_detalle INT, id_producto INT, buenas INT, numero_lote NVARCHAR(50), fecha_vencimiento DATE, costo DECIMAL(12,4), id_lote INT NULL);
    INSERT #r(id_detalle,id_producto,buenas,numero_lote,fecha_vencimiento,costo)
    SELECT dr.id_detalle, d.id_producto, dr.cant_recibida - dr.cant_danada,
           CASE WHEN p.controla_lote = 1 THEN dr.numero_lote ELSE N'SIN-LOTE' END,
           CASE WHEN p.controla_lote = 1 THEN dr.fecha_vencimiento ELSE NULL END, COALESCE(d.costo_ajustado,d.costo_unitario)
    FROM dbo.DetalleRecepcion dr JOIN dbo.DetalleCompra d ON d.id_detalle = dr.id_detalle_compra JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE dr.id_recepcion = @id_recepcion AND d.destino = N'Mercaderia' AND dr.cant_recibida - dr.cant_danada > 0;
    -- no se recibe mercadería sobre un lote existente que está bloqueado o vencido
    IF EXISTS (SELECT 1 FROM #r r JOIN dbo.Lote l ON l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote
               WHERE l.estado IN (N'Bloqueado',N'Vencido') OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE))
        THROW 50002, N'La recepción incluye un lote que ya existe como bloqueado o vencido. Use otro número de lote o desbloquéelo antes de recibir.', 1;
    BEGIN TRAN;
        INSERT dbo.Lote(id_producto,numero_lote,fecha_vencimiento,cantidad,id_detalle_recepcion)
        SELECT r.id_producto, r.numero_lote, r.fecha_vencimiento, 0, r.id_detalle FROM #r r
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Lote l WHERE l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote);
        UPDATE r SET id_lote = l.id_lote FROM #r r JOIN dbo.Lote l ON l.id_producto = r.id_producto AND l.numero_lote = r.numero_lote;
        UPDATE l SET cantidad = l.cantidad + r.buenas, estado = CASE WHEN l.estado = N'Agotado' THEN N'Disponible' ELSE l.estado END
        FROM dbo.Lote l JOIN #r r ON r.id_lote = l.id_lote;
        INSERT dbo.MovimientoInventario(id_lote,tipo,cantidad,motivo,tipo_origen,id_origen,id_usuario)
        SELECT id_lote, N'Entrada', buenas, N'Recepción de compra', N'Recepcion', @id_recepcion, @id_usuario FROM #r;
        UPDATE p SET precio_costo = r.costo FROM dbo.Producto p JOIN #r r ON r.id_producto = p.id_producto;
        UPDATE dbo.Recepcion SET estado = N'Confirmada' WHERE id_recepcion = @id_recepcion;
        -- estado de la compra: completa si todas las líneas de mercadería ya se recibieron
        UPDATE dbo.Compra SET estado = CASE WHEN NOT EXISTS (
              SELECT 1 FROM dbo.DetalleCompra d WHERE d.id_compra = @id_compra AND d.destino = N'Mercaderia'
                AND d.cantidad > COALESCE((SELECT SUM(dr.cant_recibida) FROM dbo.DetalleRecepcion dr JOIN dbo.Recepcion rc ON rc.id_recepcion = dr.id_recepcion
                                           WHERE dr.id_detalle_compra = d.id_detalle AND rc.estado = N'Confirmada'),0))
            THEN N'Recibida' ELSE N'Recibida parcial' END
        WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Recepción confirmada', @id_recepcion;
    COMMIT;
    -- la compra se contabiliza al quedar completamente recibida, porque desde ese momento ya no se puede reclasificar el destino de sus líneas
    IF (SELECT estado FROM dbo.Compra WHERE id_compra = @id_compra) = N'Recibida'
        EXEC dbo.usp_Asiento_ContabilizarAuto N'Compra', @id_compra, @id_usuario;
    -- aviso: productos cuyo precio de venta ya no cubre el nuevo costo (con el margen mínimo configurado)
    DECLARE @margen INT = dbo.fn_ParametroInt(N'MARGEN_MINIMO_PORC',10);
    SELECT p.id_producto, p.nombre, p.precio_costo AS nuevo_costo, p.precio_venta,
           CAST(ROUND(p.precio_costo * (1 + @margen / 100.0), 2) AS DECIMAL(12,2)) AS precio_sugerido
    FROM #r r JOIN dbo.Producto p ON p.id_producto = r.id_producto
    WHERE p.precio_venta < p.precio_costo * (1 + @margen / 100.0);
END;
GO
-- CU-19
CREATE OR ALTER PROCEDURE dbo.usp_PagoProveedor_Registrar
    @id_compra INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_PAGAR') = 0 THROW 50003, N'No tiene permiso para registrar pagos a proveedores.', 1;
    DECLARE @saldo DECIMAL(14,2) = (SELECT saldo_por_pagar FROM dbo.Compra WITH (UPDLOCK) WHERE id_compra = @id_compra AND estado <> N'Anulada');
    IF @saldo IS NULL THROW 50001, N'La compra no existe o está anulada.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El pago supera el saldo pendiente de la compra.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    DECLARE @mov INT = NULL;
    BEGIN TRAN;
        IF @tipo = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El pago en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@monto,N'Pago a proveedor - compra ' + CAST(@id_compra AS NVARCHAR(10)));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.PagoProveedor(id_compra,monto,fecha,referencia,id_medio,id_movimiento_caja) VALUES (@id_compra,@monto,@fecha,@referencia,@id_medio,@mov);
        DECLARE @id INT = SCOPE_IDENTITY();
        UPDATE dbo.Compra SET saldo_por_pagar = saldo_por_pagar - @monto WHERE id_compra = @id_compra;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Pago a proveedor registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'PagoProveedor', @id, @id_usuario;
    SELECT @id AS id_pago;
END;
GO
-- CU-20: descuenta stock de los lotes; con NotaCredito reduce el saldo por pagar
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionProveedor_Registrar
    @id_compra INT, @fecha DATE, @motivo NVARCHAR(200), @compensacion NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'COMPRAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Compra WHERE id_compra = @id_compra AND estado <> N'Anulada') THROW 50001, N'La compra no existe o está anulada.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @compensacion NOT IN (N'Reembolso',N'NotaCredito',N'Reposicion') THROW 50001, N'Compensación inválida.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #dev(n INT IDENTITY(1,1), id_lote INT, cantidad INT, costo DECIMAL(12,4));
    INSERT #dev(id_lote,cantidad,costo)
    SELECT j.id_lote, j.cantidad, COALESCE(dc.costo_ajustado, dc.costo_unitario)
    FROM OPENJSON(@detalle) WITH (id_lote INT '$.id_lote', cantidad INT '$.cantidad') j
    LEFT JOIN dbo.Lote l ON l.id_lote = j.id_lote
    LEFT JOIN dbo.DetalleCompra dc ON dc.id_compra = @id_compra AND dc.id_producto = l.id_producto;
    IF NOT EXISTS (SELECT 1 FROM #dev) THROW 50001, N'La devolución debe tener al menos un lote.', 1;
    IF EXISTS (SELECT 1 FROM #dev WHERE id_lote IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo IS NULL)
        THROW 50001, N'Hay líneas inválidas o lotes que no corresponden a productos de esta compra.', 1;
    BEGIN TRAN;
        INSERT dbo.DevolucionProveedor(id_compra,fecha,motivo,compensacion) VALUES (@id_compra,@fecha,@motivo,@compensacion);
        DECLARE @id INT = SCOPE_IDENTITY(), @i INT = 1, @max INT = (SELECT MAX(n) FROM #dev), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #dev WHERE n = @i;
            INSERT dbo.DetalleDevProveedor(id_devolucion,id_lote,cantidad) VALUES (@id,@lote,@cant);
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Salida', @cant, N'Devolución a proveedor', N'DevProveedor', @id, NULL, @id_usuario;
            SET @i += 1;
        END
        IF @compensacion = N'NotaCredito'
        BEGIN
            DECLARE @valor DECIMAL(14,2) = (SELECT SUM(cantidad * costo) FROM #dev);
            UPDATE dbo.Compra SET saldo_por_pagar = CASE WHEN saldo_por_pagar > @valor THEN saldo_por_pagar - @valor ELSE 0 END WHERE id_compra = @id_compra;
        END
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Devolución a proveedor registrada', @id;
    COMMIT;
    SELECT @id AS id_devolucion;
END;
GO
-- CU-21
CREATE OR ALTER PROCEDURE dbo.usp_Compra_Consultar @id_proveedor INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @estado NVARCHAR(20) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar compras.', 1;
    SELECT c.id_compra, c.fecha, p.nombre AS proveedor, c.documento_ref, c.condicion_pago, c.total, c.saldo_por_pagar, c.estado
    FROM dbo.Compra c JOIN dbo.Proveedor p ON p.id_proveedor = c.id_proveedor
    WHERE (@id_proveedor IS NULL OR c.id_proveedor = @id_proveedor) AND (@desde IS NULL OR c.fecha >= @desde)
      AND (@hasta IS NULL OR c.fecha <= @hasta) AND (@estado IS NULL OR c.estado = @estado)
    ORDER BY c.fecha DESC, c.id_compra DESC;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Compra_ObtenerDetalle @id_compra INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'COMPRAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar compras.', 1;
    SELECT c.*, p.nombre AS proveedor FROM dbo.Compra c JOIN dbo.Proveedor p ON p.id_proveedor = c.id_proveedor WHERE c.id_compra = @id_compra;
    SELECT d.id_detalle, pr.nombre AS producto, d.cantidad, d.costo_unitario, d.costo_ajustado, d.destino FROM dbo.DetalleCompra d JOIN dbo.Producto pr ON pr.id_producto = d.id_producto WHERE d.id_compra = @id_compra;
    SELECT c.id_costo, c.tipo, c.importe, c.fecha, c.cobrado_por, pv.nombre AS empresa, c.saldo_por_pagar
    FROM dbo.CostoAdicional c LEFT JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor WHERE c.id_compra = @id_compra;
    SELECT pg.id_pago, pg.fecha, pg.monto, m.nombre AS medio, pg.referencia FROM dbo.PagoProveedor pg JOIN dbo.MedioPago m ON m.id_medio = pg.id_medio WHERE pg.id_compra = @id_compra;
END;
GO
-- CU-22
CREATE OR ALTER PROCEDURE dbo.usp_Gasto_Registrar
    @tipo NVARCHAR(15), @clasificacion NVARCHAR(80), @importe DECIMAL(14,2), @fecha DATE, @respaldo NVARCHAR(100),
    @id_proveedor INT = NULL, @id_medio INT, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'GASTOS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar gastos.', 1;
    IF @tipo NOT IN (N'Operativo',N'CompraInterna') THROW 50001, N'Tipo de gasto inválido.', 1;
    IF @importe IS NULL OR @importe <= 0 THROW 50001, N'El importe debe ser mayor que cero.', 1;
    IF NULLIF(LTRIM(RTRIM(@respaldo)),N'') IS NULL THROW 50001, N'Todo gasto debe tener respaldo.', 1;
    IF @id_proveedor IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE id_proveedor = @id_proveedor) THROW 50001, N'El proveedor no existe.', 1;
    DECLARE @tipo_medio NVARCHAR(12) = (SELECT tipo FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado');
    IF @tipo_medio IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    DECLARE @mov INT = NULL;
    BEGIN TRAN;
        IF @tipo_medio = N'Efectivo'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El gasto en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@importe,LEFT(N'Gasto: ' + @clasificacion,200));
            SET @mov = SCOPE_IDENTITY();
        END
        INSERT dbo.Gasto(tipo,clasificacion,importe,fecha,respaldo,id_proveedor,id_medio,id_usuario,id_movimiento_caja)
        VALUES (@tipo,@clasificacion,@importe,@fecha,@respaldo,@id_proveedor,@id_medio,@id_usuario,@mov);
        DECLARE @id INT = SCOPE_IDENTITY();
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Compras', N'Gasto registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'Gasto', @id, @id_usuario;
    SELECT @id AS id_gasto;
END;
GO

/* ================= INVENTARIO ================= */
-- CU-23
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_ConsultarExistencias @id_producto INT = NULL, @id_categoria INT = NULL, @solo_bajo_stock BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT * FROM (
        SELECT p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre AS categoria, p.stock_minimo,
               COALESCE(SUM(CASE WHEN l.estado = N'Disponible' AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)) THEN l.cantidad - l.cantidad_reservada END),0) AS stock_disponible,
               COALESCE(SUM(l.cantidad_reservada),0) AS stock_reservado,
               COALESCE(SUM(CASE WHEN l.estado IN (N'Bloqueado',N'Vencido') OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE) THEN l.cantidad END),0) AS stock_no_vendible
        FROM dbo.Producto p JOIN dbo.Categoria c ON c.id_categoria = p.id_categoria LEFT JOIN dbo.Lote l ON l.id_producto = p.id_producto
        WHERE p.estado = N'Habilitado' AND (@id_producto IS NULL OR p.id_producto = @id_producto) AND (@id_categoria IS NULL OR p.id_categoria = @id_categoria)
        GROUP BY p.id_producto, p.nombre, p.marca, p.presentacion, c.nombre, p.stock_minimo) t
    WHERE @solo_bajo_stock = 0 OR t.stock_disponible <= t.stock_minimo ORDER BY t.nombre;
END;
GO
-- CU-24
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Listar @id_producto INT, @incluir_agotados BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT id_lote, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada, cantidad - cantidad_reservada AS disponible, estado,
           CASE WHEN fecha_vencimiento IS NULL THEN NULL ELSE DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), fecha_vencimiento) END AS dias_para_vencer
    FROM dbo.Lote WHERE id_producto = @id_producto AND (@incluir_agotados = 1 OR cantidad > 0) ORDER BY fecha_vencimiento, id_lote;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Bloquear @id_lote INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTAR') = 0 THROW 50003, N'No tiene permiso para modificar el inventario.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.Lote SET estado = N'Bloqueado' WHERE id_lote = @id_lote;
    IF @@ROWCOUNT = 0 THROW 50001, N'El lote no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Lote bloqueado', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Lote_Desbloquear @id_lote INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'Solo quien aprueba ajustes puede desbloquear lotes.', 1;
    UPDATE dbo.Lote SET estado = CASE WHEN cantidad = 0 THEN N'Agotado' ELSE N'Disponible' END
    WHERE id_lote = @id_lote AND estado = N'Bloqueado' AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE));
    IF @@ROWCOUNT = 0 THROW 50001, N'El lote no está bloqueado o ya venció (si la fecha estaba mal digitada, corríjala con usp_Lote_CorregirVencimiento).', 1;
END;
GO
-- Corrige la fecha de vencimiento de un lote (por ejemplo, un error de digitación). Es la única vía para que un lote Vencido vuelva a estar disponible.
CREATE OR ALTER PROCEDURE dbo.usp_Lote_CorregirVencimiento @id_lote INT, @nueva_fecha DATE, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'Solo quien aprueba ajustes puede corregir un vencimiento.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @nueva_fecha IS NULL THROW 50001, N'Debe indicar la nueva fecha de vencimiento.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Lote WHERE id_lote = @id_lote) THROW 50001, N'El lote no existe.', 1;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE);
    BEGIN TRAN;
        UPDATE dbo.Lote SET fecha_vencimiento = @nueva_fecha,
               estado = CASE WHEN @nueva_fecha < @hoy THEN N'Vencido'
                             WHEN estado = N'Vencido' THEN CASE WHEN cantidad = 0 THEN N'Agotado' ELSE N'Disponible' END
                             ELSE estado END
        WHERE id_lote = @id_lote;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Vencimiento de lote corregido', @motivo;
    COMMIT;
    SELECT id_lote, fecha_vencimiento, estado, cantidad FROM dbo.Lote WHERE id_lote = @id_lote;
END;
GO
-- Proceso programado (por ejemplo, un trabajo diario del Agente SQL): marca lotes vencidos
CREATE OR ALTER PROCEDURE dbo.usp_Lote_MarcarVencidos
AS BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Lote SET estado = N'Vencido' WHERE fecha_vencimiento < CAST(SYSDATETIME() AS DATE) AND estado IN (N'Disponible',N'Bloqueado') AND cantidad > 0;
    SELECT @@ROWCOUNT AS lotes_marcados;
END;
GO
-- CU-25
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoInventario_Consultar @id_producto INT = NULL, @id_lote INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    SELECT m.id_movimiento, m.fecha, p.nombre AS producto, l.numero_lote, m.tipo, m.cantidad, m.motivo, m.tipo_origen, m.id_origen, u.usuario
    FROM dbo.MovimientoInventario m JOIN dbo.Lote l ON l.id_lote = m.id_lote JOIN dbo.Producto p ON p.id_producto = l.id_producto JOIN dbo.Usuario u ON u.id_usuario = m.id_usuario
    WHERE (@id_producto IS NULL OR p.id_producto = @id_producto) AND (@id_lote IS NULL OR m.id_lote = @id_lote)
      AND (@desde IS NULL OR m.fecha >= @desde) AND (@hasta IS NULL OR m.fecha < DATEADD(DAY,1,@hasta))
    ORDER BY m.fecha DESC, m.id_movimiento DESC;
END;
GO
-- CU-26: todo ajuste exige motivo y la aprobación de quien tenga INVENTARIO_AJUSTE_APROBAR
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_Ajustar
    @id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200), @id_usuario INT, @id_aprobador INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'INVENTARIO_AJUSTAR') = 0 THROW 50003, N'No tiene permiso para ajustar el inventario.', 1;
    IF @tipo NOT IN (N'AjusteEntrada',N'AjusteSalida') THROW 50001, N'El tipo debe ser AjusteEntrada o AjusteSalida.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Todo ajuste exige un motivo.', 1;
    IF @id_aprobador IS NULL OR dbo.fn_TienePermiso(@id_aprobador, N'INVENTARIO_AJUSTE_APROBAR') = 0 THROW 50003, N'El ajuste requiere la aprobación de la Administradora.', 1;
    BEGIN TRAN;
        EXEC dbo.usp_MovimientoInventario_Registrar @id_lote, @tipo, @cantidad, @motivo, N'Ajuste', NULL, @id_aprobador, @id_usuario;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Inventario', N'Ajuste de inventario', @motivo;
    COMMIT;
END;
GO
-- CU-27
CREATE OR ALTER PROCEDURE dbo.usp_Inventario_AlertasVencimiento @dias INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'INVENTARIO_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar el inventario.', 1;
    DECLARE @d INT = COALESCE(@dias, dbo.fn_ParametroInt(N'DIAS_ALERTA_VENCIMIENTO',60)), @hoy DATE = CAST(SYSDATETIME() AS DATE);
    SELECT p.id_producto, p.nombre, p.presentacion, l.id_lote, l.numero_lote, l.fecha_vencimiento, l.cantidad,
           DATEDIFF(DAY,@hoy,l.fecha_vencimiento) AS dias_restantes,
           CASE WHEN l.fecha_vencimiento < @hoy THEN N'Vencido' ELSE N'Por vencer' END AS situacion
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto
    WHERE l.cantidad > 0 AND l.fecha_vencimiento IS NOT NULL AND l.fecha_vencimiento <= DATEADD(DAY,@d,@hoy)
    ORDER BY l.fecha_vencimiento, p.nombre;
END;
GO

/* =====================================================================
   FARMACIA MAMAN - Script 05: Ventas (CU-28..36) y Promociones (CU-37..46)
   Flujo de venta: usp_Venta_Registrar -> usp_Cobro_Registrar (una o más veces) -> usp_Venta_Confirmar
   Detalle de venta (JSON): N'[{"id_producto":1,"cantidad":2,"descuento_manual":0}]'
   descuento_manual es el importe total de descuento de esa línea (no por unidad).
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ---------- Mejor promoción vigente para un producto (descuento por unidad) ---------- */
CREATE OR ALTER FUNCTION dbo.fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))
RETURNS TABLE AS
RETURN
    SELECT TOP (1) pr.id_promocion,
           CAST(CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN ROUND(@precio * pr.valor / 100.0, 2)
                     WHEN pr.valor > @precio THEN @precio ELSE pr.valor END AS DECIMAL(12,2)) AS descuento_unitario
    FROM dbo.Promocion pr
    JOIN dbo.Campana c ON c.id_campana = pr.id_campana
    JOIN dbo.ProductoPromocion pp ON pp.id_promocion = pr.id_promocion AND pp.id_producto = @id_producto AND pp.excluido = 0
    WHERE pr.estado = N'Activa' AND c.estado = N'Vigente'
      AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin
    ORDER BY CASE WHEN pr.tipo_descuento = N'Porcentaje' THEN @precio * pr.valor / 100.0 WHEN pr.valor > @precio THEN @precio ELSE pr.valor END DESC;
GO

/* ================= VENTAS ================= */
-- CU-28 / 29 / 30: registra la venta en estado Pendiente. Asigna lotes por FEFO y aplica promociones automáticamente.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Registrar
    @id_usuario INT, @id_sesion INT, @id_cliente INT = NULL, @detalle NVARCHAR(MAX), @id_autoriza_descuento INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar ventas.', 1;
    EXEC dbo.usp_Venta_LiberarReservasVencidas @devolver = 0;   -- las reservas olvidadas no deben dejar sin stock a otras ventas
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta')
        THROW 50001, N'Debe tener una caja abierta para registrar ventas.', 1;
    IF @id_cliente IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE id_cliente = @id_cliente AND estado = N'Habilitado') THROW 50001, N'El cliente no existe o está deshabilitado.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #raw(id_producto INT, cantidad INT, desc_manual DECIMAL(12,2));
    INSERT #raw SELECT id_producto, cantidad, COALESCE(descuento_manual,0)
    FROM OPENJSON(@detalle) WITH (id_producto INT '$.id_producto', cantidad INT '$.cantidad', descuento_manual DECIMAL(12,2) '$.descuento_manual');
    IF NOT EXISTS (SELECT 1 FROM #raw) THROW 50001, N'La venta debe tener al menos un producto.', 1;
    IF EXISTS (SELECT 1 FROM #raw WHERE id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR desc_manual < 0) THROW 50001, N'Hay líneas con producto, cantidad o descuento inválidos.', 1;
    CREATE TABLE #req(id_producto INT PRIMARY KEY, cantidad INT, desc_manual DECIMAL(12,2));
    INSERT #req SELECT id_producto, SUM(cantidad), SUM(desc_manual) FROM #raw GROUP BY id_producto;
    IF EXISTS (SELECT 1 FROM #req r LEFT JOIN dbo.Producto p ON p.id_producto = r.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;

    -- Desde aquí hasta el COMMIT todo es una sola transacción: se bloquean los lotes, se asignan por FEFO y se reservan las unidades,
    -- de modo que dos ventas pendientes nunca puedan apartar las mismas existencias.
    BEGIN TRAN;
    -- asignación de lotes por FEFO (primero el que vence antes; los sin vencimiento al final) sobre lo libre = cantidad - reservas
    CREATE TABLE #pz(n INT IDENTITY(1,1), id_producto INT, id_lote INT, cantidad INT,
                     precio DECIMAL(12,2) NULL, id_promocion INT NULL, desc_promo DECIMAL(12,2) NOT NULL DEFAULT 0, desc_manual DECIMAL(12,2) NOT NULL DEFAULT 0);
    ;WITH lotes AS (
        SELECT l.id_lote, l.id_producto, l.cantidad - l.cantidad_reservada AS cantidad, r.cantidad AS req,
               SUM(l.cantidad - l.cantidad_reservada) OVER (PARTITION BY l.id_producto
                    ORDER BY CASE WHEN l.fecha_vencimiento IS NULL THEN 1 ELSE 0 END, l.fecha_vencimiento, l.id_lote ROWS UNBOUNDED PRECEDING) AS acum
        FROM dbo.Lote l WITH (UPDLOCK, HOLDLOCK) JOIN #req r ON r.id_producto = l.id_producto
        WHERE l.estado = N'Disponible' AND l.cantidad - l.cantidad_reservada > 0 AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CAST(SYSDATETIME() AS DATE)))
    INSERT #pz(id_producto,id_lote,cantidad)
    SELECT id_producto, id_lote, CASE WHEN acum >= req THEN req - (acum - cantidad) ELSE cantidad END
    FROM lotes WHERE acum - cantidad < req ORDER BY id_producto, acum;

    IF EXISTS (SELECT 1 FROM #req r WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0))
    BEGIN
        DECLARE @pf INT = (SELECT TOP 1 r.id_producto FROM #req r
                           WHERE r.cantidad > COALESCE((SELECT SUM(z.cantidad) FROM #pz z WHERE z.id_producto = r.id_producto),0) ORDER BY r.id_producto);
        DECLARE @faltante NVARCHAR(200) = (SELECT nombre FROM dbo.Producto WHERE id_producto = @pf);
        DECLARE @fisico INT = COALESCE((SELECT SUM(cantidad) FROM dbo.Lote WHERE id_producto = @pf AND estado = N'Disponible'
                                        AND (fecha_vencimiento IS NULL OR fecha_vencimiento >= CAST(SYSDATETIME() AS DATE))),0);
        DECLARE @msg NVARCHAR(300) = N'Stock insuficiente para: ' + @faltante + CASE WHEN @fisico >= (SELECT cantidad FROM #req WHERE id_producto = @pf)
                THEN N'. Hay unidades reservadas por otras ventas pendientes.' ELSE N'.' END;
        THROW 50002, @msg, 1;
    END

    -- precios y promociones
    UPDATE z SET precio = p.precio_venta, id_promocion = pv.id_promocion, desc_promo = COALESCE(pv.descuento_unitario,0) * z.cantidad
    FROM #pz z JOIN dbo.Producto p ON p.id_producto = z.id_producto
    OUTER APPLY dbo.fn_PromocionVigente(p.id_producto, p.precio_venta) pv;
    -- descuento manual repartido proporcionalmente entre los lotes de la línea; el redondeo se ajusta en la primera pieza
    UPDATE z SET desc_manual = ROUND(r.desc_manual * z.cantidad / r.cantidad, 2) FROM #pz z JOIN #req r ON r.id_producto = z.id_producto;
    UPDATE z SET desc_manual = z.desc_manual + (r.desc_manual - s.tot)
    FROM #pz z JOIN #req r ON r.id_producto = z.id_producto
    JOIN (SELECT id_producto, SUM(desc_manual) AS tot, MIN(n) AS nmin FROM #pz GROUP BY id_producto) s ON s.id_producto = z.id_producto AND s.nmin = z.n;

    -- reglas de descuento manual
    IF EXISTS (SELECT 1 FROM #pz WHERE desc_promo + desc_manual > cantidad * precio) THROW 50001, N'El descuento de una línea supera su importe.', 1;
    DECLARE @maxpct INT = dbo.fn_ParametroInt(N'DESCUENTO_MANUAL_MAX_PORC',10);
    IF EXISTS (SELECT 1 FROM (SELECT id_producto, SUM(desc_manual) AS dm, SUM(desc_promo) AS dp, SUM(cantidad * precio) AS bruto FROM #pz GROUP BY id_producto) x
               WHERE x.dm > 0 AND (x.dm > x.bruto * @maxpct / 100.0 OR x.dp > 0))
       AND dbo.fn_TienePermiso(COALESCE(@id_autoriza_descuento, @id_usuario), N'DESCUENTO_MANUAL') = 0
        THROW 50003, N'El descuento manual excede el límite o se combina con una promoción: requiere autorización.', 1;

    DECLARE @id INT;
        INSERT dbo.Venta(id_usuario,id_sesion,id_cliente) VALUES (@id_usuario,@id_sesion,@id_cliente);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleVenta(id_venta,id_producto,id_lote,cantidad,precio_original,descuento_promo,descuento_manual,id_promocion)
        SELECT @id, id_producto, id_lote, cantidad, precio, desc_promo, desc_manual, id_promocion FROM #pz ORDER BY n;
        -- reserva: las unidades de cada lote quedan apartadas para esta venta hasta confirmarla, cancelarla o vencer la reserva
        UPDATE l SET cantidad_reservada = l.cantidad_reservada + x.q
        FROM dbo.Lote l JOIN (SELECT id_lote, SUM(cantidad) AS q FROM #pz GROUP BY id_lote) x ON x.id_lote = l.id_lote;
        UPDATE dbo.Venta SET total = (SELECT SUM(subtotal) FROM dbo.DetalleVenta WHERE id_venta = @id),
                             descuento_total = (SELECT SUM(descuento_promo + descuento_manual) FROM dbo.DetalleVenta WHERE id_venta = @id)
        WHERE id_venta = @id;
    COMMIT;
    SELECT v.id_venta, v.total, v.descuento_total, v.estado FROM dbo.Venta v WHERE v.id_venta = @id;
    SELECT d.id_detalle, p.nombre AS producto, l.numero_lote, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto JOIN dbo.Lote l ON l.id_lote = d.id_lote WHERE d.id_venta = @id;
END;
GO
-- CU-31
CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Registrar
    @id_venta INT, @id_medio INT, @monto DECIMAL(14,2), @referencia NVARCHAR(60) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para registrar cobros.', 1;
    DECLARE @total DECIMAL(14,2), @estado NVARCHAR(12), @id_sesion INT;
    BEGIN TRAN;   -- el bloqueo de la venta se mantiene hasta insertar el cobro: una reserva vencida no puede anularla en medio
    SELECT @total = total, @estado = estado, @id_sesion = id_sesion FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden registrar cobros en ventas pendientes.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    DECLARE @cobrado DECIMAL(14,2) = COALESCE((SELECT SUM(monto) FROM dbo.Cobro WHERE id_venta = @id_venta),0);
    IF @cobrado + @monto > @total THROW 50001, N'El cobro supera el total de la venta.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    IF @tipo = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta')
        THROW 50001, N'El cobro en efectivo requiere una caja abierta.', 1;
    INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia) VALUES (@id_venta,@id_medio,CASE WHEN @tipo = N'Efectivo' THEN @id_sesion END,@monto,@referencia);
    COMMIT;
    SELECT SCOPE_IDENTITY() AS id_cobro, @cobrado + @monto AS cobrado, @total - @cobrado - @monto AS pendiente;
END;
GO
-- CU-28/31/32: confirma la venta, descuenta stock y, si es a crédito, genera la cuenta por cobrar por el saldo no cobrado
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Confirmar @id_venta INT, @id_usuario INT, @a_credito BIT = 0, @dias_credito INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @total DECIMAL(14,2), @estado NVARCHAR(12), @id_sesion INT, @id_cliente INT, @vendedor INT;
    SELECT @total = total, @estado = estado, @id_sesion = id_sesion, @id_cliente = id_cliente, @vendedor = id_usuario FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'La venta ya fue confirmada o anulada.', 1;
    IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
        THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede confirmarla.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'La caja de esta venta ya está cerrada.', 1;
    DECLARE @cobrado DECIMAL(14,2) = COALESCE((SELECT SUM(monto) FROM dbo.Cobro WHERE id_venta = @id_venta),0), @pendiente DECIMAL(14,2);
    SET @pendiente = @total - @cobrado;
    IF @a_credito = 0 AND @pendiente > 0 THROW 50001, N'La venta no está cobrada por completo. Registre los cobros o marque la venta como crédito.', 1;
    IF @a_credito = 1
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario, N'CREDITO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para vender a crédito.', 1;
        IF @id_cliente IS NULL THROW 50001, N'Una venta a crédito requiere un cliente identificado.', 1;
        IF @pendiente <= 0 THROW 50001, N'No hay saldo pendiente para dejar a crédito.', 1;
        DECLARE @adeudado DECIMAL(14,2) = COALESCE((SELECT SUM(saldo) FROM dbo.CuentaPorCobrar WHERE id_cliente = @id_cliente AND estado <> N'Pagada'),0);
        IF @adeudado + @pendiente > (SELECT limite_credito FROM dbo.Cliente WHERE id_cliente = @id_cliente) THROW 50004, N'La venta supera el límite de crédito del cliente.', 1;
    END
    IF EXISTS (SELECT 1 FROM dbo.DetalleVenta d JOIN dbo.Lote l ON l.id_lote = d.id_lote
               WHERE d.id_venta = @id_venta AND (l.estado <> N'Disponible' OR l.fecha_vencimiento < CAST(SYSDATETIME() AS DATE)))
        THROW 50002, N'Un lote de la venta ya no está disponible. Vuelva a registrar la venta.', 1;
    CREATE TABLE #d(n INT IDENTITY(1,1), id_lote INT, cantidad INT);
    INSERT #d(id_lote,cantidad) SELECT id_lote, cantidad FROM dbo.DetalleVenta WHERE id_venta = @id_venta;
    BEGIN TRAN;
        IF NOT EXISTS (SELECT 1 FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta AND estado = N'Pendiente')
            THROW 50001, N'La venta ya no está pendiente (su reserva pudo haber vencido).', 1;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #d), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #d WHERE n = @i;
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Salida', @cant, N'Venta', N'Venta', @id_venta, NULL, @id_usuario, 1;   -- consume las unidades reservadas
            SET @i += 1;
        END
        UPDATE dbo.Venta SET estado = N'Confirmada', condicion = CASE WHEN @a_credito = 1 THEN N'Credito' ELSE N'Contado' END WHERE id_venta = @id_venta;
        IF @a_credito = 1
            INSERT dbo.CuentaPorCobrar(id_cliente,id_venta,monto_original,saldo,vencimiento)
            VALUES (@id_cliente,@id_venta,@pendiente,@pendiente,DATEADD(DAY, COALESCE(@dias_credito, dbo.fn_ParametroInt(N'DIAS_CREDITO_DEFECTO',30)), CAST(SYSDATETIME() AS DATE)));
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta confirmada', @id_venta;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'Venta', @id_venta, @id_usuario;   -- no depende de permisos contables del vendedor ni bloquea la venta si falla
    SELECT @id_venta AS id_venta, @total AS total, @cobrado AS cobrado, CASE WHEN @a_credito = 1 THEN @pendiente ELSE 0 END AS a_credito;
END;
GO
-- Descarta una venta que nunca se confirmó. El stock no se había descontado, pero sí estaba reservado: se libera.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_CancelarPendiente @id_venta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @estado NVARCHAR(12), @vendedor INT;
    SELECT @estado = estado, @vendedor = id_usuario FROM dbo.Venta WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden cancelar ventas pendientes; para una confirmada use la anulación.', 1;
    IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
        THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede cancelarla.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta) THROW 50001, N'La venta ya tiene cobros registrados; reviértalos primero con usp_Cobro_Revertir.', 1;
    BEGIN TRAN;
        UPDATE dbo.Venta SET estado = N'Anulada', motivo_anulacion = N'Cancelada antes de confirmar' WHERE id_venta = @id_venta AND estado = N'Pendiente';
        IF @@ROWCOUNT = 0 THROW 50001, N'La venta ya no está pendiente.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta) THROW 50001, N'Se registró un cobro mientras se cancelaba la venta; reviértalo primero.', 1;
        UPDATE l SET cantidad_reservada = l.cantidad_reservada - x.q
        FROM dbo.Lote l JOIN (SELECT id_lote, SUM(cantidad) AS q FROM dbo.DetalleVenta WHERE id_venta = @id_venta GROUP BY id_lote) x ON x.id_lote = l.id_lote;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta pendiente cancelada', @id_venta;
    COMMIT;
END;
GO
-- Revierte un cobro de una venta que sigue pendiente (por ejemplo, porque no se pudo confirmar): permite después cancelarla.
-- El dinero debe devolverse al cliente. Queda constancia en el historial. No sirve para cobros de crédito ya confirmados.
CREATE OR ALTER PROCEDURE dbo.usp_Cobro_Revertir @id_cobro INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @id_venta INT, @monto DECIMAL(14,2), @ref NVARCHAR(60), @posterior BIT, @medio NVARCHAR(50), @estado NVARCHAR(12), @vendedor INT;
    SELECT @id_venta = c.id_venta, @monto = c.monto, @ref = c.referencia, @posterior = c.posterior, @medio = m.nombre
    FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_cobro = @id_cobro;
    IF @id_venta IS NULL THROW 50001, N'El cobro no existe.', 1;
    IF @posterior = 1 THROW 50001, N'Solo se revierten cobros de ventas pendientes; un cobro de crédito ya contabilizado se corrige con un ajuste.', 1;
    BEGIN TRAN;
        SELECT @estado = estado, @vendedor = id_usuario FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
        IF @estado <> N'Pendiente' THROW 50001, N'Solo se pueden revertir cobros de ventas pendientes.', 1;
        IF NOT (@vendedor = @id_usuario AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_REGISTRAR') = 1) AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0
            THROW 50003, N'Solo quien registró la venta (y conserva el permiso de vender) o quien puede anular ventas puede revertir sus cobros.', 1;
        DELETE dbo.Cobro WHERE id_cobro = @id_cobro;
        DECLARE @ref_hist NVARCHAR(200) = LEFT(CONCAT(N'Venta ', @id_venta, N': ', @medio, N' ', @monto, N' ref ', COALESCE(@ref,N'-'), N' - ', @motivo), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Cobro revertido en venta pendiente', @ref_hist;
    COMMIT;
END;
GO
-- Libera las reservas de ventas pendientes SIN cobros que superaron el plazo (parámetro MINUTOS_RESERVA, 30 por defecto).
-- Las ventas con cobros conservan su reserva hasta confirmarse o hasta revertir los cobros y cancelarlas.
-- La llama usp_Venta_Registrar antes de asignar lotes; también puede programarse como proceso periódico.
CREATE OR ALTER PROCEDURE dbo.usp_Venta_LiberarReservasVencidas @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @min INT = dbo.fn_ParametroInt(N'MINUTOS_RESERVA', 30), @n INT = 0;
    CREATE TABLE #v(id_venta INT PRIMARY KEY);
    BEGIN TRAN;
        UPDATE v SET estado = N'Anulada', motivo_anulacion = N'Reserva vencida: la venta no se confirmó a tiempo'
        OUTPUT inserted.id_venta INTO #v
        FROM dbo.Venta v
        WHERE v.estado = N'Pendiente' AND v.fecha < DATEADD(MINUTE, -@min, SYSDATETIME())
          AND NOT EXISTS (SELECT 1 FROM dbo.Cobro c WHERE c.id_venta = v.id_venta);
        UPDATE l SET cantidad_reservada = l.cantidad_reservada - x.q
        FROM dbo.Lote l JOIN (SELECT d.id_lote, SUM(d.cantidad) AS q FROM dbo.DetalleVenta d JOIN #v ON #v.id_venta = d.id_venta GROUP BY d.id_lote) x ON x.id_lote = l.id_lote;
        SET @n = (SELECT COUNT(*) FROM #v);
        INSERT dbo.HistorialActividad(modulo,accion,referencia,id_usuario) SELECT N'Ventas', N'Reserva de stock vencida', CAST(id_venta AS NVARCHAR(20)), NULL FROM #v;
    COMMIT;
    IF @devolver = 1 SELECT @n AS ventas_liberadas;
END;
GO
-- CU-33: comprobante interno (tres conjuntos de resultados: cabecera, líneas, cobros)
CREATE OR ALTER PROCEDURE dbo.usp_Venta_ObtenerComprobante @id_venta INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR', N'VENTAS_REGISTRAR') = 0 THROW 50003, N'No tiene permiso para ver comprobantes.', 1;
    SELECT v.id_venta, v.fecha, v.estado, v.condicion, v.total, v.descuento_total, u.nombre AS atendido_por, c.nombre AS cliente, c.documento
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente WHERE v.id_venta = @id_venta;
    SELECT p.nombre, p.presentacion, d.cantidad, d.precio_original, d.descuento_promo, d.descuento_manual, d.subtotal
    FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_venta ORDER BY d.id_detalle;
    SELECT m.nombre AS medio, c.monto, c.referencia FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio WHERE c.id_venta = @id_venta ORDER BY c.id_cobro;
END;
GO
-- CU-34
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Consultar
    @desde DATE = NULL, @hasta DATE = NULL, @id_usuario INT = NULL, @id_cliente INT = NULL, @estado NVARCHAR(12) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'VENTAS_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar ventas.', 1;
    SELECT v.id_venta, v.fecha, u.usuario, c.nombre AS cliente, v.condicion, v.total, v.descuento_total, v.estado, v.motivo_anulacion
    FROM dbo.Venta v JOIN dbo.Usuario u ON u.id_usuario = v.id_usuario LEFT JOIN dbo.Cliente c ON c.id_cliente = v.id_cliente
    WHERE (@desde IS NULL OR v.fecha >= @desde) AND (@hasta IS NULL OR v.fecha < DATEADD(DAY,1,@hasta))
      AND (@id_usuario IS NULL OR v.id_usuario = @id_usuario) AND (@id_cliente IS NULL OR v.id_cliente = @id_cliente) AND (@estado IS NULL OR v.estado = @estado)
    ORDER BY v.fecha DESC;
END;
GO
-- CU-36: solo ventas confirmadas, de una caja abierta y sin devoluciones; revierte stock y su asiento contable
CREATE OR ALTER PROCEDURE dbo.usp_Venta_Anular @id_venta INT, @motivo NVARCHAR(200), @id_usuario INT, @id_autoriza INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario, N'VENTAS_REGISTRAR', N'VENTAS_ANULAR') = 0 THROW 50003, N'No tiene permiso para operar ventas.', 1;
    IF dbo.fn_TienePermiso(@id_autoriza, N'VENTAS_ANULAR') = 0 THROW 50003, N'La anulación requiere autorización de quien tenga permiso para anular ventas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @estado NVARCHAR(12), @id_sesion INT;
    SELECT @estado = estado, @id_sesion = id_sesion FROM dbo.Venta WITH (UPDLOCK) WHERE id_venta = @id_venta;
    IF @estado IS NULL THROW 50001, N'La venta no existe.', 1;
    IF @estado <> N'Confirmada' THROW 50001, N'Solo se pueden anular ventas confirmadas.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'La caja de la venta ya fue cerrada; use una devolución.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DevolucionVenta WHERE id_venta = @id_venta) THROW 50001, N'La venta tiene devoluciones y no puede anularse.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Cobro WHERE id_venta = @id_venta AND posterior = 1) THROW 50001, N'La venta tiene cobros de crédito posteriores y no puede anularse.', 1;
    CREATE TABLE #d(n INT IDENTITY(1,1), id_lote INT, cantidad INT);
    INSERT #d(id_lote,cantidad) SELECT id_lote, cantidad FROM dbo.DetalleVenta WHERE id_venta = @id_venta;
    BEGIN TRAN;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #d), @lote INT, @cant INT;
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad FROM #d WHERE n = @i;
            EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Entrada', @cant, N'Anulación de venta', N'Venta', @id_venta, @id_autoriza, @id_usuario;
            SET @i += 1;
        END
        DELETE dbo.CuentaPorCobrar WHERE id_venta = @id_venta;
        UPDATE dbo.Venta SET estado = N'Anulada', motivo_anulacion = @motivo WHERE id_venta = @id_venta;
        DECLARE @asiento INT = (SELECT id_asiento FROM dbo.Asiento WHERE tipo_origen = N'Venta' AND id_origen = @id_venta AND estado = N'Contabilizado');
        IF @asiento IS NOT NULL EXEC dbo.usp_Asiento_Revertir @asiento, @motivo, @id_autoriza;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Venta anulada', @id_venta;
    COMMIT;
END;
GO
-- CU-35: las unidades reutilizables vuelven a su lote; las dañadas no suman stock.
-- Detalle (JSON): [{"id_detalle_venta":1,"cantidad":1,"estado_producto":"Reutilizable"}]
CREATE OR ALTER PROCEDURE dbo.usp_DevolucionVenta_Registrar
    @id_venta INT, @motivo NVARCHAR(200), @tipo_efecto NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT, @id_sesion INT = NULL
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'VENTAS_DEVOLVER') = 0 THROW 50003, N'No tiene permiso para registrar devoluciones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Venta WHERE id_venta = @id_venta AND estado = N'Confirmada') THROW 50001, N'Solo se pueden devolver productos de ventas confirmadas.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    IF @tipo_efecto NOT IN (N'Reembolso',N'Cambio',N'NotaCredito') THROW 50001, N'Efecto de devolución inválido.', 1;
    IF ISJSON(@detalle) <> 1 THROW 50001, N'El detalle debe ser un JSON válido.', 1;
    CREATE TABLE #dev(n INT IDENTITY(1,1), id_detalle_venta INT, cantidad INT, estado_producto NVARCHAR(12), id_lote INT, valor DECIMAL(14,2));
    INSERT #dev(id_detalle_venta,cantidad,estado_producto,id_lote,valor)
    SELECT j.id_detalle_venta, j.cantidad, j.estado_producto, d.id_lote, ROUND(d.subtotal * j.cantidad / d.cantidad, 2)
    FROM OPENJSON(@detalle) WITH (id_detalle_venta INT '$.id_detalle_venta', cantidad INT '$.cantidad', estado_producto NVARCHAR(12) '$.estado_producto') j
    LEFT JOIN dbo.DetalleVenta d ON d.id_detalle = j.id_detalle_venta AND d.id_venta = @id_venta;
    IF NOT EXISTS (SELECT 1 FROM #dev) THROW 50001, N'La devolución debe tener al menos una línea.', 1;
    IF EXISTS (SELECT 1 FROM #dev WHERE id_lote IS NULL OR cantidad IS NULL OR cantidad <= 0 OR estado_producto NOT IN (N'Reutilizable',N'Danado'))
        THROW 50001, N'Hay líneas inválidas o que no pertenecen a la venta.', 1;
    IF EXISTS (SELECT 1 FROM #dev x JOIN dbo.DetalleVenta d ON d.id_detalle = x.id_detalle_venta
               WHERE x.cantidad + COALESCE((SELECT SUM(dd.cantidad) FROM dbo.DetalleDevVenta dd WHERE dd.id_detalle_venta = d.id_detalle),0) > d.cantidad)
        THROW 50001, N'Se está devolviendo más de lo vendido.', 1;
    DECLARE @valor DECIMAL(14,2) = (SELECT SUM(valor) FROM #dev);
    BEGIN TRAN;
        INSERT dbo.DevolucionVenta(id_venta,fecha,motivo,tipo_efecto,id_usuario) VALUES (@id_venta,CAST(SYSDATETIME() AS DATE),@motivo,@tipo_efecto,@id_usuario);
        DECLARE @id INT = SCOPE_IDENTITY();
        INSERT dbo.DetalleDevVenta(id_devolucion,id_detalle_venta,cantidad,estado_producto) SELECT @id,id_detalle_venta,cantidad,estado_producto FROM #dev;
        DECLARE @i INT = 1, @max INT = (SELECT MAX(n) FROM #dev), @lote INT, @cant INT, @est NVARCHAR(12);
        WHILE @i <= @max
        BEGIN
            SELECT @lote = id_lote, @cant = cantidad, @est = estado_producto FROM #dev WHERE n = @i;
            IF @est = N'Reutilizable'
                EXEC dbo.usp_MovimientoInventario_Registrar @lote, N'Entrada', @cant, N'Devolución de venta', N'DevVenta', @id, NULL, @id_usuario;
            SET @i += 1;
        END
        -- si la venta tiene deuda, primero se descuenta de la deuda; lo demás se reembolsa en efectivo
        DECLARE @resto DECIMAL(14,2) = @valor, @reduccion DECIMAL(14,2) = 0;
        SELECT @reduccion = CASE WHEN saldo < @valor THEN saldo ELSE @valor END FROM dbo.CuentaPorCobrar WHERE id_venta = @id_venta AND estado <> N'Pagada';
        IF @reduccion > 0
        BEGIN
            UPDATE dbo.CuentaPorCobrar SET saldo = saldo - @reduccion, monto_original = CASE WHEN monto_original - @reduccion > 0 THEN monto_original - @reduccion ELSE monto_original END,
                   estado = CASE WHEN saldo - @reduccion = 0 THEN N'Pagada' ELSE estado END WHERE id_venta = @id_venta;
            SET @resto = @valor - @reduccion;
        END
        IF @tipo_efecto = N'Reembolso' AND @resto > 0
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El reembolso en efectivo requiere una caja abierta.', 1;
            INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,N'Egreso',@resto,N'Reembolso por devolución de venta ' + CAST(@id_venta AS NVARCHAR(10)));
        END
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Devolución de venta registrada', @id;
    COMMIT;
    SELECT @id AS id_devolucion, @valor AS valor_devuelto;
END;
GO

/* ---------- Crédito (CU-32) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_RegistrarCobro
    @id_cuenta INT, @monto DECIMAL(14,2), @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CREDITO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para cobrar créditos.', 1;
    DECLARE @saldo DECIMAL(14,2), @id_venta INT;
    SELECT @saldo = saldo, @id_venta = id_venta FROM dbo.CuentaPorCobrar WITH (UPDLOCK) WHERE id_cuenta = @id_cuenta;
    IF @saldo IS NULL THROW 50001, N'La cuenta por cobrar no existe.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF @monto > @saldo THROW 50001, N'El cobro supera el saldo pendiente.', 1;
    DECLARE @tipo NVARCHAR(12), @exige BIT;
    SELECT @tipo = tipo, @exige = exige_referencia FROM dbo.MedioPago WHERE id_medio = @id_medio AND estado = N'Habilitado';
    IF @tipo IS NULL THROW 50001, N'El medio de pago no existe o está deshabilitado.', 1;
    IF @exige = 1 AND NULLIF(LTRIM(RTRIM(@referencia)),N'') IS NULL THROW 50001, N'Este medio de pago exige una referencia.', 1;
    IF @tipo = N'Efectivo' AND NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND estado = N'Abierta') THROW 50001, N'El cobro en efectivo requiere una caja abierta.', 1;
    BEGIN TRAN;
        INSERT dbo.Cobro(id_venta,id_medio,id_sesion,monto,referencia,posterior) VALUES (@id_venta,@id_medio,CASE WHEN @tipo = N'Efectivo' THEN @id_sesion END,@monto,@referencia,1);
        DECLARE @id INT = SCOPE_IDENTITY();
        UPDATE dbo.CuentaPorCobrar SET saldo = saldo - @monto, estado = CASE WHEN saldo - @monto = 0 THEN N'Pagada' ELSE estado END WHERE id_cuenta = @id_cuenta;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Ventas', N'Cobro de crédito registrado', @id;
    COMMIT;
    EXEC dbo.usp_Asiento_ContabilizarAuto N'CobroCredito', @id, @id_usuario;
    SELECT @id AS id_cobro, @saldo - @monto AS saldo_restante;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_Listar @id_cliente INT = NULL, @solo_pendientes BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CREDITO_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar las cuentas por cobrar.', 1;
    SELECT x.id_cuenta, c.nombre AS cliente, x.id_venta, x.monto_original, x.saldo, x.vencimiento, x.estado
    FROM dbo.CuentaPorCobrar x JOIN dbo.Cliente c ON c.id_cliente = x.id_cliente
    WHERE (@id_cliente IS NULL OR x.id_cliente = @id_cliente) AND (@solo_pendientes = 0 OR x.estado <> N'Pagada') ORDER BY x.vencimiento;
END;
GO
-- Proceso programado: marca como vencidas las deudas con plazo cumplido
CREATE OR ALTER PROCEDURE dbo.usp_CuentaPorCobrar_ActualizarVencidas
AS BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.CuentaPorCobrar SET estado = N'Vencida' WHERE estado = N'Pendiente' AND saldo > 0 AND vencimiento < CAST(SYSDATETIME() AS DATE);
    SELECT @@ROWCOUNT AS cuentas_vencidas;
END;
GO

/* ================= PROMOCIONES ================= */
-- CU-38
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Registrar @nombre NVARCHAR(100), @tipo NVARCHAR(40), @fecha_inicio DATE, @fecha_fin DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @fecha_fin < @fecha_inicio THROW 50001, N'La fecha de fin no puede ser anterior a la de inicio.', 1;
    INSERT dbo.Campana(nombre,tipo,fecha_inicio,fecha_fin) VALUES (@nombre,@tipo,@fecha_inicio,@fecha_fin);
    SELECT SCOPE_IDENTITY() AS id_campana;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Activar @id_campana INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado = N'Pendiente') THROW 50001, N'Solo se pueden activar campañas pendientes.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Promocion p JOIN dbo.ProductoPromocion pp ON pp.id_promocion = p.id_promocion AND pp.excluido = 0
                   WHERE p.id_campana = @id_campana AND p.estado = N'Activa')
        THROW 50001, N'La campaña no tiene promociones con productos asociados.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND fecha_fin < CAST(SYSDATETIME() AS DATE)) THROW 50001, N'La campaña ya terminó según sus fechas.', 1;
    UPDATE dbo.Campana SET estado = N'Vigente' WHERE id_campana = @id_campana;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña activada', @id_campana;
END;
GO
-- CU-44: finaliza (terminó) o desactiva (se detiene antes de tiempo); no modifica ventas ya registradas
CREATE OR ALTER PROCEDURE dbo.usp_Campana_Finalizar @id_campana INT, @desactivar BIT = 0, @motivo NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @desactivar = 1 AND NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Para desactivar una campaña indique el motivo.', 1;
    UPDATE dbo.Campana SET estado = CASE WHEN @desactivar = 1 THEN N'Desactivada' ELSE N'Finalizada' END WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente');
    IF @@ROWCOUNT = 0 THROW 50001, N'La campaña no existe o ya está finalizada.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Campaña finalizada o desactivada', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Registrar @id_campana INT, @nombre NVARCHAR(100), @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Campana WHERE id_campana = @id_campana AND estado IN (N'Pendiente',N'Vigente')) THROW 50001, N'La campaña no existe o ya terminó.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    INSERT dbo.Promocion(id_campana,nombre,tipo_descuento,valor) VALUES (@id_campana,@nombre,@tipo_descuento,@valor);
    SELECT SCOPE_IDENTITY() AS id_promocion;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Modificar @id_promocion INT, @nombre NVARCHAR(100), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    UPDATE dbo.Promocion SET nombre = @nombre WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
END;
GO
-- CU-40: devuelve precio original, descuento y precio final de ejemplo para un producto
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ConfigurarDescuento @id_promocion INT, @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT, @id_producto_ejemplo INT = NULL
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF @tipo_descuento NOT IN (N'Porcentaje',N'Monto') THROW 50001, N'El tipo de descuento debe ser Porcentaje o Monto.', 1;
    IF @valor IS NULL OR @valor <= 0 THROW 50001, N'El valor del descuento debe ser mayor que cero.', 1;
    IF @tipo_descuento = N'Porcentaje' AND @valor > dbo.fn_ParametroInt(N'DESCUENTO_PROMO_MAX_PORC',50) THROW 50001, N'El porcentaje supera el máximo autorizado para promociones.', 1;
    UPDATE dbo.Promocion SET tipo_descuento = @tipo_descuento, valor = @valor WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
    SELECT p.id_producto, p.nombre, p.precio_venta AS precio_original,
           CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS descuento,
           p.precio_venta - CASE WHEN @tipo_descuento = N'Porcentaje' THEN ROUND(p.precio_venta * @valor / 100.0, 2) WHEN @valor > p.precio_venta THEN p.precio_venta ELSE @valor END AS precio_final
    FROM dbo.Producto p WHERE p.id_producto = @id_producto_ejemplo;
END;
GO
-- CU-39: reemplaza los productos de la promoción. Ejemplo: [{"id_producto":1,"excluido":false}]
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_AsignarProductos @id_promocion INT, @productos NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Promocion WHERE id_promocion = @id_promocion) THROW 50001, N'La promoción no existe.', 1;
    IF ISJSON(@productos) <> 1 THROW 50001, N'La lista de productos debe ser un JSON válido.', 1;
    CREATE TABLE #p(id_producto INT, excluido BIT);
    INSERT #p SELECT DISTINCT id_producto, COALESCE(excluido,0) FROM OPENJSON(@productos) WITH (id_producto INT '$.id_producto', excluido BIT '$.excluido');
    IF EXISTS (SELECT 1 FROM #p x LEFT JOIN dbo.Producto p ON p.id_producto = x.id_producto AND p.estado = N'Habilitado' WHERE p.id_producto IS NULL)
        THROW 50001, N'Hay productos inexistentes o deshabilitados.', 1;
    BEGIN TRAN;
        DELETE dbo.ProductoPromocion WHERE id_promocion = @id_promocion;
        INSERT dbo.ProductoPromocion(id_promocion,id_producto,excluido) SELECT @id_promocion, id_producto, excluido FROM #p;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Desactivar @id_promocion INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.Promocion SET estado = N'Inactiva' WHERE id_promocion = @id_promocion;
    IF @@ROWCOUNT = 0 THROW 50001, N'La promoción no existe.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Promociones', N'Promoción desactivada', @motivo;
END;
GO
-- CU-41: proceso programado (por ejemplo cada noche): pone en vigencia o finaliza campañas según sus fechas
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ActualizarVigencia
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE), @activadas INT, @finalizadas INT;
    UPDATE c SET estado = N'Vigente' FROM dbo.Campana c
    WHERE c.estado = N'Pendiente' AND @hoy BETWEEN c.fecha_inicio AND c.fecha_fin
      AND EXISTS (SELECT 1 FROM dbo.Promocion p JOIN dbo.ProductoPromocion pp ON pp.id_promocion = p.id_promocion AND pp.excluido = 0 WHERE p.id_campana = c.id_campana AND p.estado = N'Activa');
    SET @activadas = @@ROWCOUNT;
    UPDATE dbo.Campana SET estado = N'Finalizada' WHERE estado = N'Vigente' AND fecha_fin < @hoy;
    SET @finalizadas = @@ROWCOUNT;
    SELECT @activadas AS campanas_activadas, @finalizadas AS campanas_finalizadas;
END;
GO
-- CU-37 / CU-43
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Listar @id_campana INT = NULL, @solo_vigentes BIT = 0, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF @solo_vigentes = 1 AND dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'PRODUCTOS_CONSULTAR', N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar promociones.', 1;
    IF @solo_vigentes = 0 AND dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    SELECT p.id_promocion, c.nombre AS campana, p.nombre, p.tipo_descuento, p.valor, p.estado AS estado_promocion, c.estado AS estado_campana, c.fecha_inicio, c.fecha_fin,
           (SELECT STRING_AGG(pr.nombre, N', ') FROM dbo.ProductoPromocion pp JOIN dbo.Producto pr ON pr.id_producto = pp.id_producto WHERE pp.id_promocion = p.id_promocion AND pp.excluido = 0) AS productos
    FROM dbo.Promocion p JOIN dbo.Campana c ON c.id_campana = p.id_campana
    WHERE (@id_campana IS NULL OR p.id_campana = @id_campana)
      AND (@solo_vigentes = 0 OR (p.estado = N'Activa' AND c.estado = N'Vigente' AND CAST(SYSDATETIME() AS DATE) BETWEEN c.fecha_inicio AND c.fecha_fin))
    ORDER BY c.fecha_inicio DESC, p.nombre;
END;
GO
-- CU-45
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_Historial @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'PROMOCIONES_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar promociones.', 1;
    SELECT c.id_campana, c.nombre AS campana, c.tipo, c.fecha_inicio, c.fecha_fin, c.estado, COUNT(p.id_promocion) AS promociones
    FROM dbo.Campana c LEFT JOIN dbo.Promocion p ON p.id_campana = c.id_campana
    WHERE c.estado IN (N'Finalizada',N'Desactivada') AND (@desde IS NULL OR c.fecha_fin >= @desde) AND (@hasta IS NULL OR c.fecha_inicio <= @hasta)
    GROUP BY c.id_campana, c.nombre, c.tipo, c.fecha_inicio, c.fecha_fin, c.estado ORDER BY c.fecha_fin DESC;
END;
GO
-- CU-46
CREATE OR ALTER PROCEDURE dbo.usp_Promocion_ReporteDescuentos @desde DATE, @hasta DATE, @id_promocion INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT COALESCE(pr.nombre, N'(descuento manual)') AS promocion, p.nombre AS producto, SUM(d.cantidad) AS unidades,
           SUM(d.descuento_promo) AS descuento_promocion, SUM(d.descuento_manual) AS descuento_manual, SUM(d.subtotal) AS ventas_netas
    FROM dbo.DetalleVenta d JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada'
    JOIN dbo.Producto p ON p.id_producto = d.id_producto LEFT JOIN dbo.Promocion pr ON pr.id_promocion = d.id_promocion
    WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) AND (d.descuento_promo > 0 OR d.descuento_manual > 0)
      AND (@id_promocion IS NULL OR d.id_promocion = @id_promocion)
    GROUP BY pr.nombre, p.nombre ORDER BY SUM(d.descuento_promo + d.descuento_manual) DESC;
END;
GO

/* =====================================================================
   FARMACIA MAMAN - Script 06: Caja y tesorería (CU-47..51), Contabilidad (CU-52..59)
   y Reportes operativos (CU-60..62)
   ===================================================================== */
USE FarmaciaMaman;
GO
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO
/* ================= CAJA Y TESORERÍA ================= */
CREATE OR ALTER FUNCTION dbo.fn_SaldoEsperadoCaja(@id_sesion INT)
RETURNS DECIMAL(14,2) AS
BEGIN
    RETURN (SELECT s.saldo_inicial
        + COALESCE((SELECT SUM(c.monto) FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = s.id_sesion AND v.estado <> N'Anulada'),0)
        + COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Ingreso'),0)
        - COALESCE((SELECT SUM(monto) FROM dbo.MovimientoCaja WHERE id_sesion = s.id_sesion AND tipo = N'Egreso'),0)
        FROM dbo.SesionCaja s WHERE s.id_sesion = @id_sesion);
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Caja_Registrar @nombre NVARCHAR(50), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PARAMETROS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para registrar cajas.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Caja WHERE nombre = @nombre) THROW 50001, N'Ya existe una caja con ese nombre.', 1;
    INSERT dbo.Caja(nombre) VALUES (@nombre);
    SELECT SCOPE_IDENTITY() AS id_caja;
END;
GO
-- CU-47
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Abrir @id_caja INT, @saldo_inicial DECIMAL(14,2), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_inicial IS NULL OR @saldo_inicial < 0 THROW 50001, N'El saldo inicial no puede ser negativo.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Caja WHERE id_caja = @id_caja AND estado = N'Activa') THROW 50001, N'La caja no existe o está inactiva.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_caja = @id_caja AND estado = N'Abierta') THROW 50001, N'La caja ya tiene una sesión abierta.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'Ya tiene una caja abierta; ciérrela antes de abrir otra.', 1;
    INSERT dbo.SesionCaja(id_caja,id_usuario,saldo_inicial) VALUES (@id_caja,@id_usuario,@saldo_inicial);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja abierta', @id;
    SELECT @id AS id_sesion;
END;
GO
-- CU-48
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Registrar @id_sesion INT, @tipo NVARCHAR(10), @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @tipo NOT IN (N'Ingreso',N'Egreso') THROW 50001, N'El tipo debe ser Ingreso o Egreso.', 1;
    IF @monto IS NULL OR @monto <= 0 THROW 50001, N'El monto debe ser mayor que cero.', 1;
    IF NULLIF(LTRIM(RTRIM(@concepto)),N'') IS NULL THROW 50001, N'El concepto es obligatorio.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'No tiene esa caja abierta.', 1;
    IF @tipo = N'Egreso' AND @monto > dbo.fn_SaldoEsperadoCaja(@id_sesion) THROW 50001, N'El egreso supera el efectivo disponible en caja.', 1;
    INSERT dbo.MovimientoCaja(id_sesion,tipo,monto,concepto) VALUES (@id_sesion,@tipo,@monto,@concepto);
    SELECT SCOPE_IDENTITY() AS id_movimiento, dbo.fn_SaldoEsperadoCaja(@id_sesion) AS saldo_esperado;
END;
GO
-- CU-49: la diferencia se registra sin alterar los movimientos
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Cerrar @id_sesion INT, @saldo_contado DECIMAL(14,2), @explicacion NVARCHAR(200) = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para operar la caja.', 1;
    IF @saldo_contado IS NULL OR @saldo_contado < 0 THROW 50001, N'El efectivo contado no puede ser negativo.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario AND estado = N'Abierta') THROW 50001, N'No tiene esa caja abierta.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Venta WHERE id_sesion = @id_sesion AND estado = N'Pendiente') THROW 50001, N'Hay ventas pendientes en esta caja; confírmelas antes de cerrar.', 1;
    DECLARE @esperado DECIMAL(14,2) = dbo.fn_SaldoEsperadoCaja(@id_sesion), @dif DECIMAL(14,2);
    SET @dif = @saldo_contado - @esperado;
    IF @dif <> 0 AND NULLIF(LTRIM(RTRIM(@explicacion)),N'') IS NULL THROW 50001, N'Hay diferencia en caja: indique la explicación.', 1;
    BEGIN TRAN;
        UPDATE dbo.SesionCaja SET cierre = SYSDATETIME(), saldo_final = @saldo_contado, diferencia = @dif, estado = N'Cerrada' WHERE id_sesion = @id_sesion;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Caja cerrada', @id_sesion;
        IF @dif <> 0 EXEC dbo.usp_Historial_Registrar @id_usuario, N'Caja', N'Diferencia de caja', @explicacion;
    COMMIT;
    SELECT @esperado AS saldo_esperado, @saldo_contado AS saldo_contado, @dif AS diferencia;
END;
GO
-- CU-50
CREATE OR ALTER PROCEDURE dbo.usp_SesionCaja_Consultar @id_caja INT = NULL, @id_usuario INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
    BEGIN
        -- quien solo opera caja ve únicamente sus propias sesiones
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para consultar las cajas.', 1;
        SET @id_usuario = @id_usuario_consulta;
    END
    SELECT s.id_sesion, c.nombre AS caja, u.usuario, s.apertura, s.cierre, s.saldo_inicial,
           CASE WHEN s.estado = N'Abierta' THEN dbo.fn_SaldoEsperadoCaja(s.id_sesion) ELSE s.saldo_final - s.diferencia END AS saldo_esperado,
           s.saldo_final, s.diferencia, s.estado
    FROM dbo.SesionCaja s JOIN dbo.Caja c ON c.id_caja = s.id_caja JOIN dbo.Usuario u ON u.id_usuario = s.id_usuario
    WHERE (@id_caja IS NULL OR s.id_caja = @id_caja) AND (@id_usuario IS NULL OR s.id_usuario = @id_usuario)
      AND (@desde IS NULL OR s.apertura >= @desde) AND (@hasta IS NULL OR s.apertura < DATEADD(DAY,1,@hasta))
    ORDER BY s.apertura DESC;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MovimientoCaja_Consultar @id_sesion INT, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_CONSULTAR') = 0
    BEGIN
        IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CAJA_OPERAR') = 0 THROW 50003, N'No tiene permiso para consultar las cajas.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.SesionCaja WHERE id_sesion = @id_sesion AND id_usuario = @id_usuario_consulta) THROW 50003, N'Solo puede consultar sus propias sesiones de caja.', 1;
    END
    SELECT id_movimiento, fecha, tipo, monto, concepto FROM dbo.MovimientoCaja WHERE id_sesion = @id_sesion ORDER BY fecha;
    SELECT c.id_cobro, c.fecha, c.id_venta, c.monto, c.posterior AS cobro_de_credito
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta WHERE c.id_sesion = @id_sesion AND v.estado <> N'Anulada' ORDER BY c.fecha;
END;
GO
-- CU-51
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Registrar @banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3), @id_cuenta_contable INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @moneda NOT IN (N'BOB',N'USD') THROW 50001, N'La moneda debe ser BOB o USD.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CuentaBancaria WHERE banco = @banco AND numero = @numero) THROW 50001, N'Esa cuenta bancaria ya está registrada.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa') THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    INSERT dbo.CuentaBancaria(banco,numero,moneda,id_cuenta_contable) VALUES (@banco,@numero,@moneda,@id_cuenta_contable);
    SELECT SCOPE_IDENTITY() AS id_cuenta;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaBancaria_Listar @id_usuario_consulta INT AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'MEDIOS_PAGO_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar cuentas bancarias.', 1; SELECT id_cuenta, banco, numero, moneda, estado, id_cuenta_contable FROM dbo.CuentaBancaria ORDER BY banco, numero; END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Registrar
    @nombre NVARCHAR(50), @tipo NVARCHAR(12), @exige_referencia BIT, @id_cuenta_contable INT, @id_cuenta_bancaria INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    IF @tipo NOT IN (N'Efectivo',N'NoEfectivo') THROW 50001, N'El tipo debe ser Efectivo o NoEfectivo.', 1;
    IF @tipo = N'Efectivo' AND @id_cuenta_bancaria IS NOT NULL THROW 50001, N'El efectivo no tiene cuenta bancaria de destino.', 1;
    IF EXISTS (SELECT 1 FROM dbo.MedioPago WHERE nombre = @nombre) THROW 50001, N'Ya existe un medio de pago con ese nombre.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta_contable AND estado = N'Activa') THROW 50001, N'La cuenta contable no existe o está bloqueada.', 1;
    INSERT dbo.MedioPago(nombre,tipo,exige_referencia,id_cuenta_contable,id_cuenta_bancaria) VALUES (@nombre,@tipo,COALESCE(@exige_referencia,0),@id_cuenta_contable,@id_cuenta_bancaria);
    SELECT SCOPE_IDENTITY() AS id_medio;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Habilitar @id_medio INT, @habilitar BIT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar medios de pago.', 1;
    UPDATE dbo.MedioPago SET estado = CASE WHEN @habilitar = 1 THEN N'Habilitado' ELSE N'Deshabilitado' END WHERE id_medio = @id_medio;
    IF @@ROWCOUNT = 0 THROW 50001, N'El medio de pago no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_MedioPago_Listar @solo_habilitados BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CAJA_OPERAR', N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar los medios de pago.', 1; SELECT id_medio, nombre, tipo, exige_referencia, estado, id_cuenta_bancaria FROM dbo.MedioPago WHERE @solo_habilitados = 0 OR estado = N'Habilitado' ORDER BY nombre; END;
GO

/* ================= CONTABILIDAD ================= */
-- CU-52
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Registrar @codigo NVARCHAR(20), @nombre NVARCHAR(100), @tipo NVARCHAR(12), @naturaleza NVARCHAR(10), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo NOT IN (N'Activo',N'Pasivo',N'Patrimonio',N'Ingreso',N'Gasto') OR @naturaleza NOT IN (N'Deudora',N'Acreedora') THROW 50001, N'Tipo o naturaleza inválidos.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CuentaContable WHERE codigo = @codigo) THROW 50001, N'Ya existe una cuenta con ese código.', 1;
    INSERT dbo.CuentaContable(codigo,nombre,tipo,naturaleza) VALUES (@codigo,@nombre,@tipo,@naturaleza);
    SELECT SCOPE_IDENTITY() AS id_cuenta;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Bloquear @id_cuenta INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF EXISTS (SELECT 1 FROM dbo.DetalleModeloContable d JOIN dbo.ModeloContable m ON m.id_modelo = d.id_modelo WHERE d.id_cuenta = @id_cuenta AND m.estado = N'Activo')
        THROW 50001, N'La cuenta la usa un modelo contable activo; cambie el modelo antes de bloquearla.', 1;
    UPDATE dbo.CuentaContable SET estado = N'Bloqueada' WHERE id_cuenta = @id_cuenta;
    IF @@ROWCOUNT = 0 THROW 50001, N'La cuenta no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_CuentaContable_Listar @solo_activas BIT = 1, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR', N'MEDIOS_PAGO_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para consultar el plan de cuentas.', 1; SELECT id_cuenta, codigo, nombre, tipo, naturaleza, estado FROM dbo.CuentaContable WHERE @solo_activas = 0 OR estado = N'Activa' ORDER BY codigo; END;
GO
-- CU-53: crea una nueva versión (inactiva) del modelo. Líneas (JSON): [{"id_cuenta":1,"lado":"D","base":"TOTAL"}]
-- id_cuenta puede omitirse solo con base COBRADO, MONTO o IMPORTE (se usa la cuenta del medio de pago).
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Configurar @tipo_operacion NVARCHAR(20), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    IF @tipo_operacion NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'Depreciacion',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación inválido.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT NULL, lado CHAR(1), base NVARCHAR(12));
    INSERT #l SELECT id_cuenta, lado, base FROM OPENJSON(@lineas) WITH (id_cuenta INT '$.id_cuenta', lado CHAR(1) '$.lado', base NVARCHAR(12) '$.base');
    IF NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'D') OR NOT EXISTS (SELECT 1 FROM #l WHERE lado = 'H') THROW 50001, N'El modelo debe tener al menos una línea al debe y una al haber.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE lado NOT IN ('D','H') OR base IS NULL) THROW 50001, N'Hay líneas con lado o base inválidos.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE NOT (
          (@tipo_operacion = N'Venta' AND base IN (N'COBRADO',N'CREDITO',N'TOTAL',N'COSTO'))
       OR (@tipo_operacion = N'Compra' AND base IN (N'MERCADERIA',N'DURABLE',N'OTROS',N'TOTAL'))
       OR (@tipo_operacion = N'PagoProveedor' AND base = N'MONTO') OR (@tipo_operacion = N'CobroCredito' AND base = N'MONTO')
       OR (@tipo_operacion = N'Gasto' AND base = N'IMPORTE') OR (@tipo_operacion = N'Depreciacion' AND base = N'DEPRECIACION')
       OR (@tipo_operacion IN (N'CostoTercero',N'CostoPropio') AND base = N'IMPORTE')))
        THROW 50001, N'Hay bases que no corresponden a este tipo de operación.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE id_cuenta IS NULL AND base NOT IN (N'COBRADO',N'MONTO',N'IMPORTE')) THROW 50001, N'Solo COBRADO, MONTO e IMPORTE pueden usar la cuenta del medio de pago.', 1;
    IF EXISTS (SELECT 1 FROM #l l LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta AND c.estado = N'Activa' WHERE l.id_cuenta IS NOT NULL AND c.id_cuenta IS NULL)
        THROW 50001, N'Hay cuentas inexistentes o bloqueadas en el modelo.', 1;
    DECLARE @v INT = COALESCE((SELECT MAX(version) FROM dbo.ModeloContable WHERE tipo_operacion = @tipo_operacion),0) + 1, @id INT;
    BEGIN TRAN;
        INSERT dbo.ModeloContable(tipo_operacion,version,estado) VALUES (@tipo_operacion,@v,N'Inactivo');
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleModeloContable(id_modelo,id_cuenta,lado,base) SELECT @id,id_cuenta,lado,base FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable configurado', @id;
    COMMIT;
    SELECT @id AS id_modelo, @v AS version;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Activar @id_modelo INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar la contabilidad.', 1;
    DECLARE @tipo NVARCHAR(20) = (SELECT tipo_operacion FROM dbo.ModeloContable WHERE id_modelo = @id_modelo);
    IF @tipo IS NULL THROW 50001, N'El modelo no existe.', 1;
    BEGIN TRAN;
        UPDATE dbo.ModeloContable SET estado = N'Inactivo' WHERE tipo_operacion = @tipo AND estado = N'Activo';
        UPDATE dbo.ModeloContable SET estado = N'Activo' WHERE id_modelo = @id_modelo;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Modelo contable activado', @id_modelo;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ModeloContable_Listar @tipo_operacion NVARCHAR(20) = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT m.id_modelo, m.tipo_operacion, m.version, m.estado, d.lado, d.base, COALESCE(c.codigo + N' ' + c.nombre, N'(cuenta del medio de pago)') AS cuenta
    FROM dbo.ModeloContable m JOIN dbo.DetalleModeloContable d ON d.id_modelo = m.id_modelo LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE @tipo_operacion IS NULL OR m.tipo_operacion = @tipo_operacion ORDER BY m.tipo_operacion, m.version DESC, d.lado DESC, d.id_detalle;
END;
GO
/* ---------- Periodos (CU-57) ---------- */
CREATE OR ALTER VIEW dbo.vw_OperacionesSinAsiento AS
    SELECT N'Venta' AS tipo_origen, v.id_venta AS id_origen, CAST(v.fecha AS DATE) AS fecha FROM dbo.Venta v
        WHERE v.estado = N'Confirmada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Venta' AND a.id_origen = v.id_venta)
    UNION ALL SELECT N'Compra', c.id_compra, c.fecha FROM dbo.Compra c
        WHERE c.estado <> N'Anulada' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Compra' AND a.id_origen = c.id_compra)
    UNION ALL SELECT N'PagoProveedor', p.id_pago, p.fecha FROM dbo.PagoProveedor p
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'PagoProveedor' AND a.id_origen = p.id_pago)
    UNION ALL SELECT N'Gasto', g.id_gasto, g.fecha FROM dbo.Gasto g
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'Gasto' AND a.id_origen = g.id_gasto)
    UNION ALL SELECT N'CobroCredito', c.id_cobro, CAST(c.fecha AS DATE) FROM dbo.Cobro c
        WHERE c.posterior = 1 AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CobroCredito' AND a.id_origen = c.id_cobro)
    UNION ALL SELECT N'CostoTercero', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Tercero' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoTercero' AND a.id_origen = x.id_costo)
    UNION ALL SELECT N'CostoPropio', x.id_costo, x.fecha FROM dbo.CostoAdicional x
        WHERE x.cobrado_por = N'Propio' AND NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.tipo_origen = N'CostoPropio' AND a.id_origen = x.id_costo);
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Cerrar @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes AND estado = N'Abierto') THROW 50001, N'El periodo no existe o ya está cerrado.', 1;
    IF EXISTS (SELECT 1 FROM dbo.vw_OperacionesSinAsiento WHERE YEAR(fecha) = @anio AND MONTH(fecha) = @mes)
        THROW 50001, N'Hay operaciones del periodo sin contabilizar. Ejecute usp_Asiento_GenerarPendientes antes de cerrar.', 1;
    UPDATE dbo.PeriodoContable SET estado = N'Cerrado' WHERE anio = @anio AND mes = @mes;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo cerrado', @anio;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Reabrir @anio SMALLINT, @mes TINYINT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'PERIODOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar periodos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'Reabrir un periodo exige indicar el motivo.', 1;
    UPDATE dbo.PeriodoContable SET estado = N'Abierto' WHERE anio = @anio AND mes = @mes AND estado = N'Cerrado';
    IF @@ROWCOUNT = 0 THROW 50001, N'El periodo no existe o ya está abierto.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Periodo reabierto', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_PeriodoContable_Listar @anio SMALLINT = NULL, @id_usuario_consulta INT
AS BEGIN SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1; SELECT id_periodo, anio, mes, estado FROM dbo.PeriodoContable WHERE @anio IS NULL OR anio = @anio ORDER BY anio, mes; END;
GO
/* ---------- Motor de asientos (CU-54) ----------
   usp_Asiento_Construir lo usan los demás procedimientos: espera una tabla temporal #base(base, id_cuenta, valor) creada por quien lo llama.
   id_cuenta NULL en #base = importe para líneas del modelo con cuenta fija; con valor = importe para líneas que usan la cuenta del medio de pago. */
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Construir
    @tipo_operacion NVARCHAR(20), @id_origen INT, @fecha DATE, @glosa NVARCHAR(200), @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = @tipo_operacion AND id_origen = @id_origen) THROW 50001, N'La operación ya fue contabilizada.', 1;
    DECLARE @modelo INT = (SELECT id_modelo FROM dbo.ModeloContable WHERE tipo_operacion = @tipo_operacion AND estado = N'Activo');
    IF @modelo IS NULL THROW 50001, N'No hay un modelo contable activo para esta operación.', 1;
    CREATE TABLE #lin(id_cuenta INT, debe DECIMAL(14,2), haber DECIMAL(14,2));
    INSERT #lin
    SELECT COALESCE(m.id_cuenta, b.id_cuenta), CASE WHEN m.lado = 'D' THEN b.valor ELSE 0 END, CASE WHEN m.lado = 'H' THEN b.valor ELSE 0 END
    FROM dbo.DetalleModeloContable m
    JOIN #base b ON b.base = m.base AND ((m.id_cuenta IS NOT NULL AND b.id_cuenta IS NULL) OR (m.id_cuenta IS NULL AND b.id_cuenta IS NOT NULL))
    WHERE m.id_modelo = @modelo AND b.valor > 0;
    IF NOT EXISTS (SELECT 1 FROM #lin) THROW 50001, N'La operación no genera importes contables con el modelo activo.', 1;
    IF EXISTS (SELECT 1 FROM #lin l JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta WHERE c.estado <> N'Activa') THROW 50001, N'El modelo usa una cuenta contable bloqueada.', 1;
    DECLARE @debe DECIMAL(14,2) = (SELECT SUM(debe) FROM #lin), @haber DECIMAL(14,2) = (SELECT SUM(haber) FROM #lin);
    IF @debe <> @haber
    BEGIN
        DECLARE @m NVARCHAR(300) = N'El asiento no cuadra (debe ' + CAST(@debe AS NVARCHAR(30)) + N', haber ' + CAST(@haber AS NVARCHAR(30)) + N'). Revise el modelo contable.';
        THROW 50001, @m, 1;
    END
    DECLARE @anio SMALLINT = YEAR(@fecha), @mes TINYINT = MONTH(@fecha), @per INT, @estado NVARCHAR(10);
    SELECT @per = id_periodo, @estado = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    DECLARE @id INT;
    BEGIN TRAN;
        IF @per IS NULL
        BEGIN
            INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio);
            SET @per = SCOPE_IDENTITY(); SET @estado = N'Abierto';
        END
        IF @estado = N'Cerrado' THROW 50005, N'El periodo contable está cerrado.', 1;
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo,id_modelo) VALUES (@fecha,@debe,@haber,@tipo_operacion,@id_origen,@glosa,@per,@modelo);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id,id_cuenta,debe,haber FROM #lin;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento generado', @id;
    COMMIT;
    IF @devolver = 1 SELECT @id AS id_asiento, @debe AS total;
END;
GO
-- CU-54: genera el asiento de una operación confirmada (Venta, Compra, PagoProveedor, Gasto, CobroCredito)
-- Versión interna: NO comprueba permisos. Solo debe llamarse desde otros procedimientos (contabilización automática y pendientes);
-- la aplicación debe usar usp_Asiento_Generar, que sí los exige. Ver el script 08 para restringirla.
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarInterno @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @tipo_origen NOT IN (N'Venta',N'Compra',N'PagoProveedor',N'Gasto',N'CobroCredito',N'CostoTercero',N'CostoPropio') THROW 50001, N'Tipo de operación no contabilizable con este procedimiento.', 1;
    CREATE TABLE #base(base NVARCHAR(12), id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @fecha DATE, @glosa NVARCHAR(200), @total DECIMAL(14,2), @estado NVARCHAR(20), @fdt DATETIME2(0), @medio INT, @cuenta_medio INT;
    IF @tipo_origen = N'Venta'
    BEGIN
        SELECT @total = total, @estado = estado, @fdt = fecha FROM dbo.Venta WHERE id_venta = @id_origen;
        IF @estado IS NULL OR @estado <> N'Confirmada' THROW 50001, N'Solo se contabilizan ventas confirmadas.', 1;
        SET @fecha = CAST(@fdt AS DATE); SET @glosa = N'Venta ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        INSERT #base SELECT N'COSTO', NULL, SUM(d.cantidad * p.precio_costo) FROM dbo.DetalleVenta d JOIN dbo.Producto p ON p.id_producto = d.id_producto WHERE d.id_venta = @id_origen;
        INSERT #base SELECT N'CREDITO', NULL, monto_original FROM dbo.CuentaPorCobrar WHERE id_venta = @id_origen;
        INSERT #base SELECT N'COBRADO', m.id_cuenta_contable, SUM(c.monto) FROM dbo.Cobro c JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
                     WHERE c.id_venta = @id_origen AND c.posterior = 0 GROUP BY m.id_cuenta_contable;
    END
    ELSE IF @tipo_origen = N'Compra'
    BEGIN
        SELECT @total = total, @estado = estado, @fecha = fecha FROM dbo.Compra WHERE id_compra = @id_origen;
        IF @estado IS NULL OR @estado = N'Anulada' THROW 50001, N'La compra no existe o está anulada.', 1;
        SET @glosa = N'Compra ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'TOTAL', NULL, @total);
        -- la mercadería entra al inventario por su factura más lo que cobra el mismo proveedor (flete incluido en su factura); los costos de terceros y propios tienen su propio asiento
        INSERT #base SELECT N'MERCADERIA', NULL, COALESCE(SUM(cantidad * costo_unitario),0) + COALESCE((SELECT SUM(importe) FROM dbo.CostoAdicional WHERE id_compra = @id_origen AND cobrado_por = N'Proveedor'),0)
                     FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'Mercaderia';
        INSERT #base SELECT N'DURABLE', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino = N'BienDurable';
        INSERT #base SELECT N'OTROS', NULL, COALESCE(SUM(cantidad * costo_unitario),0) FROM dbo.DetalleCompra WHERE id_compra = @id_origen AND destino IN (N'Suministro',N'Gasto');
    END
    ELSE IF @tipo_origen = N'PagoProveedor'
    BEGIN
        SELECT @total = monto, @fecha = fecha, @medio = id_medio FROM dbo.PagoProveedor WHERE id_pago = @id_origen;
        IF @total IS NULL THROW 50001, N'El pago no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Pago a proveedor ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'Gasto'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.Gasto WHERE id_gasto = @id_origen;
        IF @total IS NULL THROW 50001, N'El gasto no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Gasto ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE IF @tipo_origen = N'CostoTercero'
    BEGIN
        SELECT @total = importe, @fecha = fecha FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Tercero';
        IF @total IS NULL THROW 50001, N'El costo adicional de un tercero no existe.', 1;
        SET @glosa = N'Costo adicional (tercero) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total);
    END
    ELSE IF @tipo_origen = N'CostoPropio'
    BEGIN
        SELECT @total = importe, @fecha = fecha, @medio = id_medio FROM dbo.CostoAdicional WHERE id_costo = @id_origen AND cobrado_por = N'Propio';
        IF @total IS NULL THROW 50001, N'El costo adicional pagado por la farmacia no existe.', 1;
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Costo adicional (propio) ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'IMPORTE', NULL, @total), (N'IMPORTE', @cuenta_medio, @total);
    END
    ELSE
    BEGIN
        SELECT @total = monto, @fdt = fecha, @medio = id_medio FROM dbo.Cobro WHERE id_cobro = @id_origen AND posterior = 1;
        IF @total IS NULL THROW 50001, N'El cobro de crédito no existe.', 1;
        SET @fecha = CAST(@fdt AS DATE);
        SET @cuenta_medio = (SELECT id_cuenta_contable FROM dbo.MedioPago WHERE id_medio = @medio);
        SET @glosa = N'Cobro de crédito ' + CAST(@id_origen AS NVARCHAR(10));
        INSERT #base VALUES (N'MONTO', NULL, @total), (N'MONTO', @cuenta_medio, @total);
    END
    EXEC dbo.usp_Asiento_Construir @tipo_origen, @id_origen, @fecha, @glosa, @id_usuario, @devolver;
END;
GO
-- Contabiliza una operación a pedido de una persona con permiso (uso manual)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Generar @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen, @id_origen, @id_usuario, @devolver;
END;
GO
-- Contabilización automática: la llaman las operaciones (venta, pago, gasto, cobro de crédito, recepción) después de confirmarse.
-- No exige permisos contables a quien opera, y un fallo (falta de modelo activo, periodo cerrado) NO bloquea la operación:
-- queda anotado en el historial y la operación sigue en vw_OperacionesSinAsiento para que usp_Asiento_GenerarPendientes la reintente.
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_ContabilizarAuto @tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    -- si quien llama ya tiene una transacción abierta, un error aquí la dejaría inutilizable: se deja pendiente
    IF @@TRANCOUNT > 0 RETURN;
    BEGIN TRY
        EXEC dbo.usp_Asiento_GenerarInterno @tipo_origen, @id_origen, @id_usuario, 0;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        DECLARE @ref NVARCHAR(200) = LEFT(@tipo_origen + N' ' + CAST(@id_origen AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(), 200);
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento pendiente de contabilizar', @ref;
    END CATCH
END;
GO
-- Contabiliza todas las operaciones pendientes; informa cuáles fallaron y por qué (por ejemplo, periodo cerrado)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_GenerarPendientes @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para generar asientos.', 1;
    CREATE TABLE #pend(n INT IDENTITY(1,1), tipo_origen NVARCHAR(20), id_origen INT);
    CREATE TABLE #err(tipo_origen NVARCHAR(20), id_origen INT, mensaje NVARCHAR(400));
    INSERT #pend(tipo_origen,id_origen) SELECT tipo_origen, id_origen FROM dbo.vw_OperacionesSinAsiento ORDER BY fecha, tipo_origen, id_origen;
    DECLARE @i INT = 1, @max INT = (SELECT COALESCE(MAX(n),0) FROM #pend), @t NVARCHAR(20), @id INT, @ok INT = 0;
    WHILE @i <= @max
    BEGIN
        SELECT @t = tipo_origen, @id = id_origen FROM #pend WHERE n = @i;
        BEGIN TRY
            EXEC dbo.usp_Asiento_GenerarInterno @t, @id, @id_usuario, 0;
            SET @ok += 1;
        END TRY
        BEGIN CATCH
            IF XACT_STATE() <> 0 ROLLBACK TRAN;
            INSERT #err VALUES (@t, @id, LEFT(ERROR_MESSAGE(),400));
        END CATCH
        SET @i += 1;
    END
    SELECT @ok AS asientos_generados, (SELECT COUNT(*) FROM #err) AS con_error;
    SELECT tipo_origen, id_origen, mensaje FROM #err;
END;
GO
-- CU-55
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Consultar @id_asiento INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @tipo_origen NVARCHAR(20) = NULL, @id_cuenta INT = NULL, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario_consulta, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT a.id_asiento, a.fecha, a.tipo_origen, a.id_origen, a.glosa, a.total_debe, a.total_haber, a.estado, a.id_asiento_revierte
    FROM dbo.Asiento a
    WHERE (@id_asiento IS NULL OR a.id_asiento = @id_asiento) AND (@desde IS NULL OR a.fecha >= @desde) AND (@hasta IS NULL OR a.fecha <= @hasta)
      AND (@tipo_origen IS NULL OR a.tipo_origen = @tipo_origen)
      AND (@id_cuenta IS NULL OR EXISTS (SELECT 1 FROM dbo.DetalleAsiento d WHERE d.id_asiento = a.id_asiento AND d.id_cuenta = @id_cuenta))
    ORDER BY a.fecha DESC, a.id_asiento DESC;
    IF @id_asiento IS NOT NULL
        SELECT d.id_detalle, c.codigo, c.nombre AS cuenta, d.debe, d.haber FROM dbo.DetalleAsiento d JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta WHERE d.id_asiento = @id_asiento ORDER BY d.id_detalle;
END;
GO
-- CU-56: reversión (asiento inverso vinculado al original, que nunca se edita ni se borra)
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_Revertir @id_asiento INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 AND dbo.fn_TienePermiso(@id_usuario, N'VENTAS_ANULAR') = 0 THROW 50003, N'No tiene permiso para revertir asientos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    DECLARE @tipo NVARCHAR(20), @estado NVARCHAR(15), @debe DECIMAL(14,2);
    SELECT @tipo = tipo_origen, @estado = estado, @debe = total_debe FROM dbo.Asiento WITH (UPDLOCK) WHERE id_asiento = @id_asiento;
    IF @tipo IS NULL THROW 50001, N'El asiento no existe.', 1;
    IF @estado <> N'Contabilizado' OR @tipo = N'Reversion' THROW 50001, N'Solo se puede revertir un asiento contabilizado que no sea una reversión.', 1;
    DECLARE @hoy DATE = CAST(SYSDATETIME() AS DATE), @anio SMALLINT = YEAR(SYSDATETIME()), @mes TINYINT = MONTH(SYSDATETIME()), @per INT, @est NVARCHAR(10), @id INT;
    SELECT @per = id_periodo, @est = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    BEGIN TRAN;
        IF @per IS NULL BEGIN INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio); SET @per = SCOPE_IDENTITY(); SET @est = N'Abierto'; END
        IF @est = N'Cerrado' THROW 50005, N'El periodo contable actual está cerrado.', 1;
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo,id_asiento_revierte)
        VALUES (@hoy,@debe,@debe,N'Reversion',@id_asiento,LEFT(N'Reversión del asiento ' + CAST(@id_asiento AS NVARCHAR(10)) + N': ' + @motivo,200),@per,@id_asiento);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id, id_cuenta, haber, debe FROM dbo.DetalleAsiento WHERE id_asiento = @id_asiento;
        UPDATE dbo.Asiento SET estado = N'Revertido' WHERE id_asiento = @id_asiento;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Asiento revertido', @id_asiento;
    COMMIT;
    SELECT @id AS id_asiento_reversion;
END;
GO
-- CU-56: ajuste manual. Líneas (JSON): [{"id_cuenta":1,"debe":100,"haber":0},{"id_cuenta":2,"debe":0,"haber":100}]
CREATE OR ALTER PROCEDURE dbo.usp_Asiento_RegistrarAjuste @fecha DATE, @glosa NVARCHAR(200), @lineas NVARCHAR(MAX), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para registrar ajustes.', 1;
    IF NULLIF(LTRIM(RTRIM(@glosa)),N'') IS NULL THROW 50001, N'La glosa es obligatoria.', 1;
    IF ISJSON(@lineas) <> 1 THROW 50001, N'Las líneas deben ser un JSON válido.', 1;
    CREATE TABLE #l(id_cuenta INT, debe DECIMAL(14,2), haber DECIMAL(14,2));
    INSERT #l SELECT id_cuenta, COALESCE(debe,0), COALESCE(haber,0) FROM OPENJSON(@lineas) WITH (id_cuenta INT '$.id_cuenta', debe DECIMAL(14,2) '$.debe', haber DECIMAL(14,2) '$.haber');
    IF (SELECT COUNT(*) FROM #l) < 2 THROW 50001, N'Un ajuste necesita al menos dos líneas.', 1;
    IF EXISTS (SELECT 1 FROM #l WHERE NOT ((debe > 0 AND haber = 0) OR (debe = 0 AND haber > 0))) THROW 50001, N'Cada línea debe tener importe solo en el debe o solo en el haber.', 1;
    IF EXISTS (SELECT 1 FROM #l l LEFT JOIN dbo.CuentaContable c ON c.id_cuenta = l.id_cuenta AND c.estado = N'Activa' WHERE c.id_cuenta IS NULL) THROW 50001, N'Hay cuentas inexistentes o bloqueadas.', 1;
    DECLARE @debe DECIMAL(14,2) = (SELECT SUM(debe) FROM #l), @haber DECIMAL(14,2) = (SELECT SUM(haber) FROM #l);
    IF @debe <> @haber THROW 50001, N'El ajuste no cuadra: el debe debe ser igual al haber.', 1;
    DECLARE @anio SMALLINT = YEAR(@fecha), @mes TINYINT = MONTH(@fecha), @per INT, @est NVARCHAR(10), @id INT, @n INT;
    SELECT @per = id_periodo, @est = estado FROM dbo.PeriodoContable WHERE anio = @anio AND mes = @mes;
    BEGIN TRAN;
        IF @per IS NULL BEGIN INSERT dbo.PeriodoContable(mes,anio) VALUES (@mes,@anio); SET @per = SCOPE_IDENTITY(); SET @est = N'Abierto'; END
        IF @est = N'Cerrado' THROW 50005, N'El periodo contable está cerrado.', 1;
        SELECT @n = COALESCE(MAX(id_origen),0) + 1 FROM dbo.Asiento WITH (UPDLOCK, HOLDLOCK) WHERE tipo_origen = N'Ajuste';
        INSERT dbo.Asiento(fecha,total_debe,total_haber,tipo_origen,id_origen,glosa,id_periodo) VALUES (@fecha,@debe,@haber,N'Ajuste',@n,@glosa,@per);
        SET @id = SCOPE_IDENTITY();
        INSERT dbo.DetalleAsiento(id_asiento,id_cuenta,debe,haber) SELECT @id,id_cuenta,debe,haber FROM #l;
        EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Ajuste contable registrado', @id;
    COMMIT;
    SELECT @id AS id_asiento;
END;
GO
/* ---------- Activos fijos (CU-58) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_Registrar
    @descripcion NVARCHAR(150), @costo DECIMAL(14,2), @fecha_adquisicion DATE, @vida_util_meses INT, @id_detalle_compra INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF @costo IS NULL OR @costo <= 0 OR @vida_util_meses IS NULL OR @vida_util_meses <= 0 THROW 50001, N'El costo y la vida útil deben ser mayores que cero.', 1;
    IF @id_detalle_compra IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.DetalleCompra WHERE id_detalle = @id_detalle_compra AND destino = N'BienDurable')
        THROW 50001, N'La línea de compra indicada no existe o no está clasificada como bien durable.', 1;
    INSERT dbo.ActivoFijo(descripcion,costo,fecha_adquisicion,vida_util,id_detalle_compra) VALUES (@descripcion,@costo,@fecha_adquisicion,@vida_util_meses,@id_detalle_compra);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Activo fijo registrado', @id;
    SELECT @id AS id_activo;
END;
GO
-- Depreciación en línea recta del mes indicado: actualiza cada activo y genera un asiento único del mes
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_CalcularDepreciacion @anio SMALLINT, @mes TINYINT, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF @mes NOT BETWEEN 1 AND 12 THROW 50001, N'Mes inválido.', 1;
    DECLARE @origen INT = @anio * 100 + @mes, @fin DATE = EOMONTH(DATEFROMPARTS(@anio,@mes,1));
    IF EXISTS (SELECT 1 FROM dbo.Asiento WHERE tipo_origen = N'Depreciacion' AND id_origen = @origen) THROW 50001, N'La depreciación de ese mes ya fue calculada.', 1;
    CREATE TABLE #base(base NVARCHAR(12), id_cuenta INT NULL, valor DECIMAL(14,2));
    DECLARE @total DECIMAL(14,2), @cant INT;
    BEGIN TRAN;
        SELECT id_activo, CASE WHEN ROUND(costo / vida_util, 2) > costo - depreciacion_acumulada THEN costo - depreciacion_acumulada ELSE ROUND(costo / vida_util, 2) END AS cuota
        INTO #cuotas FROM dbo.ActivoFijo WHERE estado = N'EnUso' AND fecha_adquisicion <= @fin AND depreciacion_acumulada < costo;
        SELECT @total = COALESCE(SUM(cuota),0), @cant = COUNT(*) FROM #cuotas;
        IF @total <= 0 THROW 50001, N'No hay activos con depreciación pendiente en ese mes.', 1;
        UPDATE a SET depreciacion_acumulada = a.depreciacion_acumulada + c.cuota FROM dbo.ActivoFijo a JOIN #cuotas c ON c.id_activo = a.id_activo;
        INSERT #base VALUES (N'DEPRECIACION', NULL, @total);
        EXEC dbo.usp_Asiento_Construir N'Depreciacion', @origen, @fin, N'Depreciación de activos fijos', @id_usuario;
    COMMIT;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_DarDeBaja @id_activo INT, @motivo NVARCHAR(200), @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'ACTIVOS_GESTIONAR') = 0 THROW 50003, N'No tiene permiso para gestionar activos fijos.', 1;
    IF NULLIF(LTRIM(RTRIM(@motivo)),N'') IS NULL THROW 50001, N'El motivo es obligatorio.', 1;
    UPDATE dbo.ActivoFijo SET estado = N'DadoDeBaja' WHERE id_activo = @id_activo AND estado = N'EnUso';
    IF @@ROWCOUNT = 0 THROW 50001, N'El activo no existe o ya fue dado de baja.', 1;
    EXEC dbo.usp_Historial_Registrar @id_usuario, N'Contabilidad', N'Activo fijo dado de baja', @motivo;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ActivoFijo_Listar @solo_en_uso BIT = 1, @id_usuario_consulta INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TieneAlgunPermiso(@id_usuario_consulta, N'ACTIVOS_GESTIONAR', N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar los activos fijos.', 1;
    SELECT id_activo, descripcion, costo, fecha_adquisicion, vida_util AS vida_util_meses, depreciacion_acumulada, costo - depreciacion_acumulada AS valor_en_libros, estado
    FROM dbo.ActivoFijo WHERE @solo_en_uso = 0 OR estado = N'EnUso' ORDER BY fecha_adquisicion;
END;
GO
/* ---------- Reportes contables (CU-59) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_LibroDiario @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT a.fecha, a.id_asiento, a.glosa, c.codigo, c.nombre AS cuenta, d.debe, d.haber
    FROM dbo.Asiento a JOIN dbo.DetalleAsiento d ON d.id_asiento = a.id_asiento JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE a.fecha BETWEEN @desde AND @hasta ORDER BY a.fecha, a.id_asiento, d.id_detalle;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Mayor @id_cuenta INT, @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    DECLARE @nat NVARCHAR(10) = (SELECT naturaleza FROM dbo.CuentaContable WHERE id_cuenta = @id_cuenta);
    IF @nat IS NULL THROW 50001, N'La cuenta no existe.', 1;
    SELECT a.fecha, a.id_asiento, a.glosa, d.debe, d.haber,
           SUM(CASE WHEN @nat = N'Deudora' THEN d.debe - d.haber ELSE d.haber - d.debe END) OVER (ORDER BY a.fecha, a.id_asiento, d.id_detalle ROWS UNBOUNDED PRECEDING) AS saldo
    FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento
    WHERE d.id_cuenta = @id_cuenta AND a.fecha BETWEEN @desde AND @hasta ORDER BY a.fecha, a.id_asiento, d.id_detalle;
END;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_BalanceComprobacion @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'CONTABILIDAD_CONSULTAR') = 0 THROW 50003, N'No tiene permiso para consultar la contabilidad.', 1;
    SELECT c.codigo, c.nombre, c.tipo, SUM(d.debe) AS total_debe, SUM(d.haber) AS total_haber,
           CASE WHEN SUM(d.debe) >= SUM(d.haber) THEN SUM(d.debe) - SUM(d.haber) ELSE 0 END AS saldo_deudor,
           CASE WHEN SUM(d.haber) > SUM(d.debe) THEN SUM(d.haber) - SUM(d.debe) ELSE 0 END AS saldo_acreedor
    FROM dbo.DetalleAsiento d JOIN dbo.Asiento a ON a.id_asiento = d.id_asiento JOIN dbo.CuentaContable c ON c.id_cuenta = d.id_cuenta
    WHERE a.fecha BETWEEN @desde AND @hasta GROUP BY c.codigo, c.nombre, c.tipo ORDER BY c.codigo;
END;
GO

/* ================= REPORTES OPERATIVOS ================= */
-- CU-60: ventas confirmadas por día, por producto y por medio de pago
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Ventas @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT CAST(v.fecha AS DATE) AS dia, COUNT(*) AS ventas, SUM(v.total) AS total, SUM(v.descuento_total) AS descuentos
    FROM dbo.Venta v WHERE v.estado = N'Confirmada' AND v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY CAST(v.fecha AS DATE) ORDER BY dia;
    SELECT p.nombre AS producto, SUM(d.cantidad) AS unidades, SUM(d.subtotal) AS importe
    FROM dbo.DetalleVenta d JOIN dbo.Venta v ON v.id_venta = d.id_venta AND v.estado = N'Confirmada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE v.fecha >= @desde AND v.fecha < DATEADD(DAY,1,@hasta) GROUP BY p.nombre ORDER BY importe DESC;
    SELECT m.nombre AS medio_pago, COUNT(*) AS cobros, SUM(c.monto) AS importe
    FROM dbo.Cobro c JOIN dbo.Venta v ON v.id_venta = c.id_venta AND v.estado <> N'Anulada' JOIN dbo.MedioPago m ON m.id_medio = c.id_medio
    WHERE c.fecha >= @desde AND c.fecha < DATEADD(DAY,1,@hasta) GROUP BY m.nombre ORDER BY importe DESC;
END;
GO
-- CU-61
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Compras @desde DATE, @hasta DATE, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT pv.nombre AS proveedor, COUNT(*) AS compras, SUM(c.total) AS total_comprado, SUM(c.saldo_por_pagar) AS saldo_por_pagar
    FROM dbo.Compra c JOIN dbo.Proveedor pv ON pv.id_proveedor = c.id_proveedor WHERE c.estado <> N'Anulada' AND c.fecha BETWEEN @desde AND @hasta GROUP BY pv.nombre ORDER BY total_comprado DESC;
    SELECT p.nombre AS producto, SUM(d.cantidad) AS unidades, SUM(d.cantidad * d.costo_unitario) AS costo_factura, SUM(d.cantidad * COALESCE(d.costo_ajustado,d.costo_unitario)) AS costo_ajustado
    FROM dbo.DetalleCompra d JOIN dbo.Compra c ON c.id_compra = d.id_compra AND c.estado <> N'Anulada' JOIN dbo.Producto p ON p.id_producto = d.id_producto
    WHERE c.fecha BETWEEN @desde AND @hasta GROUP BY p.nombre ORDER BY costo_ajustado DESC;
END;
GO
-- CU-62
CREATE OR ALTER PROCEDURE dbo.usp_Reporte_Inventario @dias_vencimiento INT = NULL, @id_usuario INT
AS BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_TienePermiso(@id_usuario, N'REPORTES_VER') = 0 THROW 50003, N'No tiene permiso para ver reportes.', 1;
    SELECT p.nombre AS producto, SUM(l.cantidad) AS unidades, SUM(l.cantidad * p.precio_costo) AS valor_al_costo
    FROM dbo.Lote l JOIN dbo.Producto p ON p.id_producto = l.id_producto WHERE l.cantidad > 0 GROUP BY p.nombre ORDER BY valor_al_costo DESC;
    EXEC dbo.usp_Inventario_AlertasVencimiento @dias_vencimiento, @id_usuario;
END;
GO

