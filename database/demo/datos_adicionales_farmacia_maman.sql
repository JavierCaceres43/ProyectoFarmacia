/*
  FARMACIA MAMAN - Datos adicionales para pruebas
  Archivo: database/demo/datos_adicionales.sql

  Ejecutar DESPUÉS de database/demo/datos_demo.sql.
  Añade productos, proveedores y clientes ficticios adicionales.
  No elimina ni actualiza los datos existentes.
  Usa procedimientos almacenados del proyecto y evita duplicados por nombre/marca,
  NIT o documento.

  IMPORTANTE:
  - Todos los nombres, documentos, teléfonos, correos y precios son ficticios.
  - Los productos se registran con stock inicial cero. Para generar existencias,
    registrar compras y confirmar recepciones desde el módulo correspondiente.
  - Este archivo no crea ventas, compras, lotes ni asientos directamente:
    esos movimientos deben generarse mediante los flujos del sistema.
*/
USE FarmaciaMaman;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @usuario INT = (SELECT TOP (1) id_usuario FROM dbo.Usuario WHERE usuario = N'demo');
IF @usuario IS NULL
    SET @usuario = (SELECT TOP (1) id_usuario FROM dbo.Usuario WHERE usuario = N'admin');

IF @usuario IS NULL
    THROW 51000, 'No existe un usuario administrador/demo. Ejecute primero la instalación y datos demo.', 1;

DECLARE
 @catAnalg INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Analgésicos y antiinflamatorios'),
 @catAntib INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Antibióticos'),
 @catVit INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Vitaminas y suplementos'),
 @catGastro INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Gastrointestinales'),
 @catCuid INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Cuidado personal'),
 @catCur INT = (SELECT id_categoria FROM dbo.Categoria WHERE nombre = N'Material de curación y equipos');

IF @catAnalg IS NULL OR @catAntib IS NULL OR @catVit IS NULL OR @catGastro IS NULL OR @catCuid IS NULL OR @catCur IS NULL
    THROW 51001, 'Faltan categorías requeridas. Ejecute primero datos_demo.sql.', 1;

