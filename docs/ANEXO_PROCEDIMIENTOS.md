# ANEXO — Catálogo de procedimientos, tablas y funciones de la base de datos

> **Generado automáticamente** a partir de `FarmaciaMaman_instalacion_completa.sql` (scripts 01 a 06). No editar a mano: si cambia el SQL, volver a generar.

> Úselo como **contrato** entre la base de datos y el backend: cada fila es un procedimiento almacenado que el backend debe invocar con exactamente esos parámetros.

**Cómo leer las columnas**

- **Parámetros**: tal como están declarados (`= valor` indica que es opcional). Los parámetros `@id_usuario*` deben llenarse SIEMPRE con el usuario de la sesión autenticada, nunca con un valor enviado por el navegador.
- **Permiso**: permiso(s) que valida el procedimiento con `fn_TienePermiso` / `fn_TieneAlgunPermiso` (si hay varios, basta uno cuando el procedimiento usa `fn_TieneAlgunPermiso`). Vacío = el procedimiento no valida permisos por sí mismo.
- **Aviso sobre «Permiso»**: la columna lista los permisos que aparecen en el código, pero algunos procedimientos los aplican de forma **condicional**. Ejemplo: `usp_Usuario_CambiarContrasena` exige `USUARIOS_GESTIONAR` solo si se cambia la contraseña de **otro** usuario; el propio usuario puede cambiar la suya. Ante la duda, leer el procedimiento.
- **Hist.**: `sí` si deja una fila en `HistorialActividad`.
- **Tran.**: `sí` si abre una transacción propia (`BEGIN TRAN`).
- **Errores**: códigos `THROW` que puede lanzar (50001 regla de negocio, 50002 estado de lote/reservas, 50003 sin permiso, 50004 límite de crédito, 50005 periodo contable cerrado).


## Seguridad y acceso (`seguridad`)

Funciones transversales (las usan todos los módulos): `fn_TienePermiso(@id_usuario, @permiso)`, `fn_TieneAlgunPermiso(@id_usuario, @permiso1, @permiso2)`, `fn_ParametroInt(@clave, @defecto)`.

**Tablas**

- `Rol` (id_rol, nombre)
- `Permiso` (id_permiso, nombre)
- `RolPermiso` (id_rol, id_permiso)
- `Usuario` (id_usuario, nombre, usuario, contrasena_cifrada, estado, intentos_fallidos, bloqueado_hasta, debe_cambiar_clave, id_rol)
- `HistorialActividad` (id_historial, fecha_hora, modulo, accion, referencia, id_usuario)
- `Parametro` (clave, valor, descripcion)

**Procedimientos (14)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Usuario_ObtenerCredencial` | `@usuario NVARCHAR(50)` | — | no | no | — | 780 |
| `usp_Usuario_RegistrarIngreso` | `@id_usuario INT, @exitoso BIT` | — | sí | no | 50001 | 790 |
| `usp_Usuario_CerrarSesion` | `@id_usuario INT` | — | sí | no | — | 825 |
| `usp_Usuario_CambiarContrasena` | `@id_usuario INT, @nueva_hash NVARCHAR(255), @id_usuario_actor INT` | USUARIOS_GESTIONAR | sí | no | 50001, 50003 | 833 |
| `usp_Usuario_Registrar` | `@nombre NVARCHAR(100), @usuario NVARCHAR(50), @contrasena_cifrada NVARCHAR(255), @id_rol INT, @id_usuario_admin INT` | USUARIOS_GESTIONAR | sí | no | 50001, 50003 | 845 |
| `usp_Usuario_Modificar` | `@id_usuario INT, @nombre NVARCHAR(100), @id_rol INT, @id_usuario_admin INT` | USUARIOS_GESTIONAR | sí | no | 50001, 50003 | 858 |
| `usp_Usuario_Habilitar` | `@id_usuario INT, @id_usuario_admin INT` | USUARIOS_GESTIONAR | sí | no | 50001, 50003 | 868 |
| `usp_Usuario_Deshabilitar` | `@id_usuario INT, @id_usuario_admin INT` | USUARIOS_GESTIONAR | sí | no | 50001, 50003 | 878 |
| `usp_Usuario_Listar` | `@estado NVARCHAR(15) = NULL, @id_usuario_consulta INT` | USUARIOS_GESTIONAR | no | no | 50003 | 890 |
| `usp_Usuario_TienePermiso` | `@id_usuario INT, @permiso NVARCHAR(60)` | — | no | no | — | 899 |
| `usp_Rol_Registrar` | `@nombre NVARCHAR(50), @id_usuario_admin INT` | ROLES_GESTIONAR | no | no | 50001, 50003 | 902 |
| `usp_Rol_AsignarPermisos` | `@id_rol INT, @ids_permisos NVARCHAR(MAX), @id_usuario_admin INT` | ROLES_GESTIONAR | sí | sí | 50001, 50003 | 912 |
| `usp_Rol_ConsultarPermisos` | `@id_rol INT, @id_usuario_consulta INT` | ROLES_GESTIONAR | no | no | 50003 | 929 |
| `usp_Permiso_Listar` | `@id_usuario_consulta INT` | ROLES_GESTIONAR | no | no | 50003 | 936 |


## Administración (`administracion`)

**Procedimientos (4)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Historial_Consultar` | `@id_usuario_consulta INT, @desde DATETIME2 = NULL, @hasta DATETIME2 = NULL, @id_usuario INT = NULL, @modulo NVARCHAR(40) = NULL` | HISTORIAL_VER | no | no | 50003 | 940 |
| `usp_Parametro_Listar` | `@id_usuario_consulta INT` | PARAMETROS_GESTIONAR | no | no | 50003 | 953 |
| `usp_Parametro_Modificar` | `@clave NVARCHAR(50), @valor NVARCHAR(200), @id_usuario INT` | PARAMETROS_GESTIONAR | sí | no | 50001, 50003 | 956 |
| `usp_Respaldo_Generar` | `@carpeta NVARCHAR(260), @id_usuario INT` | RESPALDO_GENERAR | sí | no | 50003 | 967 |


## Catálogo de productos (`catalogo`)

**Tablas**

- `Categoria` (id_categoria, nombre, estado)
- `Producto` (id_producto, nombre, marca, presentacion, precio_costo, precio_venta, controla_lote, stock_minimo, estado, id_categoria)
- `CodigoProducto` (id_codigo, tipo, codigo, presentacion, activo, id_producto)

