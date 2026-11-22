## Base de datos de desarrollo
SQL Server local, servidor `localhost`, base `FarmaciaMaman`, autenticación de Windows.
Usar siempre `sqlcmd.exe` (con extensión), nunca `sqlcmd`. Forma de ejecutar un script:
sqlcmd.exe -S localhost -E -C -f 65001 -d FarmaciaMaman -i <archivo.sql> -o "$env:TEMP\<nombre>.log"

## Scripts de instalación (database/install/)
Orden: 01 → 02 → 03 → 04 → 05 → 06 (y 08 al final, solo cuando se pida).
- 07 (database/tests/) exige una base recién creada y deja datos de prueba: no ejecutarlo sin pedirlo.
- 09 y 10 (database/legacy/) son solo para bases antiguas: nunca en una instalación nueva.
- Nunca guardar contraseñas en archivos del repositorio.