BEGIN TRY
 BEGIN TRAN;

 /* 1. CATÁLOGO: 24 productos ficticios adicionales */
 DECLARE @productos TABLE
 (nombre NVARCHAR(150), marca NVARCHAR(100), presentacion NVARCHAR(150),
  precio DECIMAL(12,2), minimo INT, categoria INT, controla BIT,
  medicamento BIT, activo NVARCHAR(120), concentracion NVARCHAR(80),
  forma NVARCHAR(80), laboratorio NVARCHAR(120), dispensacion NVARCHAR(30));

 INSERT @productos VALUES
 (N'Ácido acetilsalicílico',N'DemoSalud',N'100 mg x 30 comprimidos',12,15,@catAnalg,1,1,N'Ácido acetilsalicílico',N'100 mg',N'Comprimido',N'Laboratorio Ejemplo',N'OTC'),
 (N'Naproxeno',N'DemoSalud',N'250 mg x 10 comprimidos',16,12,@catAnalg,1,1,N'Naproxeno',N'250 mg',N'Comprimido',N'Laboratorio Ejemplo',N'RecetaSimple'),
 (N'Diclofenaco gel',N'FarmaEjemplo',N'1% tubo 30 g',22,8,@catAnalg,1,1,N'Diclofenaco',N'1%',N'Gel',N'Farma Ejemplo',N'OTC'),
 (N'Ketoprofeno',N'DemoSalud',N'100 mg x 10 cápsulas',19,8,@catAnalg,1,1,N'Ketoprofeno',N'100 mg',N'Cápsula',N'Laboratorio Ejemplo',N'RecetaSimple'),
 (N'Azitromicina',N'FarmaEjemplo',N'500 mg x 3 comprimidos',38,8,@catAntib,1,1,N'Azitromicina',N'500 mg',N'Comprimido',N'Farma Ejemplo',N'RecetaSimple'),
 (N'Cefalexina',N'DemoSalud',N'500 mg x 12 cápsulas',32,8,@catAntib,1,1,N'Cefalexina',N'500 mg',N'Cápsula',N'Laboratorio Ejemplo',N'RecetaSimple'),
 (N'Clotrimazol crema',N'FarmaEjemplo',N'1% tubo 20 g',18,8,@catAntib,1,1,N'Clotrimazol',N'1%',N'Crema',N'Farma Ejemplo',N'OTC'),
 (N'Complejo B',N'VitaEjemplo',N'30 comprimidos',28,10,@catVit,1,1,N'Vitaminas B',N'Varios',N'Comprimido',N'Vita Ejemplo',N'OTC'),
 (N'Vitamina D',N'VitaEjemplo',N'1000 UI x 30 cápsulas',35,10,@catVit,1,1,N'Colecalciferol',N'1000 UI',N'Cápsula',N'Vita Ejemplo',N'OTC'),
 (N'Zinc',N'VitaEjemplo',N'20 mg x 30 comprimidos',24,10,@catVit,1,1,N'Zinc',N'20 mg',N'Comprimido',N'Vita Ejemplo',N'OTC'),
 (N'Antiácido suspensión',N'DemoGastro',N'frasco  suspensión 150 ml',26,8,@catGastro,1,1,N'Hidróxido de aluminio y magnesio',N'Suspensión',N'Suspensión oral',N'Demo Gastro',N'OTC'),
 (N'Sales de rehidratación oral',N'DemoGastro',N'sobre x 1',5,20,@catGastro,1,1,N'Sales de rehidratación',N'Sobre',N'Polvo oral',N'Demo Gastro',N'OTC'),
 (N'Loratadina',N'DemoSalud',N'10 mg x 10 comprimidos',13,12,@catGastro,1,1,N'Loratadina',N'10 mg',N'Comprimido',N'Laboratorio Ejemplo',N'OTC'),
 (N'Jabón líquido',N'HigieneDemo',N'frasco 250 ml',17,10,@catCuid,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Alcohol medicinal',N'HigieneDemo',N'frasco 500 ml',14,10,@catCuid,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Protector solar',N'HigieneDemo',N'FPS 50 tubo 90 g',65,6,@catCuid,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Pasta dental',N'HigieneDemo',N'tubo 90 g',16,10,@catCuid,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Cepillo dental',N'HigieneDemo',N'unidad',12,10,@catCuid,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'algodón hidrófilo',N'CuraDemo',N'paquete 100 g',12,15,@catCur,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Venda elástica',N'CuraDemo',N'10 cm x 5 m',18,10,@catCur,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Guantes de nitrilo',N'CuraDemo',N'caja x 100 unidades',75,8,@catCur,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Mascarilla descartable',N'CuraDemo',N'caja x 50 unidades',35,10,@catCur,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Termómetro digital',N'MedidaDemo',N'unidad',55,5,@catCur,0,0,NULL,NULL,NULL,NULL,NULL),
 (N'Bolsa para residuos',N'CuraDemo',N'paquete x 20 unidades',20,10,@catCur,0,0,NULL,NULL,NULL,NULL,NULL);

 DECLARE @n NVARCHAR(150), @m NVARCHAR(100), @pres NVARCHAR(150), @precio DECIMAL(12,2),
         @min INT, @cat INT, @lote BIT, @med BIT, @act NVARCHAR(120),
         @conc NVARCHAR(80), @forma NVARCHAR(80), @lab NVARCHAR(120), @disp NVARCHAR(30);

 DECLARE curProd CURSOR LOCAL FAST_FORWARD FOR
 SELECT nombre,marca,presentacion,precio,minimo,categoria,controla,medicamento,activo,concentracion,forma,laboratorio,dispensacion
 FROM @productos;
 OPEN curProd;
 FETCH NEXT FROM curProd INTO @n,@m,@pres,@precio,@min,@cat,@lote,@med,@act,@conc,@forma,@lab,@disp;
 WHILE @@FETCH_STATUS = 0
 BEGIN
   IF NOT EXISTS (SELECT 1 FROM dbo.Producto WHERE nombre=@n AND marca=@m)
   BEGIN
     IF @med=1
       EXEC dbo.usp_Producto_Registrar @nombre=@n,@marca=@m,@presentacion=@pres,@precio_costo=0,@precio_venta=@precio,
        @controla_lote=@lote,@stock_minimo=@min,@id_categoria=@cat,@id_usuario=@usuario,
        @tipo_dispensacion=@disp,@principio_activo=@act,@concentracion=@conc,@forma_farmaceutica=@forma,
        @laboratorio=@lab,@es_medicamento=1;
     ELSE
       EXEC dbo.usp_Producto_Registrar @nombre=@n,@marca=@m,@presentacion=@pres,@precio_costo=0,@precio_venta=@precio,
        @controla_lote=@lote,@stock_minimo=@min,@id_categoria=@cat,@id_usuario=@usuario;
   END;
   FETCH NEXT FROM curProd INTO @n,@m,@pres,@precio,@min,@cat,@lote,@med,@act,@conc,@forma,@lab,@disp;
 END;
 CLOSE curProd; DEALLOCATE curProd;

 /* 2. PROVEEDORES: 10 registros ficticios */
 DECLARE @proveedores TABLE(nombre NVARCHAR(150), nit NVARCHAR(30), contacto NVARCHAR(100),
   telefono NVARCHAR(30), correo NVARCHAR(150), direccion NVARCHAR(180), dias INT);
 INSERT @proveedores VALUES
 (N'Distribuidora Salud Integral Demo',N'2099000101',N'Patricia Ríos',N'70010001',N'pedidos1@example.test',N'Av. Los Pinos 120',30),
 (N'Comercial Farmacéutica del Oriente Demo',N'2099000102',N'Miguel Salas',N'70010002',N'ventas2@example.test',N'Calle Norte 245',15),
 (N'Importadora Médica Central Demo',N'2099000103',N'Carla Méndez',N'70010003',N'contacto3@example.test',N'Zona Industrial, galpón 4',45),
 (N'Insumos Clínicos del Sur Demo',N'2099000104',N'Andrés Flores',N'70010004',N'pedidos4@example.test',N'Av. Salud 88',30),
 (N'Higiene y Cuidado Demo',N'2099000105',N'Roxana Paz',N'70010005',N'ventas5@example.test',N'Calle Comercio 51',15),
 (N'Laboratorio Modelo Demo',N'2099000106',N'Fernando Arias',N'70010006',N'info6@example.test',N'Parque Empresarial 16',45),
 (N'Equipamiento Sanitario Demo',N'2099000107',N'Lucía Vargas',N'70010007',N'comercial7@example.test',N'Av. Equipos 300',30),
 (N'Distribuciones Vida Demo',N'2099000108',N'Raúl Cabrera',N'70010008',N'pedidos8@example.test',N'Barrio Centro, local 8',15),
 (N'Proveedora Médica del Valle Demo',N'2099000109',N'Elena Suárez',N'70010009',N'ventas9@example.test',N'Ruta de acceso km 3',30),
 (N'Logística y Suministros Demo',N'2099000110',N'Óscar Molina',N'70010010',N'logistica10@example.test',N'Zona de carga 10',15);

 DECLARE @pn NVARCHAR(150), @nit NVARCHAR(30), @contacto NVARCHAR(100),
         @ptel NVARCHAR(30), @pcorreo NVARCHAR(150), @pdir NVARCHAR(180), @pdias INT;
 DECLARE curProv CURSOR LOCAL FAST_FORWARD FOR
 SELECT nombre,nit,contacto,telefono,correo,direccion,dias FROM @proveedores;
 OPEN curProv;
 FETCH NEXT FROM curProv INTO @pn,@nit,@contacto,@ptel,@pcorreo,@pdir,@pdias;
 WHILE @@FETCH_STATUS=0
 BEGIN
   IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor WHERE nit=@nit)
     EXEC dbo.usp_Proveedor_Registrar @nombre=@pn,@nit=@nit,@id_usuario=@usuario,
       @contacto=@contacto,@telefono=@ptel,@correo=@pcorreo,@direccion=@pdir,@dias_credito=@pdias;
   FETCH NEXT FROM curProv INTO @pn,@nit,@contacto,@ptel,@pcorreo,@pdir,@pdias;
 END;
 CLOSE curProv; DEALLOCATE curProv;

 /* 3. CLIENTES: 20 registros ficticios */
 DECLARE @clientes TABLE(nombre NVARCHAR(150), documento NVARCHAR(30), tipo NVARCHAR(10),
  telefono NVARCHAR(30), correo NVARCHAR(150), direccion NVARCHAR(180), limite DECIMAL(12,2), dias INT);
 INSERT @clientes VALUES
 (N'Andrea Rojas',N'9900101',N'CI',N'71001001',N'andrea01@example.test',N'Barrio Norte',250,15),
 (N'Carlos Méndez',N'9900102',N'CI',N'71001002',N'carlos02@example.test',N'Barrio Sur',0,0),
 (N'María Fernanda Paz',N'9900103',N'CI',N'71001003',N'maria03@example.test',N'Zona Central',300,30),
 (N'José Luis Vargas',N'9900104',N'CI',N'71001004',N'jose04@example.test',N'Av. Principal',150,15),
 (N'Paola Suárez',N'9900105',N'CI',N'71001005',N'paola05@example.test',N'Barrio Jardín',0,0),
 (N'Clínica Los Álamos Demo',N'2099000201',N'NIT',N'33002001',N'compras01@example.test',N'Av. Salud 101',2500,30),
 (N'Centro Médico Esperanza Demo',N'2099000202',N'NIT',N'33002002',N'compras02@example.test',N'Calle Esperanza 22',1800,30),
 (N'Consultorio San Miguel Demo',N'2099000203',N'NIT',N'33002003',N'admin03@example.test',N'Zona Este',900,15),
 (N'Fundación Vida Nueva Demo',N'2099000204',N'NIT',N'33002004',N'contacto04@example.test',N'Av. Solidaridad 44',1200,45),
 (N'Residencial Buen Día Demo',N'2099000205',N'NIT',N'33002005',N'admin05@example.test',N'Barrio Parque',700,30),
 (N'Gabriela Flores',N'9900106',N'CI',N'71001006',N'gabi06@example.test',N'Barrio Oeste',0,0),
 (N'Ricardo Álvarez',N'9900107',N'CI',N'71001007',N'ricardo07@example.test',N'Zona Mercado',100,15),
 (N'Natalia Herrera',N'9900108',N'CI',N'71001008',N'natalia08@example.test',N'Barrio Nuevo',0,0),
 (N'Fernando Castillo',N'9900109',N'CI',N'71001009',N'fernando09@example.test',N'Av. Libertad',200,30),
 (N'Verónica Gutiérrez',N'9900110',N'CI',N'71001010',N'vero10@example.test',N'Zona Sur',0,0),
 (N'Policlínico Central Demo',N'2099000206',N'NIT',N'33002006',N'compras06@example.test',N'Av. Central 600',3000,45),
 (N'Centro Geriátrico Sol Demo',N'2099000207',N'NIT',N'33002007',N'admin07@example.test',N'Calle Sol 77',1500,30),
 (N'Consultorio Familiar Demo',N'2099000208',N'NIT',N'33002008',N'contacto08@example.test',N'Barrio Familiar',600,15),
 (N'Fundación Salud para Todos Demo',N'2099000209',N'NIT',N'33002009',N'fundacion09@example.test',N'Av. Comunidad 90',1000,30),
 (N'Empresa Bienestar Demo',N'2099000210',N'NIT',N'33002010',N'compras10@example.test',N'Parque Empresarial 10',2000,30);

 DECLARE @cn NVARCHAR(150), @doc NVARCHAR(30), @tipo NVARCHAR(10), @tel NVARCHAR(30),
         @mail NVARCHAR(150), @dir NVARCHAR(180), @lim DECIMAL(12,2), @dias INT;
 DECLARE curCli CURSOR LOCAL FAST_FORWARD FOR SELECT nombre,documento,tipo,telefono,correo,direccion,limite,dias FROM @clientes;
 OPEN curCli;
 FETCH NEXT FROM curCli INTO @cn,@doc,@tipo,@tel,@mail,@dir,@lim,@dias;
 WHILE @@FETCH_STATUS=0
 BEGIN
   IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE documento=@doc)
     EXEC dbo.usp_Cliente_Registrar @nombre=@cn,@documento=@doc,@limite_credito=@lim,
       @id_usuario=@usuario,@tipo_documento=@tipo,@telefono=@tel,@correo=@mail,
       @direccion=@dir,@dias_credito=@dias;
   FETCH NEXT FROM curCli INTO @cn,@doc,@tipo,@tel,@mail,@dir,@lim,@dias;
 END;
 CLOSE curCli; DEALLOCATE curCli;

 COMMIT;
END TRY
BEGIN CATCH
 IF CURSOR_STATUS('local','curProd') >= -1
 BEGIN TRY CLOSE curProd; DEALLOCATE curProd; END TRY BEGIN CATCH END CATCH;
 IF CURSOR_STATUS('local','curCli') >= -1
 BEGIN TRY CLOSE curCli; DEALLOCATE curCli; END TRY BEGIN CATCH END CATCH;
 IF CURSOR_STATUS('local','curProv') >= -1
 BEGIN TRY CLOSE curProv; DEALLOCATE curProv; END TRY BEGIN CATCH END CATCH;
 IF XACT_STATE() <> 0 ROLLBACK;
 THROW;
END CATCH;
GO

SELECT N'Catálogo: productos' AS modulo, COUNT(*) AS total FROM dbo.Producto
UNION ALL SELECT N'Proveedores',COUNT(*) FROM dbo.Proveedor
UNION ALL SELECT N'Clientes',COUNT(*) FROM dbo.Cliente;
GO
