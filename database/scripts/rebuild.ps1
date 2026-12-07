<#
.SYNOPSIS
    Reconstruye la base de datos FarmaciaMaman desde cero.

.DESCRIPTION
    Borra (si existe) la base FarmaciaMaman, ejecuta los scripts de instalacion
    01-06, las migraciones, y opcionalmente la prueba 07 y los roles de SQL (08).
    Solo autenticacion de Windows (sin contrasenas).

.PARAMETER Force
    Permite borrar la base de datos existente. Sin este parametro el script se niega a borrar nada.

.PARAMETER ConPrueba
    Ejecuta la prueba de flujo completo (07) despues de la instalacion.
    La base queda con datos de prueba.

.PARAMETER ConDemo
    Carga los datos de demostracion (database\demo\datos_demo.sql) despues de la instalacion.
    La base queda con datos de ejemplo en todos los modulos. No se combina con -ConPrueba.

.PARAMETER ConRoles
    Aplica los roles de SQL Server (08) al final.

.PARAMETER Servidor
    Servidor SQL Server. Por defecto: localhost.

.PARAMETER PermitirServidorRemoto
    Permite operar contra un servidor que no sea local (requerido para servidores remotos).

.PARAMETER DryRun
    Solo ejecuta comprobaciones previas. No modifica la base ni borra nada.

.EXAMPLE
    .\rebuild.ps1 -DryRun
    .\rebuild.ps1 -Force
    .\rebuild.ps1 -Force -ConPrueba
    .\rebuild.ps1 -Force -ConDemo
    .\rebuild.ps1 -Force -ConRoles -Servidor "localhost\SQLEXPRESS"
#>

param(
    [switch]$Force,
    [switch]$ConPrueba,
    [switch]$ConDemo,
    [switch]$ConRoles,
    [string]$Servidor = 'localhost',
    [switch]$PermitirServidorRemoto,
    [switch]$DryRun
)

# Patron de error SQL (severidad 11 o mas) + errores de conexion de sqlcmd
$patronError = '^(Msg|Mens\.) \d+, (Level|Nivel) (1[1-9]|2\d)|Sqlcmd: (Error|Error:)'

# ---------------------------------------------------------------------------
# 1. Verificar sqlcmd.exe (con extension; sin fallback a sqlcmd sin extension)
# ---------------------------------------------------------------------------
$sqlcmd = Get-Command sqlcmd.exe -ErrorAction SilentlyContinue
if (-not $sqlcmd) {
    Write-Host 'ERROR: No se encontro sqlcmd.exe. Instala SQL Server Command Line Utilities o agrega la ruta al PATH.' -ForegroundColor Red
    exit 1
}
$sqlcmdPath = $sqlcmd.Source

