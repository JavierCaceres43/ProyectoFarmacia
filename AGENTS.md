## Base de datos de desarrollo
SQL Server local, servidor `localhost`, base `FarmaciaMaman`, autenticación de Windows.
Usar siempre `sqlcmd.exe` (con extensión), nunca `sqlcmd`. Forma de ejecutar un script:
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i <archivo.sql> -o "$env:TEMP\<nombre>.log"

## Scripts de instalación (database/install/)
Orden: 01 → 02 → 03 → 04 → 05 → 06 (y 08 al final, solo cuando se pida).
- 07 (database/tests/) exige una base recién creada y deja datos de prueba: no ejecutarlo sin pedirlo.
- 09 y 10 (database/legacy/) son solo para bases antiguas: nunca en una instalación nueva.
- Nunca guardar contraseñas en archivos del repositorio.

## Reglas generales

1. Lee antes de escribir: abre la firma real del procedimiento y busca quién lo llama; no inventes columnas, tablas ni parámetros (el contrato está en el anexo).
2. No cambies la firma de un procedimiento existente (nombre, orden o tipo de parámetros); agrega solo parámetros opcionales al final con valor por defecto.
3. Cada cambio de base de datos es una migración numerada en `database/migrations/NNN_modulo_descripcion.sql`, idempotente (`CREATE OR ALTER`, `IF NOT EXISTS`, `IF COL_LENGTH(...) IS NULL`). No edites el script de instalación original salvo para regenerarlo desde las migraciones.
4. Respeta las convenciones del SQL: `THROW` 50001–50005, permisos con `fn_TienePermiso`, historial con `usp_Historial_Registrar`, detalles por JSON con `OPENJSON` y transacciones con `SET XACT_ABORT ON`.
5. Trabaja solo en la carpeta del módulo asignado (frontend y backend). Lo que afecte a otro módulo se avisa al responsable antes de tocarlo.
6. El backend nunca contiene lógica de negocio: la lógica vive en los procedimientos almacenados. El backend autentica, valida formato, llama al procedimiento y traduce errores.
7. El `id_usuario` jamás viene del navegador: el backend lo toma de la sesión autenticada y lo inyecta en `@id_usuario`, `@id_usuario_admin`, `@id_usuario_actor` y `@id_usuario_consulta`.
8. Un hallazgo = una rama = un PR (`feature/<modulo>-<id-hallazgo>`). Commits: `fix(modulo): ID descripción corta`.
9. Cada hallazgo trae criterios de «Aceptación»: no lo des por terminado hasta que pasen contra un SQL Server real.
10. Si algo de este documento contradice el código, gana el código: anótalo en el PR para corregir el documento.
11. En todo CREATE TABLE #tmp, las columnas de texto llevan COLLATE DATABASE_DEFAULT (evita conflictos con la collation de tempdb; ver TRV-11).

## Cómo se hace una mejora

1. Un hallazgo por vez, en su propia rama (`feature/<modulo>-<id>`).
2. Antes de escribir, muestra un plan: qué tocas y qué prueba escribirás.
3. Copia la definición completa actual del procedimiento y cambia solo lo necesario; misma firma.
4. Migración en `database/migrations/NNN_modulo_hallazgo.sql`, idempotente.
5. Prueba en `database/tests/NNN_modulo_hallazgo_test.sql`: un caso que funciona y otro que falla con el código correcto, dentro de `BEGIN TRAN ... ROLLBACK`.
6. Reconstruir la base con `database/scripts/rebuild.ps1` y correr la prueba con -ConPrueba.
7. Mostrar resultado y diff; no hacer commit sin aprobación.
8. Nunca editar `database/install/` ni tocar otros procedimientos.

## Condiciones de toda migración y prueba
- Misma firma; solo parámetros opcionales al final con valor por defecto. No editar database/install/.
- Archivos UTF-8 con BOM (EF BB BF). PowerShell 5.1 escribe ANSI por defecto.
- Migración: empieza con USE FarmaciaMaman; GO; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; GO
- Prueba (imitar database/tests/006_inventario_inv04_test.sql): SET XACT_ABORT OFF; los CATCH internos solo
  capturan ERROR_NUMBER() y ERROR_MESSAGE() sin ROLLBACK; el CATCH externo hace ROLLBACK y THROW. Si el
  procedimiento tiene XACT_ABORT ON, cada caso que falla va en su propio BEGIN TRAN con el ROLLBACK
  fuera del CATCH. Verificar el mensaje, no solo el número.
- THROW interpreta % como formato: escapar %% en los mensajes y REPLACE(nombre,N'%',N'%%') en los nombres.
- Buscar texto con CHARINDEX, no con LIKE.
- Cada prueba debe demostrar que falla sin la migración (renombrarla a .off, rebuild -Force, debe fallar;
  restaurar y reconstruir con -ConPrueba).
- Comparar archivo contra archivo (migración vs definición anterior) con Compare-Object.
- Tablas temporales: columnas de texto con COLLATE DATABASE_DEFAULT.
- No ejecutar git de escritura (add, commit, push): los hace la persona. Nunca git add .
- README.md y CONTRIBUTING.md pueden tener cambios locales del owner: no entran en commits.
- Leer archivos de texto con UTF-8 explícito. Usar sqlcmd.exe con extensión, nunca sqlcmd.

## Instrucciones para agentes de módulos
Antes de trabajar en cualquier módulo, lee y sigue `docs/FLUJO_TRABAJO_EQUIPO.md`.
Ahí está el flujo Git por rama, la estructura permitida, las reglas de base de datos
y el checklist que cada integrante (persona u OpenCode) debe cumplir.