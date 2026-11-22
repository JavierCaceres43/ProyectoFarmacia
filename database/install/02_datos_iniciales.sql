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