# ---------------------------------------------------------------------------
# 2. Validacion de servidor remoto (antes de cualquier llamada a sqlcmd)
# ---------------------------------------------------------------------------
$permitidos = @('localhost', '127.0.0.1', '.', $env:COMPUTERNAME, '(local)')
$esLocal = ($permitidos -contains $Servidor) -or ($Servidor -like 'localhost\*') -or ($Servidor -like "$env:COMPUTERNAME\*") -or ($Servidor -like 'localhost,*')
if (-not $esLocal -and -not $PermitirServidorRemoto) {
    Write-Host "ERROR: El servidor '$Servidor' no es local. Para operar contra servidores remotos, agrega -PermitirServidorRemoto." -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------------------
# 3. Raiz del repo (desde la ubicacion del script; sin rutas fijas)
# ---------------------------------------------------------------------------
$raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$dirInstall = Join-Path $raiz 'database\install'
$dirMigrations = Join-Path $raiz 'database\migrations'
$dirTests = Join-Path $raiz 'database\tests'
$demoFile = Join-Path $raiz 'database\demo\datos_demo.sql'

# ---------------------------------------------------------------------------
# 4. Directorio de logs (limpiar si existe)
# ---------------------------------------------------------------------------
$logDir = Join-Path $env:TEMP 'farmacia_rebuild'
if (Test-Path $logDir) {
    Remove-Item -Path $logDir -Recurse -Force
}
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

# ---------------------------------------------------------------------------
# Funcion auxiliar: ejecutar un script SQL
# ---------------------------------------------------------------------------
function Ejecutar-Sql {
    param(
        [string]$Archivo,
        [string]$NombreLog,
        [string]$BaseDatos = 'FarmaciaMaman'
    )
    $log = Join-Path $logDir "$NombreLog.log"
    $argList = @(
        '-S', $Servidor,
        '-E',
        '-C',
        '-f', '65001',
        '-d', $BaseDatos,
        '-i', $Archivo,
        '-o', $log,
        '-b'
    )
    & $sqlcmdPath @argList | Out-Null
    $exitCode = $LASTEXITCODE

    # Control por codigo de salida
    if ($exitCode -ne 0) {
        Write-Host "  FALLO (exit code $exitCode): $Archivo" -ForegroundColor Red
        if (Test-Path $log) {
            $errs = Select-String -Path $log -Pattern $patronError -Encoding UTF8
            if ($errs) {
                Write-Host '  Lineas de error:' -ForegroundColor Red
                $errs | ForEach-Object { Write-Host "    $($_.Line)" -ForegroundColor Red }
            } else {
                Write-Host '  (No se encontro patron de error en el log; ver log completo.)' -ForegroundColor Yellow
            }
        }
        return $false
    }

    # Control por patron de error en el log (algunos errores no cortan el lote)
    if (Test-Path $log) {
        $errs = Select-String -Path $log -Pattern $patronError -Encoding UTF8
        if ($errs) {
            Write-Host "  FALLO (error en log): $Archivo" -ForegroundColor Red
            $errs | ForEach-Object { Write-Host "    $($_.Line)" -ForegroundColor Red }
            return $false
        }
    }

    Write-Host "  OK: $Archivo" -ForegroundColor Green
    return $true
}

function Obtener-Conteo {
    param([string]$Query)
    $log = Join-Path $logDir 'conteo.log'
    & $sqlcmdPath -S $Servidor -E -C -f 65001 -d FarmaciaMaman -Q $Query -o $log -b -W -h -1 2>&1 | Out-Null
    if (Test-Path $log) {
        $val = Get-Content $log -Encoding UTF8 | Where-Object { $_ -match '^\s*\d+\s*$' } | Select-Object -First 1
        if ($val) { return [int]$val.ToString().Trim() }
    }
    return -1
}

# ---------------------------------------------------------------------------
# 5. Comprobaciones previas
# ---------------------------------------------------------------------------
# Verificar que existan exactamente los 6 archivos 01 a 06
$archivosRequeridos = @()
for ($i = 1; $i -le 6; $i++) {
    $nombre = "0$i" + "_"
    $archivosRequeridos += $nombre
}
$installFiles = Get-ChildItem -Path $dirInstall -File | Where-Object { $_.Name -match '^0[1-6]_.*\.sql$' } | Sort-Object Name
$encontrados = @($installFiles | ForEach-Object { $_.Name })

# Validar que existan los 6 por nombre
$faltantes = @()
for ($i = 1; $i -le 6; $i++) {
    $prefijo = "0$i"
    $match = $installFiles | Where-Object { $_.Name -match "^$prefijo`_.*\.sql$" }
    if (-not $match) {
        $faltantes += "0${i}_*.sql"
    }
}
if ($faltantes.Count -gt 0) {
    Write-Host "ERROR: Faltan scripts de instalacion requeridos: $($faltantes -join ', ')" -ForegroundColor Red
    exit 1
}

if ($installFiles.Count -ne 6) {
    Write-Host "ERROR: Se esperaban 6 archivos 0[1-6]_*.sql, se encontraron $($installFiles.Count)." -ForegroundColor Red
    Write-Host 'Archivos encontrados:' -ForegroundColor Red
    $installFiles | ForEach-Object { Write-Host "  $($_.Name)" -ForegroundColor Red }
    exit 1
}

# Validar 07 si -ConPrueba
if ($ConPrueba) {
    $pruebaFile = Join-Path $dirTests '07_prueba_flujo_completo.sql'
    if (-not (Test-Path $pruebaFile)) {
        Write-Host "ERROR: Se pidio -ConPrueba pero no existe $pruebaFile" -ForegroundColor Red
        exit 1
    }
}

# Validar -ConDemo: necesita una base recien creada, igual que la prueba 07
if ($ConDemo -and $ConPrueba) {
    Write-Host 'ERROR: -ConDemo y -ConPrueba no se combinan: ambos esperan una base recien creada.' -ForegroundColor Red
    exit 1
}
if ($ConDemo -and -not (Test-Path $demoFile)) {
    Write-Host "ERROR: Se pidio -ConDemo pero no existe $demoFile" -ForegroundColor Red
    exit 1
}

# Validar 08 si -ConRoles
if ($ConRoles) {
    $rolesFile = Join-Path $dirInstall '08_seguridad_roles_sql.sql'
    if (-not (Test-Path $rolesFile)) {
        Write-Host "ERROR: Se pidio -ConRoles pero no existe $rolesFile" -ForegroundColor Red
        exit 1
    }
}

# Verificar existencia de la base y contar tablas
$dbExiste = $false
$countTablas = 0

$dbCheckLog = Join-Path $logDir 'db_check.log'
& $sqlcmdPath -S $Servidor -E -C -f 65001 -d master -Q "SELECT CASE WHEN DB_ID('FarmaciaMaman') IS NULL THEN 0 ELSE 1 END AS existe;" -o $dbCheckLog -b -W -h -1 2>&1 | Out-Null
$dbCheckExit = $LASTEXITCODE
if ($dbCheckExit -ne 0) {
    Write-Host 'ERROR: No se pudo conectar a SQL Server para verificar la base.' -ForegroundColor Red
    if (Test-Path $dbCheckLog) {
        $errs = Select-String -Path $dbCheckLog -Pattern $patronError -Encoding UTF8
        if ($errs) { $errs | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red } }
        else { Get-Content $dbCheckLog -Encoding UTF8 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red } }
    }
    exit 1
}
if (Test-Path $dbCheckLog) {
    $content = Get-Content $dbCheckLog -Encoding UTF8
    if ($content -match '^\s*1\s*$') { $dbExiste = $true }
}

