# Builds Haunt_Interference_P.pak (scare 42 model + static) with Unreal Engine 4.27.2.
# Needs: UE 4.27.2 (Epic launcher) with the "Python Editor Script Plugin" enabled in the project.
# Usage: powershell -File scripts\build-pak.ps1 [-Engine "C:\Program Files\Epic Games\UE_4.27"] [-Project F:\Moddings\VOTV\HauntUE\VotV.uproject]
param(
    [string]$Engine = 'C:\Program Files\Epic Games\UE_4.27',
    [string]$Project = 'F:\Moddings\VOTV\HauntUE\VotV.uproject'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$editor = Join-Path $Engine 'Engine\Binaries\Win64\UE4Editor-Cmd.exe'
$unrealpak = Join-Path $Engine 'Engine\Binaries\Win64\UnrealPak.exe'
if (-not (Test-Path $editor)) { throw "UE 4.27 not found at $Engine" }

# 1. blank project named VotV (so content mounts as /Game/...), Python plugin on
if (-not (Test-Path $Project)) {
    $dir = Split-Path $Project -Parent
    New-Item -ItemType Directory -Force (Join-Path $dir 'Content') | Out-Null
    @'
{ "FileVersion": 3, "EngineAssociation": "4.27", "Category": "", "Description": "Haunt asset cooking (no game code)",
  "Plugins": [ { "Name": "PythonScriptPlugin", "Enabled": true }, { "Name": "EditorScriptingUtilities", "Enabled": true } ] }
'@ | Set-Content -Encoding ASCII $Project
}
$projDir = Split-Path $Project -Parent

# 2. import (textures, materials, static mesh, sound)
$env:HAUNT_UE_SRC = Join-Path $root '3rdpartyassets\Interference_UE'
& $editor $Project -run=pythonscript -script="$(Join-Path $PSScriptRoot 'ue_import.py')" -unattended -nop4 -nosplash
if ($LASTEXITCODE -ne 0) { throw "import failed ($LASTEXITCODE)" }

# 3. cook only our folder for Windows (shipping game = WindowsNoEditor)
& $editor $Project -run=cook -targetplatform=WindowsNoEditor -cookdir="$projDir\Content\Mods\Haunt\Interference" -unversioned -unattended -nop4 -nosplash
if ($LASTEXITCODE -ne 0) { throw "cook failed ($LASTEXITCODE)" }

# 4. pak: cooked files mounted where the game expects /Game (VotV/Content)
$cooked = Join-Path $projDir 'Saved\Cooked\WindowsNoEditor\VotV\Content\Mods\Haunt\Interference'
$list = Join-Path $env:TEMP 'haunt_interf_pak.txt'
Get-ChildItem $cooked -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($cooked.Length + 1).Replace('\', '/')
    "`"$($_.FullName)`" `"../../../VotV/Content/Mods/Haunt/Interference/$rel`""
} | Set-Content -Encoding ASCII $list
$out = Join-Path $root 'dist\pak'
New-Item -ItemType Directory -Force $out | Out-Null
$pak = Join-Path $out 'Haunt_Interference_P.pak'
& $unrealpak $pak -create="$list" -compress
if ($LASTEXITCODE -ne 0) { throw "UnrealPak failed ($LASTEXITCODE)" }
& $unrealpak $pak -list
Write-Host "pak: $pak  sha256 $((Get-FileHash $pak).Hash.Substring(0,12))  size $([math]::Round((Get-Item $pak).Length/1MB,1)) MB"