**Procedimientos (14)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Categoria_Registrar` | `@nombre NVARCHAR(80), @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 979 |
| `usp_Categoria_Modificar` | `@id_categoria INT, @nombre NVARCHAR(80), @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 988 |
| `usp_Categoria_Deshabilitar` | `@id_categoria INT, @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 997 |
| `usp_Categoria_Habilitar` | `@id_categoria INT, @id_usuario INT` | PRODUCTOS_GESTIONAR | sí | sí | 50001, 50003 | — |
| `usp_Categoria_Listar` | `@solo_habilitadas BIT = 1, @id_usuario_consulta INT` | PRODUCTOS_CONSULTAR | no | no | 50003 | 1005 |
| `usp_Producto_Registrar` | `@nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT, @precio_minimo_venta DECIMAL(12,2) = NULL, @es_fraccionable BIT = 0, @unidad_base NVARCHAR(30) = NULL, @tipo_dispensacion NVARCHAR(20) = N'OTC', @principio_activo NVARCHAR(120) = NULL, @concentracion NVARCHAR(60) = NULL, @forma_farmaceutica NVARCHAR(60) = NULL, @laboratorio NVARCHAR(100) = NULL, @registro_sanitario NVARCHAR(40) = NULL, @cadena_frio BIT = 0, @es_medicamento BIT = 1` | PRODUCTOS_GESTIONAR | sí | no | 50001, 50003 | 1010 |
| `usp_Producto_Modificar` | `@id_producto INT, @nombre NVARCHAR(150), @marca NVARCHAR(100), @presentacion NVARCHAR(100), @precio_costo DECIMAL(12,4), @precio_venta DECIMAL(12,2), @controla_lote BIT, @stock_minimo INT, @id_categoria INT, @id_usuario INT, @precio_minimo_venta DECIMAL(12,2) = NULL, @es_fraccionable BIT = NULL, @unidad_base NVARCHAR(30) = NULL, @tipo_dispensacion NVARCHAR(20) = NULL, @principio_activo NVARCHAR(120) = NULL, @concentracion NVARCHAR(60) = NULL, @forma_farmaceutica NVARCHAR(60) = NULL, @laboratorio NVARCHAR(100) = NULL, @registro_sanitario NVARCHAR(40) = NULL, @cadena_frio BIT = NULL, @es_medicamento BIT = NULL` | PRODUCTOS_GESTIONAR | sí | no | 50001, 50003 | 1027 |
| `usp_Producto_Deshabilitar` | `@id_producto INT, @id_usuario INT` | PRODUCTOS_GESTIONAR | sí | no | 50001, 50003 | 1045 |
| `usp_Producto_Habilitar` | `@id_producto INT, @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 1054 |
| `usp_Producto_Buscar` | `@texto NVARCHAR(150) = NULL, @id_categoria INT = NULL, @solo_habilitados BIT = 1, @id_usuario_consulta INT` | PRODUCTOS_CONSULTAR | no | no | 50003 | 1063 |
| `usp_Producto_ObtenerPorCodigo` | `@codigo NVARCHAR(60), @id_usuario_consulta INT` | PRODUCTOS_CONSULTAR | no | no | 50003 | 1079 |
| `usp_Producto_Obtener` | `@id_producto INT, @id_usuario_consulta INT` | PRODUCTOS_CONSULTAR | no | no | 50001, 50003 | — |
| `usp_Producto_SugerirPrecios` | `@margen_porc DECIMAL(6,2) = NULL, @solo_problemas BIT = 0, @id_usuario_consulta INT` | PRODUCTOS_GESTIONAR, COMPRAS_CONSULTAR | no | no | 50003 | 1089 |
| `usp_CodigoProducto_Asociar` | `@id_producto INT, @tipo NVARCHAR(20), @codigo NVARCHAR(60), @presentacion NVARCHAR(100) = NULL, @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 1104 |
| `usp_CodigoProducto_Reemplazar` | `@id_codigo INT, @nuevo_codigo NVARCHAR(60), @id_usuario INT` | PRODUCTOS_GESTIONAR | no | sí | 50001, 50003 | 1114 |
| `usp_Producto_GenerarQRInterno` | `@id_producto INT, @id_usuario INT` | PRODUCTOS_GESTIONAR | no | no | 50001, 50003 | 1129 |


## Proveedores y clientes (`proveedores-clientes`)

**Tablas**

- `Proveedor` (id_proveedor, nombre, nit, estado)
- `Cliente` (id_cliente, nombre, documento, limite_credito, estado)