if ($dbExiste) {
    $countLog = Join-Path $logDir 'count_tables_prev.log'
    & $sqlcmdPath -S $Servidor -E -C -f 65001 -d FarmaciaMaman -Q "SELECT COUNT(*) FROM sys.tables;" -o $countLog -b -W -h -1 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'ERROR: No se pudo contar las tablas de la base existente.' -ForegroundColor Red
        if (Test-Path $countLog) {
            $errs = Select-String -Path $countLog -Pattern $patronError -Encoding UTF8
            if ($errs) { $errs | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red } }
            else { Get-Content $countLog -Encoding UTF8 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red } }
        }
        exit 1
    }
    if (Test-Path $countLog) {
        $ct = Get-Content $countLog -Encoding UTF8 | Where-Object { $_ -match '^\s*\d+\s*$' } | Select-Object -First 1
        if ($ct) { $countTablas = [int]$ct.ToString().Trim() }
    }
    Write-Host "Servidor: $Servidor" -ForegroundColor Cyan
    Write-Host "Base de datos: FarmaciaMaman" -ForegroundColor Cyan
    Write-Host "Tablas existentes: $countTablas" -ForegroundColor Cyan
} else {
    Write-Host "La base de datos FarmaciaMaman no existe. Se creara." -ForegroundColor Cyan
}

