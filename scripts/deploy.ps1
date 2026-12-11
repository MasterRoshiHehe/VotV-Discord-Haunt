# Dev install of the Haunt mod: copies mod\ (Scripts\main.lua, enabled.txt) into every r2modman /
# Thunderstore Mod Manager VotV profile as shimloader\mod\Local-VotV_Haunt\ (where r2modman puts a package's mod\
# folder). Play-VOTV-VR.bat and r2modman "Start modded" both load it from there. Nothing else is touched.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$src = Join-Path $root 'mod'
# r2modman can keep its data in a custom folder (Settings > Change data folder): e.g. <parent of this repo>\r2modman\Data,
# next to this mod's folder. Check that first, then the default AppData locations.
$custom = Join-Path (Split-Path -Parent $root) 'r2modman\Data\VotV\profiles'
$roots = @($custom, (Join-Path $env:APPDATA 'r2modmanPlus-local\VotV\profiles'), (Join-Path $env:APPDATA 'Thunderstore Mod Manager\DataFolder\VotV\profiles')) | Where-Object { Test-Path $_ }
if (-not $roots) { Write-Host 'No r2modman / Thunderstore Mod Manager VotV profile found: install r2modman and make a VotV profile first.'; exit 1 }
$n = 0
foreach ($r in $roots) {
    foreach ($p in Get-ChildItem $r -Directory) {
        $dst = Join-Path $p.FullName 'shimloader\mod\Local-VotV_Haunt'
        New-Item -ItemType Directory -Force (Join-Path $dst 'Scripts') | Out-Null
        Copy-Item (Join-Path $src 'Scripts\main.lua') (Join-Path $dst 'Scripts\main.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\interference.lua') (Join-Path $dst 'Scripts\interference.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\interference_mesh.lua') (Join-Path $dst 'Scripts\interference_mesh.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\more.lua') (Join-Path $dst 'Scripts\more.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\reactive.lua') (Join-Path $dst 'Scripts\reactive.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\tease.lua') (Join-Path $dst 'Scripts\tease.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\nightfall.lua') (Join-Path $dst 'Scripts\nightfall.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\heat.lua') (Join-Path $dst 'Scripts\heat.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\caught.lua') (Join-Path $dst 'Scripts\caught.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\stakes.lua') (Join-Path $dst 'Scripts\stakes.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\fnaf.lua') (Join-Path $dst 'Scripts\fnaf.lua') -Force
        Copy-Item (Join-Path $src 'Scripts\where.lua') (Join-Path $dst 'Scripts\where.lua') -Force   # 1.9.56
        Copy-Item (Join-Path $src 'Scripts\paused.lua') (Join-Path $dst 'Scripts\paused.lua') -Force   # 1.9.63
        Copy-Item (Join-Path $src 'Scripts\radar.lua') (Join-Path $dst 'Scripts\radar.lua') -Force   # 1.9.73
        Copy-Item (Join-Path $src 'Scripts\camera.lua') (Join-Path $dst 'Scripts\camera.lua') -Force   # 1.9.74
        Copy-Item (Join-Path $src 'Scripts\pain.lua') (Join-Path $dst 'Scripts\pain.lua') -Force   # 1.9.75
        Copy-Item (Join-Path $src 'Scripts\phone.lua') (Join-Path $dst 'Scripts\phone.lua') -Force   # 1.9.84
        if (Test-Path (Join-Path $src 'Scripts\sikke.lua')) { Copy-Item (Join-Path $src 'Scripts\sikke.lua') (Join-Path $dst 'Scripts\sikke.lua') -Force }
        New-Item -ItemType Directory -Force (Join-Path $dst 'assets') | Out-Null
        Copy-Item (Join-Path $src 'assets\*.png') (Join-Path $dst 'assets') -Force
        if (Test-Path (Join-Path $src 'assets\sikke')) { New-Item -ItemType Directory -Force (Join-Path $dst 'assets\sikke') | Out-Null; Copy-Item (Join-Path $src 'assets\sikke\*') (Join-Path $dst 'assets\sikke') -Force }
        if (Test-Path (Join-Path $src 'assets\phone')) { New-Item -ItemType Directory -Force (Join-Path $dst 'assets\phone') | Out-Null; Copy-Item (Join-Path $src 'assets\phone\*') (Join-Path $dst 'assets\phone') -Force }
        Copy-Item (Join-Path $src 'enabled.txt') (Join-Path $dst 'enabled.txt') -Force
        Write-Host "deployed: $dst"
        $n++
    }
}
Write-Host "Haunt deployed to $n profile(s). main.lua sha256: $((Get-FileHash (Join-Path $src 'Scripts\main.lua')).Hash.Substring(0,12))"
# List local mods in r2modman (mods.yml entry per Local-* folder; keeps r2modman's on/off switch). Close r2modman first.
$reg = Join-Path (Split-Path -Parent $root) 'Claude\scripts\r2-local-mods.py'
$py = Join-Path (Split-Path -Parent $root) 'Claude\.venv\Scripts\python.exe'
if (-not (Test-Path $py)) { $py = 'python' }
if (Test-Path $reg) { & $py -I $reg } else { Write-Host "r2-local-mods.py not found: Haunt will not show in r2modman's list." }