**Procedimientos (10)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Proveedor_Registrar` | `@nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT, @contacto NVARCHAR(100) = NULL, @telefono NVARCHAR(30) = NULL, @correo NVARCHAR(100) = NULL, @direccion NVARCHAR(200) = NULL, @dias_credito INT = NULL` | PROVEEDORES_GESTIONAR | sí | sí | 50001, 50003 | 1142 |
| `usp_Proveedor_Modificar` | `@id_proveedor INT, @nombre NVARCHAR(120), @nit NVARCHAR(20), @id_usuario INT, @contacto NVARCHAR(100) = NULL, @telefono NVARCHAR(30) = NULL, @correo NVARCHAR(100) = NULL, @direccion NVARCHAR(200) = NULL, @dias_credito INT = NULL` | PROVEEDORES_GESTIONAR | sí | sí | 50001, 50003 | 1151 |
| `usp_Proveedor_Deshabilitar` | `@id_proveedor INT, @id_usuario INT` | PROVEEDORES_GESTIONAR | no | no | 50001, 50003 | 1160 |
| `usp_Proveedor_Habilitar` | `@id_proveedor INT, @id_usuario INT` | PROVEEDORES_GESTIONAR | sí | sí | 50001, 50003 | — |
| `usp_Proveedor_Listar` | `@solo_habilitados BIT = 1, @id_usuario_consulta INT, @texto NVARCHAR(120) = NULL, @pagina INT = 1, @tamano INT = 20` | COMPRAS_CONSULTAR, PROVEEDORES_GESTIONAR | no | no | 50001, 50003 | 1168 |
| `usp_Proveedor_ConsultarSaldo` | `@id_proveedor INT, @id_usuario_consulta INT` | COMPRAS_CONSULTAR, PROVEEDORES_GESTIONAR | no | no | 50003 | 1172 |
| `usp_Cliente_Registrar` | `@nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2) = 0, @id_usuario INT` | CLIENTES_GESTIONAR | no | no | 50001, 50003 | 1184 |
| `usp_Cliente_Modificar` | `@id_cliente INT, @nombre NVARCHAR(120), @documento NVARCHAR(20), @limite_credito DECIMAL(12,2), @id_usuario INT` | CLIENTES_GESTIONAR | no | no | 50001, 50003 | 1194 |
| `usp_Cliente_Deshabilitar` | `@id_cliente INT, @id_usuario INT` | CLIENTES_GESTIONAR | no | no | 50001, 50003 | 1204 |
| `usp_Cliente_Listar` | `@solo_habilitados BIT = 1, @texto NVARCHAR(120) = NULL, @id_usuario_consulta INT` | CLIENTES_GESTIONAR, VENTAS_REGISTRAR | no | no | 50003 | 1212 |
| `usp_Cliente_ConsultarSaldo` | `@id_cliente INT, @id_usuario_consulta INT` | CLIENTES_GESTIONAR, VENTAS_REGISTRAR | no | no | 50003 | 1220 |


## Compras y gastos (`compras`)

**Tablas**

- `Compra` (id_compra, fecha, documento_ref, condicion_pago, total, saldo_por_pagar, estado, id_proveedor, id_usuario)
- `DetalleCompra` (id_detalle, id_compra, id_producto, cantidad, costo_unitario, destino, costo_ajustado)
- `CostoAdicional` (id_costo, id_compra, tipo, importe, fecha, cobrado_por, id_proveedor, saldo_por_pagar, id_medio, id_movimiento_caja, respaldo)
- `DistribucionCosto` (id_distribucion, id_costo, id_detalle_compra, criterio, monto_asignado)
- `Recepcion` (id_recepcion, id_compra, fecha, estado, id_usuario)
- `DetalleRecepcion` (id_detalle, id_recepcion, id_detalle_compra, cant_recibida, cant_danada, numero_lote, fecha_vencimiento)
- `PagoProveedor` (id_pago, id_compra, id_costo, monto, fecha, referencia, id_medio, id_movimiento_caja)
- `DevolucionProveedor` (id_devolucion, id_compra, fecha, motivo, compensacion)
- `Gasto` (id_gasto, tipo, clasificacion, importe, fecha, respaldo, id_proveedor, id_medio, id_usuario, id_movimiento_caja)

**Procedimientos (12)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Compra_Registrar` | `@id_proveedor INT, @fecha DATE, @documento_ref NVARCHAR(50), @condicion_pago NVARCHAR(10), @detalle NVARCHAR(MAX), @id_usuario INT, @id_medio_pago INT = NULL, @referencia_pago NVARCHAR(60) = NULL, @id_sesion INT = NULL` | COMPRAS_REGISTRAR, COMPRAS_PAGAR | sí | sí | 50001, 50003 | 1316 |
| `usp_DetalleCompra_ClasificarDestino` | `@id_detalle INT, @destino NVARCHAR(12), @id_usuario INT` | COMPRAS_REGISTRAR | no | no | 50001, 50003 | 1368 |
| `usp_CostoAdicional_Registrar` | `@id_compra INT, @tipo NVARCHAR(50), @importe DECIMAL(14,2), @fecha DATE, @id_usuario INT, @cobrado_por NVARCHAR(10) = N'Proveedor', @id_proveedor INT = NULL, @id_medio INT = NULL, @id_sesion INT = NULL, @respaldo NVARCHAR(100) = NULL` | COMPRAS_REGISTRAR, COMPRAS_PAGAR, GASTOS_REGISTRAR | sí | sí | 50001, 50003 | 1385 |
| `usp_PagoCostoAdicional_Registrar` | `@id_costo INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT` | COMPRAS_PAGAR | sí | sí | 50001, 50003 | 1441 |
| `usp_DistribucionCosto_Calcular` | `@id_costo INT, @criterio NVARCHAR(10), @id_usuario INT` | COMPRAS_REGISTRAR | no | sí | 50001, 50003 | 1472 |
| `usp_Recepcion_Registrar` | `@id_compra INT, @fecha DATE, @detalle NVARCHAR(MAX), @id_usuario INT` | RECEPCION_REGISTRAR | no | sí | 50001, 50003 | 1505 |
| `usp_Recepcion_Confirmar` | `@id_recepcion INT, @id_usuario INT` | RECEPCION_REGISTRAR | sí | sí | 50001, 50002, 50003 | 1543 |
| `usp_PagoProveedor_Registrar` | `@id_compra INT, @monto DECIMAL(14,2), @fecha DATE, @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT` | COMPRAS_PAGAR | sí | sí | 50001, 50003 | 1596 |
| `usp_DevolucionProveedor_Registrar` | `@id_compra INT, @fecha DATE, @motivo NVARCHAR(200), @compensacion NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT` | COMPRAS_REGISTRAR | sí | sí | 50001, 50003 | 1627 |
| `usp_Compra_Consultar` | `@id_proveedor INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @estado NVARCHAR(20) = NULL, @id_usuario_consulta INT` | COMPRAS_CONSULTAR | no | no | 50003 | 1666 |
| `usp_Compra_ObtenerDetalle` | `@id_compra INT, @id_usuario_consulta INT` | COMPRAS_CONSULTAR | no | no | 50003 | 1677 |
| `usp_Gasto_Registrar` | `@tipo NVARCHAR(15), @clasificacion NVARCHAR(80), @importe DECIMAL(14,2), @fecha DATE, @respaldo NVARCHAR(100), @id_proveedor INT = NULL, @id_medio INT, @id_sesion INT = NULL, @id_usuario INT` | GASTOS_REGISTRAR | sí | sí | 50001, 50003 | 1689 |


## Inventario / lotes / vencimientos (`inventario`)

**Tablas**

- `Lote` (id_lote, id_producto, numero_lote, fecha_ingreso, fecha_vencimiento, cantidad, cantidad_reservada, estado, id_detalle_recepcion)
- `MovimientoInventario` (id_movimiento, id_lote, tipo, cantidad, fecha, motivo, tipo_origen, id_origen, aprobado_por, id_usuario)
- `DetalleDevProveedor` (id_detalle, id_devolucion, id_lote, cantidad)