# ---------------------------------------------------------------------------
# 6. Proteccion: sin -Force, no borrar
# ---------------------------------------------------------------------------
if (-not $Force -and -not $DryRun) {
    if ($dbExiste) {
        Write-Host 'ERROR: La base ya existe y no se especifico -Force. No se borrara nada.' -ForegroundColor Red
        Write-Host 'Ejecuta con -Force para permitir la eliminacion y reconstruccion.' -ForegroundColor Yellow
        exit 1
    }
}

# ---------------------------------------------------------------------------
# Modo -DryRun: solo mostrar informacion, no modificar nada
# ---------------------------------------------------------------------------
if ($DryRun) {
    Write-Host ''
    Write-Host '===== DRY RUN (no se modifica nada) =====' -ForegroundColor Cyan
    Write-Host "Servidor: $Servidor"
    Write-Host "Base de datos: FarmaciaMaman"
    if ($dbExiste) {
        Write-Host "La base YA existe ($countTablas tablas)."
        if ($Force) { Write-Host 'Con -Force se BORRARIA y reconstruiria.' } else { Write-Host 'Sin -Force NO se borra.' }
    } else {
        Write-Host 'La base NO existe. Se crearia.'
    }
    Write-Host ''
    Write-Host 'Archivos que se ejecutarian (install):' -ForegroundColor Cyan
    $installFiles = Get-ChildItem -Path $dirInstall -File | Where-Object { $_.Name -match '^0[1-6]_.*\.sql$' } | Sort-Object Name
    $installFiles | ForEach-Object { Write-Host "  $($_.Name)" }
    Write-Host ''
    Write-Host 'Migraciones:' -ForegroundColor Cyan
    if (Test-Path $dirMigrations) {
        $migFiles = Get-ChildItem -Path $dirMigrations -Filter '*.sql' | Sort-Object Name
        if ($migFiles) { $migFiles | ForEach-Object { Write-Host "  $($_.Name)" } } else { Write-Host '  (ninguna)' }
    } else {
        Write-Host '  (carpeta no existe)'
    }
    Write-Host ''
    Write-Host 'Prueba:' -ForegroundColor Cyan
    if ($ConPrueba) {
        $pruebaFile = Join-Path $dirTests '07_prueba_flujo_completo.sql'
        if (Test-Path $pruebaFile) { Write-Host "  $pruebaFile" } else { Write-Host "  (no existe: $pruebaFile)" }
    } else {
        Write-Host '  (no se ejecutara; agrega -ConPrueba)'
    }
    Write-Host ''
    Write-Host 'Datos de demostracion:' -ForegroundColor Cyan
    if ($ConDemo) { Write-Host "  $demoFile" } else { Write-Host '  (no se cargaran; agrega -ConDemo)' }
    Write-Host ''
    Write-Host 'Roles:' -ForegroundColor Cyan
    if ($ConRoles) {
        $rolesFile = Join-Path $dirInstall '08_seguridad_roles_sql.sql'
        if (Test-Path $rolesFile) { Write-Host "  $rolesFile" } else { Write-Host "  (no existe: $rolesFile)" }
    } else {
        Write-Host '  (no se ejecutara; agrega -ConRoles)'
    }
    Write-Host '========================================='
    exit 0
}

# ---------------------------------------------------------------------------
# 7. Borrar la base si existe
# ---------------------------------------------------------------------------
if ($dbExiste) {
    Write-Host 'Eliminando base de datos existente...' -ForegroundColor Yellow
    $dropLog = Join-Path $logDir 'drop_db.log'
    & $sqlcmdPath -S $Servidor -E -C -f 65001 -d master -Q "IF DB_ID('FarmaciaMaman') IS NOT NULL BEGIN ALTER DATABASE FarmaciaMaman SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE FarmaciaMaman; END" -o $dropLog -b 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'ERROR: No se pudo eliminar la base de datos.' -ForegroundColor Red
        if (Test-Path $dropLog) {
            $errs = Select-String -Path $dropLog -Pattern $patronError -Encoding UTF8
            if ($errs) { $errs | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Red } }
            else { Get-Content $dropLog -Encoding UTF8 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red } }
        }
        exit 1
    }
    Write-Host 'Base eliminada.' -ForegroundColor Green
}

