# Instala la cámara «Vega (teléfono)». Ejecutar como administrador. Con -Uninstall la quita.
#
# Copia VegaCam.dll a Program Files (el servicio de cámaras de Windows no puede leer la carpeta del usuario),
# la registra, prepara C:\ProgramData\Vega (donde el servidor de Vega deja las imágenes) y da de alta la cámara.
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Hay que ejecutarlo como administrador.' }

$target = Join-Path $env:ProgramFiles 'Vega'
$data = 'C:\ProgramData\Vega'

if ($Uninstall) {
    if (Test-Path "$target\vegacam.exe") { & "$target\vegacam.exe" remove }
    if (Test-Path "$target\VegaCam.dll") { & regsvr32.exe /s /u "$target\VegaCam.dll" }
    Write-Host 'Cámara quitada. (Si Windows aún tiene la DLL abierta, se borra al reiniciar.)'
    Remove-Item $target -Recurse -Force -ErrorAction SilentlyContinue
    return
}

$out = Join-Path $PSScriptRoot 'out'
foreach ($f in 'VegaCam.dll', 'vegacam.exe') {
    if (-not (Test-Path "$out\$f")) { throw "Falta ${out}\${f}: compila antes con build.bat" }
}
New-Item -ItemType Directory -Force $target | Out-Null
# Si la cámara está en uso, la DLL vieja está cargada: se quita la cámara un momento para poder cambiarla.
if (Test-Path "$target\vegacam.exe") { & "$target\vegacam.exe" remove | Out-Null }
Copy-Item "$out\VegaCam.dll", "$out\vegacam.exe" $target -Force

# Las imágenes: el usuario escribe, el servicio de cámaras (LOCAL SERVICE) lee y anota en vegacam.log.
New-Item -ItemType Directory -Force $data | Out-Null
& icacls.exe $data /grant '*S-1-5-32-545:(OI)(CI)M' '*S-1-5-19:(OI)(CI)M' | Out-Null

& regsvr32.exe /s "$target\VegaCam.dll"
if ($LASTEXITCODE -ne 0) { throw "regsvr32 falló ($LASTEXITCODE)" }
& "$target\vegacam.exe" add
if ($LASTEXITCODE -ne 0) { throw 'No se pudo dar de alta la cámara' }
Write-Host 'Listo: la cámara «Vega (teléfono)» ya aparece en Windows.'
