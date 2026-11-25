# =====================================================================
# Iniciar sesion en la API de Farmacia Maman desde PowerShell.
# Evita el problema de comillas de curl.exe en PowerShell 5.1.
#
# Uso:
#   .\scripts\login.ps1 -Usuario admin -Contrasena "TuClave"
#   .\scripts\login.ps1 -Usuario admin -Contrasena "TuClave" -CambiarClave -Nueva "OtraClave123"
#
# La sesion queda guardada en cookies.txt dentro de backend/.
# NO guarda contraseñas en archivos: solo se usan como parametro.
# =====================================================================
param(
    [Parameter(Mandatory = $true)][string]$Usuario,
    [Parameter(Mandatory = $true)][string]$Contrasena,
    [string]$Nueva,
    [switch]$CambiarClave
)

$ErrorActionPreference = 'Stop'
$base = 'http://localhost:3000/api'
$cookies = Join-Path $PWD 'cookies.txt'

function Write-JsonTemp($objeto, $nombre) {
    $ruta = Join-Path $PWD $nombre
    $json = $objeto | ConvertTo-Json -Compress
    [System.IO.File]::WriteAllText($ruta, $json, [System.Text.UTF8Encoding]::new($false))
    return $ruta
}

try {
    if (-not (Test-Path "$PWD\..\src\server.js")) {
        Set-Location (Join-Path $PSScriptRoot '..')
    }

    Write-Host "== Login =="
    $loginBody = Write-JsonTemp @{ usuario = $Usuario; contrasena = $Contrasena } 'login.json'
    $respuesta = curl.exe -s -c $cookies -X POST "$base/auth/login" `
        -H "Content-Type: application/json" --data "@$loginBody"
    Write-Host $respuesta

    if ($CambiarClave) {
        if (-not $Nueva) { throw 'Debe indicar -Nueva con la nueva contraseña.' }
        Write-Host "`n== Cambiar contraseña =="
        $cambioBody = Write-JsonTemp @{ actual = $Contrasena; nueva = $Nueva } 'cambio.json'
        $respuesta = curl.exe -s -b $cookies -c $cookies -X POST "$base/auth/cambiar-contrasena" `
            -H "Content-Type: application/json" --data "@$cambioBody"
        Write-Host $respuesta
    }

    Write-Host "`n== Productos (ruta protegida) =="
    curl.exe -s -b $cookies "$base/productos"
    Write-Host "`n`nSesion guardada en: $cookies"
}
finally {
    Remove-Item (Join-Path $PWD 'login.json') -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $PWD 'cambio.json') -ErrorAction SilentlyContinue
}