**Procedimientos (9)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Inventario_ConsultarExistencias` | `@id_producto INT = NULL, @id_categoria INT = NULL, @solo_bajo_stock BIT = 0, @id_usuario_consulta INT` | INVENTARIO_CONSULTAR | no | no | 50003 | 1721 |
| `usp_Lote_Listar` | `@id_producto INT, @incluir_agotados BIT = 0, @id_usuario_consulta INT` | INVENTARIO_CONSULTAR | no | no | 50003 | 1737 |
| `usp_Lote_Bloquear` | `@id_lote INT, @motivo NVARCHAR(200), @id_usuario INT` | INVENTARIO_AJUSTAR | sí | no | 50001, 50003 | 1746 |
| `usp_Lote_Desbloquear` | `@id_lote INT, @id_usuario INT, @motivo NVARCHAR(200) = NULL` | INVENTARIO_AJUSTE_APROBAR | sí | sí | 50001, 50003 | 1756 |
| `usp_Lote_CorregirVencimiento` | `@id_lote INT, @nueva_fecha DATE, @motivo NVARCHAR(200), @id_usuario INT` | INVENTARIO_AJUSTE_APROBAR | sí | sí | 50001, 50003 | 1766 |
| `usp_Lote_MarcarVencidos` | `—` | — | no | no | — | 1786 |
| `usp_MovimientoInventario_Consultar` | `@id_producto INT = NULL, @id_lote INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT` | INVENTARIO_CONSULTAR | no | no | 50003 | 1794 |
| `usp_Inventario_Ajustar` | `@id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200), @id_usuario INT, @id_aprobador INT` | INVENTARIO_AJUSTAR, INVENTARIO_AJUSTE_APROBAR | sí | sí | 50001, 50003 | 1806 |
| `usp_Inventario_AlertasVencimiento` | `@dias INT = NULL, @id_usuario_consulta INT` | INVENTARIO_CONSULTAR, REPORTES_VER | no | no | 50003 | 1821 |


## Ventas y crédito (`ventas`)

**Tablas**

- `Venta` (id_venta, fecha, total, descuento_total, estado, motivo_anulacion, condicion, id_usuario, id_sesion, id_cliente)
- `DetalleVenta` (id_detalle, id_venta, id_producto, id_lote, cantidad, precio_original, descuento_promo, descuento_manual, id_promocion)
- `Cobro` (id_cobro, id_venta, id_medio, id_sesion, monto, fecha, referencia, posterior)
- `CuentaPorCobrar` (id_cuenta, id_cliente, id_venta, monto_original, saldo, vencimiento, estado)
- `DevolucionVenta` (id_devolucion, id_venta, fecha, motivo, tipo_efecto, id_usuario)
- `DetalleDevVenta` (id_detalle, id_devolucion, id_detalle_venta, cantidad, estado_producto)

**Procedimientos (13)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Venta_Registrar` | `@id_usuario INT, @id_sesion INT, @id_cliente INT = NULL, @detalle NVARCHAR(MAX), @id_autoriza_descuento INT = NULL` | VENTAS_REGISTRAR | no | sí | 50001, 50002, 50003 | 1862 |
| `usp_Cobro_Registrar` | `@id_venta INT, @id_medio INT, @monto DECIMAL(14,2), @referencia NVARCHAR(60) = NULL, @id_usuario INT` | VENTAS_REGISTRAR | no | sí | 50001, 50003 | 1947 |
| `usp_Venta_Confirmar` | `@id_venta INT, @id_usuario INT, @a_credito BIT = 0, @dias_credito INT = NULL` | VENTAS_REGISTRAR, VENTAS_ANULAR, CREDITO_GESTIONAR | sí | sí | 50001, 50002, 50003, 50004 | 1972 |
| `usp_Venta_CancelarPendiente` | `@id_venta INT, @id_usuario INT` | VENTAS_REGISTRAR, VENTAS_ANULAR | sí | sí | 50001, 50003 | 2019 |
| `usp_Cobro_Revertir` | `@id_cobro INT, @motivo NVARCHAR(200), @id_usuario INT` | VENTAS_REGISTRAR, VENTAS_ANULAR | sí | sí | 50001, 50003 | 2041 |
| `usp_Venta_LiberarReservasVencidas` | `@devolver BIT = 1` | — | sí | sí | — | 2064 |
| `usp_Venta_ObtenerComprobante` | `@id_venta INT, @id_usuario_consulta INT` | VENTAS_CONSULTAR, VENTAS_REGISTRAR | no | no | 50003 | 2084 |
| `usp_Venta_Consultar` | `@desde DATE = NULL, @hasta DATE = NULL, @id_usuario INT = NULL, @id_cliente INT = NULL, @estado NVARCHAR(12) = NULL, @id_usuario_consulta INT` | VENTAS_CONSULTAR | no | no | 50003 | 2096 |
| `usp_Venta_Anular` | `@id_venta INT, @motivo NVARCHAR(200), @id_usuario INT, @id_autoriza INT` | VENTAS_REGISTRAR, VENTAS_ANULAR | sí | sí | 50001, 50003 | 2109 |
| `usp_DevolucionVenta_Registrar` | `@id_venta INT, @motivo NVARCHAR(200), @tipo_efecto NVARCHAR(15), @detalle NVARCHAR(MAX), @id_usuario INT, @id_sesion INT = NULL` | VENTAS_DEVOLVER | sí | sí | 50001, 50003 | 2142 |
| `usp_CuentaPorCobrar_RegistrarCobro` | `@id_cuenta INT, @monto DECIMAL(14,2), @id_medio INT, @referencia NVARCHAR(60) = NULL, @id_sesion INT = NULL, @id_usuario INT` | CREDITO_GESTIONAR | sí | sí | 50001, 50003 | 2196 |
| `usp_CuentaPorCobrar_Listar` | `@id_cliente INT = NULL, @solo_pendientes BIT = 1, @id_usuario_consulta INT` | CREDITO_GESTIONAR, CONTABILIDAD_CONSULTAR | no | no | 50003 | 2221 |
| `usp_CuentaPorCobrar_ActualizarVencidas` | `—` | — | no | no | — | 2231 |


## Promociones y descuentos (`promociones`)

Función auxiliar: `fn_PromocionVigente(@id_producto INT, @precio DECIMAL(12,2))` — devuelve la promoción y el descuento unitario vigentes. La usa `usp_Venta_Registrar`.

**Tablas**

- `Campana` (id_campana, nombre, tipo, fecha_inicio, fecha_fin, estado)
- `Promocion` (id_promocion, id_campana, nombre, tipo_descuento, valor, estado)
- `ProductoPromocion` (id, id_promocion, id_producto, excluido)

