$ErrorActionPreference = "Stop"
$AppRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $AppRoot

python -m PyInstaller --noconfirm --clean --onefile --windowed --name HEX_TRANSFER --paths . main.py
Write-Host "Build complete: $AppRoot\dist\HEX_TRANSFER.exe"