# ---------------------------------------------------------------------------
# 8. Ejecutar 01-06 (solo archivos 0[1-6]_*.sql, en orden)
# ---------------------------------------------------------------------------
$installFiles = Get-ChildItem -Path $dirInstall -File | Where-Object { $_.Name -match '^0[1-6]_.*\.sql$' } | Sort-Object Name
Write-Host 'Ejecutando scripts de instalacion (01-06)...' -ForegroundColor Cyan
foreach ($f in $installFiles) {
    Write-Host "  -> $($f.Name)" -ForegroundColor Cyan
    $ok = Ejecutar-Sql -Archivo $f.FullName -NombreLog $f.BaseName -BaseDatos 'master'
    if (-not $ok) {
        Write-Host "DETENIDO en $($f.Name). Revisa el log." -ForegroundColor Red
        exit 1
    }
}

# ---------------------------------------------------------------------------
# 9. Migraciones (alfabetico)
# ---------------------------------------------------------------------------
if (Test-Path $dirMigrations) {
    $migFiles = Get-ChildItem -Path $dirMigrations -Filter '*.sql' | Sort-Object Name
    if ($migFiles) {
        Write-Host 'Ejecutando migraciones...' -ForegroundColor Cyan
        foreach ($f in $migFiles) {
            Write-Host "  -> $($f.Name)" -ForegroundColor Cyan
            $ok = Ejecutar-Sql -Archivo $f.FullName -NombreLog "mig_$($f.BaseName)" -BaseDatos 'FarmaciaMaman'
            if (-not $ok) {
                Write-Host "DETENIDO en $($f.Name). Revisa el log." -ForegroundColor Red
                exit 1
            }
        }
    }
}

