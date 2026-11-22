# Base de datos — Farmacia Mamán

SQL Server 2019 o superior. Base: `FarmaciaMaman` (collation `Modern_Spanish_CI_AS`).

## Carpetas
- `install/` — instalación desde cero. Se ejecuta en orden: 01, 02, 03, 04, 05, 06 y, al final, 08.
- `tests/` — pruebas. `07_prueba_flujo_completo.sql` exige una base recién creada y deja datos de prueba.
- `migrations/` — cambios nuevos, numerados (`NNN_modulo_descripcion.sql`) e idempotentes. Se aplican después de install/.
- `legacy/` — scripts 09 y 10: solo para bases creadas con versiones antiguas. NUNCA en una instalación nueva.

## Orden de una instalación nueva
1. `install/01_tablas.sql` (crea la base si no existe)
2. `install/02_datos_iniciales.sql`
3. `install/03` a `install/06`
4. `migrations/*.sql` en orden alfabético
5. `install/08_seguridad_roles_sql.sql` (solo en el entorno que corresponda)

## Cómo ejecutar un script (Windows)
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i <archivo.sql> -o "$env:TEMP\<nombre>.log"
Usar siempre `sqlcmd.exe` con extensión.

## Reglas
- No se editan los scripts de install/. Los cambios van en migrations/.
- Cada migración lleva su prueba en tests/.
- Nunca guardar contraseñas en archivos del repositorio.
