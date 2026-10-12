# Batería de verificación de Portales Gym (Windows / PowerShell).
# Corre análisis estático + pruebas y termina con código != 0 si algo falla.
# Úsalo antes de cada commit:  powershell -File scripts\verificar.ps1
$ErrorActionPreference = "Stop"

Set-Location (Join-Path $PSScriptRoot "..\portales_gym")

Write-Host "==> flutter pub get"
flutter pub get
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> flutter analyze"
flutter analyze
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> flutter test"
flutter test
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "OK: verificacion en verde."