# ---------------------------------------------------------------------------
# 10. Prueba (opcional)
# ---------------------------------------------------------------------------
$pruebaCompletada = $false
$huboFall = $false
if ($ConPrueba) {
    $pruebaFile = Join-Path $dirTests '07_prueba_flujo_completo.sql'
    if (-not (Test-Path $pruebaFile)) {
        Write-Host "ERROR: Se pidio -ConPrueba pero no existe $pruebaFile" -ForegroundColor Red
        exit 1
    }
    Write-Host 'Ejecutando prueba de flujo completo (07)...' -ForegroundColor Cyan
    $ok = Ejecutar-Sql -Archivo $pruebaFile -NombreLog '07_prueba_flujo_completo' -BaseDatos 'master'
    $logPrueba = Join-Path $logDir '07_prueba_flujo_completo.log'
    if (Test-Path $logPrueba) {
        $contenido = Get-Content $logPrueba -Encoding UTF8 -Raw
        if ($contenido -match 'PRUEBAS COMPLETADAS') { $pruebaCompletada = $true }
        if ($contenido -cmatch 'FALL\S{1,2} \d+[a-z]*:') { $huboFall = $true }
    }
    if (-not $ok) {
        Write-Host 'La prueba termino con error. Revisa el log.' -ForegroundColor Red
        exit 1
    }
    if (-not $pruebaCompletada) {
        Write-Host 'ERROR: No se encontro PRUEBAS COMPLETADAS en el log de la prueba.' -ForegroundColor Red
        exit 1
    }
    if ($huboFall) {
        Write-Host 'ERROR: Se encontro texto FALL en el log de la prueba.' -ForegroundColor Red
        exit 1
    }
    Write-Host ''
    Write-Host 'AVISO: la base quedo con datos de prueba. Para limpiarla, ejecuta de nuevo:' -ForegroundColor Yellow
    Write-Host '  .\rebuild.ps1 -Force' -ForegroundColor Yellow
    Write-Host '  (sin -ConPrueba)' -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# 10b. Datos de demostracion (opcional)
# ---------------------------------------------------------------------------
$demoCargada = $false
if ($ConDemo) {
    Write-Host 'Cargando datos de demostracion...' -ForegroundColor Cyan
    $ok = Ejecutar-Sql -Archivo $demoFile -NombreLog 'datos_demo' -BaseDatos 'FarmaciaMaman'
    if (-not $ok) {
        Write-Host 'Fallo la carga de datos de demostracion (no se guardo nada). Revisa el log.' -ForegroundColor Red
        exit 1
    }
    $logDemo = Join-Path $logDir 'datos_demo.log'
    if ((Test-Path $logDemo) -and ((Get-Content $logDemo -Encoding UTF8 -Raw) -match 'DATOS DE DEMOSTRACI')) { $demoCargada = $true }
    if (-not $demoCargada) {
        Write-Host 'ERROR: No se encontro DATOS DE DEMOSTRACION CARGADOS en el log.' -ForegroundColor Red
        exit 1
    }
    Write-Host ''
    Write-Host 'AVISO: la base quedo con datos de demostracion. Usuarios: demo, demo.cajera, demo.cajero,' -ForegroundColor Yellow
    Write-Host '  demo.contadora y demo.farmaceutico (sin contrasena). Para asignarles una, en backend\:' -ForegroundColor Yellow
    Write-Host "  `$env:DEMO_PASSWORD = '<clave>'; npm run demo:claves" -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# 11. Roles de SQL (opcional, al final)
# ---------------------------------------------------------------------------
if ($ConRoles) {
    $rolesFile = Join-Path $dirInstall '08_seguridad_roles_sql.sql'
    if (-not (Test-Path $rolesFile)) {
        Write-Host "ERROR: Se pidio -ConRoles pero no existe $rolesFile" -ForegroundColor Red
        exit 1
    }
    Write-Host 'Aplicando roles de SQL Server (08)...' -ForegroundColor Cyan
    $ok = Ejecutar-Sql -Archivo $rolesFile -NombreLog '08_seguridad_roles_sql' -BaseDatos 'master'
    if (-not $ok) {
        Write-Host 'Fallo al aplicar roles. Revisa el log.' -ForegroundColor Red
        exit 1
    }
}

# ---------------------------------------------------------------------------
# 12. Resumen final
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host '===== RESUMEN =====' -ForegroundColor Cyan

$tablas = Obtener-Conteo "SELECT COUNT(*) FROM sys.tables;"
$procs = Obtener-Conteo "SELECT COUNT(*) FROM sys.procedures;"
$funcs = Obtener-Conteo "SELECT COUNT(*) FROM sys.objects WHERE type IN ('FN','IF','TF');"
$vistas = Obtener-Conteo "SELECT COUNT(*) FROM sys.views;"

if ($tablas -eq -1 -or $procs -eq -1 -or $funcs -eq -1 -or $vistas -eq -1) {
    Write-Host 'ERROR: No se pudo obtener el resumen (fallo de conexion o consulta).' -ForegroundColor Red
    exit 1
}

Write-Host "  Tablas:         $tablas"
Write-Host "  Procedimientos: $procs"
Write-Host "  Funciones:      $funcs"
Write-Host "  Vistas:         $vistas"

if ($ConPrueba) {
    if ($pruebaCompletada) {
        Write-Host '  Prueba 07: PRUEBAS COMPLETADAS' -ForegroundColor Green
    } else {
        Write-Host '  Prueba 07: no se encontro PRUEBAS COMPLETADAS' -ForegroundColor Yellow
    }
    if ($huboFall) {
        Write-Host '  (Se encontro texto FALL en el log de la prueba)' -ForegroundColor Yellow
    }
}

if ($ConDemo) {
    Write-Host '  Datos de demostracion: cargados' -ForegroundColor Green
}

Write-Host "Logs en: $logDir"
Write-Host '==================='

exit 0
