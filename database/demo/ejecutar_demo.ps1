# =====================================================================
# Ejecuta en orden todos los scripts de datos de demostracion.
#
# Uso (desde la raiz del repositorio):
#   powershell -ExecutionPolicy Bypass -File database\demo\ejecutar_demo.ps1
#
# Cada archivo puede volver a ejecutarse sin duplicar datos:
#   - datos_demo.sql: se salta solo si el usuario demo ya existe.
#   - los demas: omiten registros existentes o usan una marca de carga.
# Si un archivo falla, el script se detiene y muestra el final de su log.
# =====================================================================
param(
    [string]$Servidor = 'localhost',
    [string]$Base = 'FarmaciaMaman'
)

$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$carpeta = Join-Path $raiz 'database\demo'
$archivos = @(
    'datos_demo.sql',
    'datos_adicionales_farmacia_maman.sql',
    'datos_demo_ampliados.sql',
    'datos_demo_compras_ventas.sql'
)

foreach ($archivo in $archivos) {
    $ruta = Join-Path $carpeta $archivo
    if (-not (Test-Path $ruta)) { throw "No existe $ruta" }
    $log = Join-Path $env:TEMP (($archivo -replace '\.sql$', '') + '.log')
    Write-Host "==> $archivo"
    sqlcmd.exe -S $Servidor -E -C -f 65001 -d $Base -i $ruta -o $log -b
    if ($LASTEXITCODE -ne 0) {
        Get-Content $log -Encoding UTF8 | Select-Object -Last 15
        throw "Fallo al ejecutar $archivo. Revise $log"
    }
    Write-Host "    OK. Log: $log"
}

Write-Host ''
Write-Host 'Carga de demostracion terminada.'