**Procedimientos (12)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Campana_Registrar` | `@nombre NVARCHAR(100), @tipo NVARCHAR(40), @fecha_inicio DATE, @fecha_fin DATE, @id_usuario INT` | PROMOCIONES_GESTIONAR | no | no | 50001, 50003 | 2241 |
| `usp_Campana_Activar` | `@id_campana INT, @id_usuario INT` | PROMOCIONES_GESTIONAR | sí | no | 50001, 50003 | 2250 |
| `usp_Campana_Finalizar` | `@id_campana INT, @desactivar BIT = 0, @motivo NVARCHAR(200) = NULL, @id_usuario INT` | PROMOCIONES_GESTIONAR | sí | no | 50001, 50003 | 2264 |
| `usp_Promocion_Registrar` | `@id_campana INT, @nombre NVARCHAR(100), @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT` | PROMOCIONES_GESTIONAR | no | no | 50001, 50003 | 2274 |
| `usp_Promocion_Modificar` | `@id_promocion INT, @nombre NVARCHAR(100), @id_usuario INT` | PROMOCIONES_GESTIONAR | no | no | 50001, 50003 | 2286 |
| `usp_Promocion_ConfigurarDescuento` | `@id_promocion INT, @tipo_descuento NVARCHAR(12), @valor DECIMAL(12,2), @id_usuario INT, @id_producto_ejemplo INT = NULL` | PROMOCIONES_GESTIONAR | no | no | 50001, 50003 | 2295 |
| `usp_Promocion_AsignarProductos` | `@id_promocion INT, @productos NVARCHAR(MAX), @id_usuario INT` | PROMOCIONES_GESTIONAR | no | sí | 50001, 50003 | 2311 |
| `usp_Promocion_Desactivar` | `@id_promocion INT, @motivo NVARCHAR(200), @id_usuario INT` | PROMOCIONES_GESTIONAR | sí | no | 50001, 50003 | 2327 |
| `usp_Promocion_ActualizarVigencia` | `—` | — | no | no | — | 2338 |
| `usp_Promocion_Listar` | `@id_campana INT = NULL, @solo_vigentes BIT = 0, @id_usuario_consulta INT` | PRODUCTOS_CONSULTAR, PROMOCIONES_GESTIONAR | no | no | 50003 | 2352 |
| `usp_Promocion_Historial` | `@desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT` | PROMOCIONES_GESTIONAR | no | no | 50003 | 2366 |
| `usp_Promocion_ReporteDescuentos` | `@desde DATE, @hasta DATE, @id_promocion INT = NULL, @id_usuario_consulta INT` | REPORTES_VER | no | no | 50003 | 2377 |


## Caja y tesorería (`caja`)

Función auxiliar: `fn_SaldoEsperadoCaja(@id_sesion INT)` — saldo que debería haber en una sesión de caja.

**Tablas**

- `CuentaBancaria` (id_cuenta, banco, numero, moneda, estado, id_cuenta_contable)
- `MedioPago` (id_medio, nombre, tipo, exige_referencia, estado, id_cuenta_contable, id_cuenta_bancaria)
- `Caja` (id_caja, nombre, estado)
- `SesionCaja` (id_sesion, id_caja, id_usuario, apertura, cierre, saldo_inicial, saldo_final, diferencia, estado)
- `MovimientoCaja` (id_movimiento, id_sesion, tipo, monto, concepto, fecha)

**Procedimientos (11)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Caja_Registrar` | `@nombre NVARCHAR(50), @id_usuario INT` | PARAMETROS_GESTIONAR | no | no | 50001, 50003 | 2410 |
| `usp_SesionCaja_Abrir` | `@id_caja INT, @saldo_inicial DECIMAL(14,2), @id_usuario INT` | CAJA_OPERAR | sí | no | 50001, 50003 | 2420 |
| `usp_MovimientoCaja_Registrar` | `@id_sesion INT, @tipo NVARCHAR(10), @monto DECIMAL(14,2), @concepto NVARCHAR(200), @id_usuario INT` | CAJA_OPERAR | no | no | 50001, 50003 | 2435 |
| `usp_SesionCaja_Cerrar` | `@id_sesion INT, @saldo_contado DECIMAL(14,2), @explicacion NVARCHAR(200) = NULL, @id_usuario INT` | CAJA_OPERAR | sí | sí | 50001, 50003 | 2449 |
| `usp_SesionCaja_Consultar` | `@id_caja INT = NULL, @id_usuario INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @id_usuario_consulta INT` | CAJA_CONSULTAR, CAJA_OPERAR | no | no | 50003 | 2468 |
| `usp_MovimientoCaja_Consultar` | `@id_sesion INT, @id_usuario_consulta INT` | CAJA_CONSULTAR, CAJA_OPERAR | no | no | 50003 | 2486 |
| `usp_CuentaBancaria_Registrar` | `@banco NVARCHAR(80), @numero NVARCHAR(30), @moneda NVARCHAR(3), @id_cuenta_contable INT, @id_usuario INT` | MEDIOS_PAGO_GESTIONAR | no | no | 50001, 50003 | 2500 |
| `usp_CuentaBancaria_Listar` | `@id_usuario_consulta INT` | MEDIOS_PAGO_GESTIONAR, CONTABILIDAD_CONSULTAR | no | no | 50003 | 2511 |
| `usp_MedioPago_Registrar` | `@nombre NVARCHAR(50), @tipo NVARCHAR(12), @exige_referencia BIT, @id_cuenta_contable INT, @id_cuenta_bancaria INT = NULL, @id_usuario INT` | MEDIOS_PAGO_GESTIONAR | no | no | 50001, 50003 | 2514 |
| `usp_MedioPago_Habilitar` | `@id_medio INT, @habilitar BIT, @id_usuario INT` | MEDIOS_PAGO_GESTIONAR | no | no | 50001, 50003 | 2527 |
| `usp_MedioPago_Listar` | `@solo_habilitados BIT = 1, @id_usuario_consulta INT` | CAJA_OPERAR, MEDIOS_PAGO_GESTIONAR | no | no | 50003 | 2535 |


## Contabilidad (`contabilidad`)

Vista: `vw_OperacionesSinAsiento` — operaciones confirmadas que todavía no tienen asiento (las reintenta `usp_Asiento_GenerarPendientes`).

**Tablas**

- `CuentaContable` (id_cuenta, codigo, nombre, tipo, naturaleza, estado)
- `ModeloContable` (id_modelo, tipo_operacion, version, estado)
- `DetalleModeloContable` (id_detalle, id_modelo, id_cuenta, lado, base)
- `PeriodoContable` (id_periodo, mes, anio, estado)
- `Asiento` (id_asiento, fecha, total_debe, total_haber, tipo_origen, id_origen, estado, glosa, id_periodo, id_modelo, id_asiento_revierte)
- `DetalleAsiento` (id_detalle, id_asiento, id_cuenta, debe, haber)
- `ActivoFijo` (id_activo, descripcion, costo, fecha_adquisicion, vida_util, metodo_depreciacion, estado, depreciacion_acumulada, id_detalle_compra)

**Procedimientos (24)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_CuentaContable_Registrar` | `@codigo NVARCHAR(20), @nombre NVARCHAR(100), @tipo NVARCHAR(12), @naturaleza NVARCHAR(10), @id_usuario INT` | CONTABILIDAD_GESTIONAR | no | no | 50001, 50003 | 2542 |
| `usp_CuentaContable_Bloquear` | `@id_cuenta INT, @id_usuario INT` | CONTABILIDAD_GESTIONAR | no | no | 50001, 50003 | 2552 |
| `usp_CuentaContable_Listar` | `@solo_activas BIT = 1, @id_usuario_consulta INT` | CONTABILIDAD_CONSULTAR, MEDIOS_PAGO_GESTIONAR | no | no | 50003 | 2562 |
| `usp_ModeloContable_Configurar` | `@tipo_operacion NVARCHAR(20), @lineas NVARCHAR(MAX), @id_usuario INT` | CONTABILIDAD_GESTIONAR | sí | sí | 50001, 50003 | 2568 |
| `usp_ModeloContable_Activar` | `@id_modelo INT, @id_usuario INT` | CONTABILIDAD_GESTIONAR | sí | sí | 50001, 50003 | 2598 |
| `usp_ModeloContable_Listar` | `@tipo_operacion NVARCHAR(20) = NULL, @id_usuario_consulta INT` | CONTABILIDAD_CONSULTAR | no | no | 50003 | 2611 |
| `usp_PeriodoContable_Cerrar` | `@anio SMALLINT, @mes TINYINT, @id_usuario INT` | PERIODOS_GESTIONAR | sí | no | 50001, 50003 | 2637 |
| `usp_PeriodoContable_Reabrir` | `@anio SMALLINT, @mes TINYINT, @motivo NVARCHAR(200), @id_usuario INT` | PERIODOS_GESTIONAR | sí | no | 50001, 50003 | 2648 |
| `usp_PeriodoContable_Listar` | `@anio SMALLINT = NULL, @id_usuario_consulta INT` | CONTABILIDAD_CONSULTAR | no | no | 50003 | 2658 |
| `usp_Asiento_Construir` | `@tipo_operacion NVARCHAR(20), @id_origen INT, @fecha DATE, @glosa NVARCHAR(200), @id_usuario INT, @devolver BIT = 1` | — | sí | sí | 50001, 50005 | 2665 |
| `usp_Asiento_GenerarInterno` | `@tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1` | — | no | no | 50001 | 2707 |
| `usp_Asiento_Generar` | `@tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT, @devolver BIT = 1` | CONTABILIDAD_GESTIONAR | no | no | 50003 | 2780 |
| `usp_Asiento_ContabilizarAuto` | `@tipo_origen NVARCHAR(20), @id_origen INT, @id_usuario INT` | — | sí | no | — | 2790 |
| `usp_Asiento_GenerarPendientes` | `@id_usuario INT` | CONTABILIDAD_GESTIONAR | no | no | 50003 | 2806 |
| `usp_Asiento_Consultar` | `@id_asiento INT = NULL, @desde DATE = NULL, @hasta DATE = NULL, @tipo_origen NVARCHAR(20) = NULL, @id_cuenta INT = NULL, @id_usuario_consulta INT` | CONTABILIDAD_CONSULTAR | no | no | 50003 | 2832 |
| `usp_Asiento_Revertir` | `@id_asiento INT, @motivo NVARCHAR(200), @id_usuario INT` | CONTABILIDAD_GESTIONAR, VENTAS_ANULAR | sí | sí | 50001, 50003, 50005 | 2847 |
| `usp_Asiento_RegistrarAjuste` | `@fecha DATE, @glosa NVARCHAR(200), @lineas NVARCHAR(MAX), @id_usuario INT` | CONTABILIDAD_GESTIONAR | sí | sí | 50001, 50003, 50005 | 2872 |
| `usp_ActivoFijo_Registrar` | `@descripcion NVARCHAR(150), @costo DECIMAL(14,2), @fecha_adquisicion DATE, @vida_util_meses INT, @id_detalle_compra INT = NULL, @id_usuario INT` | ACTIVOS_GESTIONAR | sí | no | 50001, 50003 | 2900 |
| `usp_ActivoFijo_CalcularDepreciacion` | `@anio SMALLINT, @mes TINYINT, @id_usuario INT` | ACTIVOS_GESTIONAR | no | sí | 50001, 50003 | 2915 |
| `usp_ActivoFijo_DarDeBaja` | `@id_activo INT, @motivo NVARCHAR(200), @id_usuario INT` | ACTIVOS_GESTIONAR | sí | no | 50001, 50003 | 2935 |
| `usp_ActivoFijo_Listar` | `@solo_en_uso BIT = 1, @id_usuario_consulta INT` | ACTIVOS_GESTIONAR, CONTABILIDAD_CONSULTAR | no | no | 50003 | 2945 |
| `usp_Reporte_LibroDiario` | `@desde DATE, @hasta DATE, @id_usuario INT` | CONTABILIDAD_CONSULTAR | no | no | 50003 | 2954 |
| `usp_Reporte_Mayor` | `@id_cuenta INT, @desde DATE, @hasta DATE, @id_usuario INT` | CONTABILIDAD_CONSULTAR | no | no | 50001, 50003 | 2963 |
| `usp_Reporte_BalanceComprobacion` | `@desde DATE, @hasta DATE, @id_usuario INT, @acumulado BIT = 0, @incluir_sin_movimiento BIT = 0` | CONTABILIDAD_CONSULTAR | no | no | 50003 | 2975 |

`usp_Reporte_Mayor` devuelve primero una fila «Saldo anterior» (`fecha = @desde`, `id_asiento`, `debe` y `haber` en `NULL`) cuando la cuenta tiene saldo previo distinto de 0; el saldo acumulado de los movimientos del rango parte de ese valor y respeta la naturaleza de la cuenta. Un solo resultset: `fecha`, `id_asiento`, `glosa`, `debe`, `haber`, `saldo`.


## Reportes operativos (`reportes`)

**Procedimientos (12)**

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Reporte_Ventas` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | 2989 |
| `usp_Reporte_Compras` | `@desde DATE, @hasta DATE, @id_usuario INT, @fecha_base NVARCHAR(10) = N'Factura', @estado NVARCHAR(20) = NULL` | REPORTES_VER | no | no | 50001, 50003 | 3004 |
| `usp_Reporte_Inventario` | `@dias_vencimiento INT = NULL, @id_usuario INT` | REPORTES_VER | no | no | 50003 | 3016 |
| `usp_Reporte_AntiguedadCobrar` | `@id_usuario INT, @fecha_corte DATE = NULL` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_UtilidadProducto` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_VentasCliente` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_GastosPeriodo` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_CierresCaja` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_VentasCategoria` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_VentasVendedor` | `@desde DATE, @hasta DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |
| `usp_Reporte_UltimosMovimientos` | `@id_usuario INT, @desde DATE = NULL, @hasta DATE = NULL` | REPORTES_VER | no | no | 50001, 50003 | — |
| `usp_Reporte_ComparativoVentas` | `@desde1 DATE, @hasta1 DATE, @desde2 DATE, @hasta2 DATE, @id_usuario INT` | REPORTES_VER | no | no | 50003 | — |

### Contrato de resultsets

Cada procedimiento devuelve varios resultsets independientes, **en este orden**. El backend no los mezcla ni descarta; los entrega con los nombres indicados. Un resultset sin filas es un array vacío.

#### `usp_Reporte_Ventas` → `{ porDia, porProducto, porMedioPago }`

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `porDia` | `dia`, `ventas`, `total`, `descuentos`, `devoluciones`, `total_neto` |
| 2 | `porProducto` | `producto`, `marca`, `presentacion`, `unidades`, `importe`, `devueltas`, `importe_neto` |
| 3 | `porMedioPago` | `medio_pago`, `tipo_cobro`, `cobros`, `importe` |

#### `usp_Reporte_Compras` → `{ porProveedor, porProducto }`

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `porProveedor` | `proveedor`, `compras`, `total_comprado`, `saldo_por_pagar`, `devoluciones`, `unidades_devueltas`, `dev_reembolso`, `dev_nota_credito`, `dev_reposicion`, `valor_reembolso`, `total_neto` |
| 2 | `porProducto` | `producto`, `marca`, `presentacion`, `unidades`, `costo_factura`, `costo_ajustado`, `devueltas` |

Filtros de `usp_Reporte_Compras`: `@fecha_base = N'Factura'` usa `Compra.fecha`; `@fecha_base = N'Recepcion'` usa la última `Recepcion.fecha` confirmada. `@estado = NULL` incluye todos los estados menos `Anulada`; un valor filtra exactamente ese estado, incluso `Anulada`. Valores de `@estado`: `Registrada`, `Recibida parcial`, `Recibida`, `Anulada`.

Devoluciones a proveedor: `unidades_devueltas`, `devueltas` incluyen unidades físicas por compensación. `valor_reembolso` suma `cantidad * COALESCE(costo_ajustado, costo_unitario)` solo con `compensacion='Reembolso'`. `total_neto = total_comprado - valor_reembolso`. **No se resta `saldo_por_pagar`, `NotaCredito` ni `Reposicion`.** `saldo_por_pagar` refleja lo que `usp_DevolucionProveedor_Registrar` haya ajustado.

#### `usp_Reporte_Inventario` → `{ valorizado, vencimientos }`

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `valorizado` | `producto`, `marca`, `presentacion`, `unidades`, `valor_al_costo`, `unidades_reservadas`, `unidades_disponibles`, `unidades_vencidas`, `unidades_bloqueadas`, `valor_vencido`, `valor_bloqueado` |
| 2 | `vencimientos` | `id_producto`, `nombre`, `presentacion`, `id_lote`, `numero_lote`, `fecha_vencimiento`, `cantidad`, `dias_restantes`, `situacion` |

`usp_Reporte_Inventario` obtiene `vencimientos` ejecutando `usp_Inventario_AlertasVencimiento`. `@dias_vencimiento` se pasa a ese procedimiento; `NULL` usa `DIAS_ALERTA_VENCIMIENTO`.

#### `usp_Reporte_AntiguedadCobrar` → `data`

Un solo resultset. `@fecha_corte = NULL` usa hoy. Lee `CuentaPorCobrar` con `saldo > 0` y estado distinto de `Pagada`, agrupado por cliente.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `id_cliente`, `cliente`, `documentos`, `corriente`, `d1_30`, `d31_60`, `d61_90`, `d91_mas`, `vencido`, `total`, `vencimiento_mas_antiguo` |

`corriente`: vencimiento `>=` corte. Los tramos vencidos son `d1_30` (1–30), `d31_60` (31–60), `d61_90` (61–90) y `d91_mas` (91+). `vencido = d1_30 + d31_60 + d61_90 + d91_mas`; `total = corriente + vencido`. `d1_30`, `d31_60`, `d61_90`, `d91_mas`, `corriente`, `vencido`, `total` contienen montos. `vencimiento_mas_antiguo` es el vencimiento más antiguo del cliente.

#### `usp_Reporte_UtilidadProducto` → `data`

Un solo resultset. Ventas `Confirmada`, rango `@desde` inclusivo hasta el día `@hasta`; agrupa por `id_producto`, `nombre`, `marca`, `presentacion`. `id_producto` se usa para agrupar, no se devuelve.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `producto`, `marca`, `presentacion`, `unidades`, `importe`, `costo`, `utilidad`, `margen_pct`, `lineas_sin_costo` |

`importe = SUM(DetalleVenta.subtotal)`. `costo = SUM(cantidad * COALESCE(DetalleVenta.costo_unitario, Producto.precio_costo))`. `utilidad = importe - costo`. `margen_pct = utilidad * 100 / importe`, `NULL` si `importe=0`. `lineas_sin_costo`: líneas donde `DetalleVenta.costo_unitario IS NULL`; en ellas se usa `Producto.precio_costo`. `ORDER BY utilidad DESC`. Devoluciones de venta no incluidas.

#### `usp_Reporte_VentasCliente` → `data`

Un solo resultset. Ventas `Confirmada`, `@desde` inclusivo, `@hasta` inclusivo; `LEFT JOIN Cliente`. `(sin cliente)` cuando `Venta.id_cliente IS NULL`. Agrupa por `id_cliente`, `Cliente.nombre`, `Cliente.documento`; `id_cliente` no se devuelve. `ORDER BY total DESC`.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `cliente`, `documento`, `ventas`, `total`, `descuentos`, `contado`, `credito`, `ticket_promedio`, `ultima_venta` |

`total = SUM(Venta.total)`. `descuentos = SUM(Venta.descuento_total)`. `contado`, `credito`, `ticket_promedio`, `ultima_venta`. `contado = SUM(total) WHERE condicion='Contado'`; `credito = SUM(total) WHERE condicion='Credito'`. `ticket_promedio = total / ventas`. `total` en moneda. Ventas `Anulada`, `Pendiente` no se incluyen.

#### `usp_Reporte_GastosPeriodo` → `data`

Un solo resultset. `Gasto.fecha BETWEEN @desde AND @hasta`; agrupa `clasificacion`, `tipo`. `ORDER BY total DESC`.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `clasificacion`, `tipo`, `gastos`, `total` |

`gastos = COUNT(*)`. `total = SUM(Gasto.importe)`. Tipos `Operativo`, `CompraInterna`. No agrega por proveedor ni medio; no resta reembolsos; no incluye `CostoAdicional`; no devuelve fila `TOTAL`.

#### `usp_Reporte_CierresCaja` → `data`

Un solo resultset. Filtra `SesionCaja.apertura` por rango inclusivo; `@hasta` incluye todo el día. Incluye `Abierta` y `Cerrada`. `ORDER BY apertura DESC`.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `id_sesion`, `caja`, `usuario`, `apertura`, `cierre`, `estado`, `saldo_inicial`, `saldo_final`, `diferencia` |

`cierre`, `saldo_final`, `diferencia` son `NULL` en sesiones abiertas. `diferencia` es la registrada al cerrar, no se recalcula. `saldo_inicial`, `saldo_final`, `diferencia`. No expone `id_caja`, `id_usuario`.

#### `usp_Reporte_VentasCategoria` → `data`

Un solo resultset. Ventas `Confirmada`, `@desde`,`@hasta`, rango inclusivo. `ORDER BY importe DESC`. `id_categoria` se usa para agrupar, no se devuelve.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `categoria`, `productos`, `unidades`, `importe`, `participacion_pct` |

`productos = COUNT(DISTINCT id_producto)`. `unidades = SUM(cantidad)`. `importe = SUM(subtotal)`. `participacion_pct = importe * 100.0 / NULLIF(SUM(importe) OVER (),0)`. Categorías sin ventas no aparecen. Ventas `Anulada`, `Pendiente` no se incluyen.

#### `usp_Reporte_VentasVendedor` → `data`

Un solo resultset. Ventas `Confirmada`, `@desde`,`@hasta`, rango inclusivo. `ORDER BY total DESC`. `id_usuario` se usa para agrupar, no se devuelve.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `vendedor`, `usuario_login`, `ventas`, `clientes`, `total`, `descuentos`, `contado`, `credito`, `ticket_promedio`, `ultima_venta` |

`vendedor`, `usuario`. `ventas=COUNT(*)`. `clientes=COUNT(DISTINCT id_cliente)`. `total`, `descuentos`, `contado`, `credito`, `ticket_promedio`, `ultima_venta`. `contado=SUM(total WHERE condicion='Contado')`; `credito=SUM(total WHERE condicion='Credito')`. `ticket_promedio=total / ventas`. Ventas `Anulada`, `Pendiente` no se incluyen.

#### `usp_Reporte_UltimosMovimientos` → `{ ultimoPorModulo, recientes }`

Sin fechas recorre todo el historial; con `@desde`/`@hasta` usa un rango inclusivo (`@hasta` incluye el día completo). `@desde > @hasta` produce `50001` «La fecha inicial no puede ser posterior a la fecha final.». Un resultset sin filas es un array vacío.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `ultimoPorModulo` | `modulo`, `tipo`, `id_registro`, `fecha`, `referencia`, `monto`, `estado`, `usuario` |
| 2 | `recientes` | `modulo`, `tipo`, `referencia`, `fecha`, `monto`, `estado`, `usuario` |

El primer resultset trae el último movimiento de cada tipo: `Ventas` (Venta), `Compras` (Compra), `Compras y gastos` (Recepción y Gasto), `Caja y tesorería` (Turno de caja, Movimiento de caja y Movimiento bancario) e `Inventario` (Movimiento de inventario). El segundo trae hasta 60 movimientos del rango, del más reciente al más antiguo. `monto` puede ser `NULL` (Recepción, Movimiento de inventario). `id_registro` es texto: el id numérico se expone como `NVARCHAR`.

#### `usp_Reporte_ComparativoVentas` → `data`

Un solo resultset. Ventas `Confirmada`; cada rango es inclusivo (`@hasta` incluye el día). Aparecen las categorías con ventas en cualquiera de los dos períodos; `id_categoria` se usa para agrupar y no se devuelve. `ORDER BY importe_2 DESC, categoria`.

| Resultset | Clave del backend | Columnas |
|---|---|---|
| 1 | `data` | `categoria`, `importe_1`, `unidades_1`, `importe_2`, `unidades_2`, `variacion_importe`, `variacion_pct` |

`importe = SUM(subtotal)`, `unidades = SUM(cantidad)`. `variacion_importe = importe_2 - importe_1`. `variacion_pct = variacion_importe * 100.0 / importe_1`, `DECIMAL(9,2)`, `NULL` si `importe_1 = 0`. `importe_1`/`importe_2`/`variacion_importe` son montos. Ventas `Anulada`, `Pendiente` no se incluyen.


## Procedimientos internos / auxiliares

| Procedimiento | Parámetros | Permiso | Hist. | Tran. | Errores | Línea |
|---|---|---|---|---|---|---|
| `usp_Historial_Registrar` | `@id_usuario INT, @modulo NVARCHAR(40), @accion NVARCHAR(100), @referencia NVARCHAR(200) = NULL` | — | sí | no | — | 769 |
| `usp_MovimientoInventario_Registrar` | `@id_lote INT, @tipo NVARCHAR(15), @cantidad INT, @motivo NVARCHAR(200), @tipo_origen NVARCHAR(20) = NULL, @id_origen INT = NULL, @aprobado_por INT = NULL, @id_usuario INT, @desde_reserva BIT = 0` | — | no | no | 50001, 50002, 50003 | 1252 |


## Permisos de SQL Server (script 08, aún no aplicado)

El script `08_seguridad_roles_sql.sql` define dos roles. Una vez aplicado:

**`rol_farmacia_app`** (la cuenta con la que se conecta el backend): `GRANT EXECUTE` sobre todo el esquema `dbo`, `DENY SELECT/INSERT/UPDATE/DELETE` sobre el esquema, y `DENY EXECUTE` sobre estos procedimientos, que **el backend no puede llamar**:

| Procedimiento | Motivo |
|---|---|
| `usp_Historial_Registrar` | interno |
| `usp_MovimientoInventario_Registrar` | interno |
| `usp_Asiento_Construir` | interno |
| `usp_Asiento_GenerarInterno` | interno |
| `usp_Asiento_ContabilizarAuto` | interno |
| `usp_Venta_LiberarReservasVencidas` | interno (lo llama `usp_Venta_Registrar`) |
| `usp_Lote_MarcarVencidos` | proceso programado |
| `usp_CuentaPorCobrar_ActualizarVencidas` | proceso programado |
| `usp_Promocion_ActualizarVigencia` | proceso programado |
| `usp_Respaldo_Generar` | `BACKUP` no se cubre con encadenamiento de propiedad |

**`rol_farmacia_procesos`** (trabajos programados): solo `EXECUTE` sobre `usp_Lote_MarcarVencidos`, `usp_CuentaPorCobrar_ActualizarVencidas`, `usp_Promocion_ActualizarVigencia`, `usp_Venta_LiberarReservasVencidas`, `usp_Asiento_GenerarPendientes` y `usp_Respaldo_Generar`.

`usp_Asiento_GenerarPendientes` **no** está negado a la aplicación (valida `CONTABILIDAD_GESTIONAR`), así que el backend puede ofrecer un botón «Generar asientos pendientes».
