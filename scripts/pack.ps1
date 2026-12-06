# Release: dist\VotV_Haunt-<ver>.zip (Thunderstore / r2modman package), dist\HauntBot-<ver>.zip, dist\SHA256SUMS.txt.
# No .bat or script files go into either zip (release safety). Run scripts\build-bot.ps1 first.
# The HauntBot logo (fan art, credited in README) goes into the HauntBot zip and is the exe icon (build-bot.ps1).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$lua = Join-Path $root 'mod\Scripts\main.lua'
$ver = ([regex]::Match((Get-Content $lua -Raw), 'VERSION = "haunt ([0-9.]+)"')).Groups[1].Value
if (-not $ver) { throw 'version not found in main.lua' }
$dist = Join-Path $root 'dist'
$stage = Join-Path $dist 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }

# Thunderstore package: manifest.json, icon.png (256x256), README.md, CHANGELOG.md, mod\ (r2modman puts it in shimloader\mod\<package>\)
$pkg = Join-Path $stage 'VotV_Haunt'
New-Item -ItemType Directory -Force (Join-Path $pkg 'mod\Scripts') | Out-Null
Copy-Item $lua (Join-Path $pkg 'mod\Scripts\main.lua')
Copy-Item (Join-Path $root 'mod\Scripts\interference.lua') (Join-Path $pkg 'mod\Scripts\interference.lua')
Copy-Item (Join-Path $root 'mod\Scripts\interference_mesh.lua') (Join-Path $pkg 'mod\Scripts\interference_mesh.lua')
Copy-Item (Join-Path $root 'mod\Scripts\more.lua') (Join-Path $pkg 'mod\Scripts\more.lua')
Copy-Item (Join-Path $root 'mod\Scripts\reactive.lua') (Join-Path $pkg 'mod\Scripts\reactive.lua')
Copy-Item (Join-Path $root 'mod\Scripts\tease.lua') (Join-Path $pkg 'mod\Scripts\tease.lua')
Copy-Item (Join-Path $root 'mod\Scripts\nightfall.lua') (Join-Path $pkg 'mod\Scripts\nightfall.lua')
Copy-Item (Join-Path $root 'mod\Scripts\where.lua') (Join-Path $pkg 'mod\Scripts\where.lua')   # 1.9.56
Copy-Item (Join-Path $root 'mod\Scripts\heat.lua') (Join-Path $pkg 'mod\Scripts\heat.lua')
Copy-Item (Join-Path $root 'mod\Scripts\caught.lua') (Join-Path $pkg 'mod\Scripts\caught.lua')
Copy-Item (Join-Path $root 'mod\Scripts\stakes.lua') (Join-Path $pkg 'mod\Scripts\stakes.lua')
Copy-Item (Join-Path $root 'mod\Scripts\fnaf.lua') (Join-Path $pkg 'mod\Scripts\fnaf.lua')
New-Item -ItemType Directory -Force (Join-Path $pkg 'mod\assets') | Out-Null
Copy-Item (Join-Path $root 'mod\assets\*.png') (Join-Path $pkg 'mod\assets')
Copy-Item (Join-Path $root 'mod\enabled.txt') (Join-Path $pkg 'mod\enabled.txt')
Copy-Item (Join-Path $root 'README.md') (Join-Path $pkg 'README.md')
Copy-Item (Join-Path $root 'CHANGELOG.md') (Join-Path $pkg 'CHANGELOG.md')
$manifest = [ordered]@{
    name = 'VotV_Haunt'; version_number = $ver
    website_url = 'https://github.com/MasterRoshiHehe/VotV-Discord-Haunt'
    description = 'Friends scare you through Discord, or random scares on their own. Flat and VR. Game mod has no network code.'
    dependencies = @('Thunderstore-unreal_shimloader-1.1.7')
}
($manifest | ConvertTo-Json) | Set-Content (Join-Path $pkg 'manifest.json') -Encoding ascii
# icon drawn here so no image binary lives in git
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap 256, 256
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(255, 8, 8, 10))
$g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 200, 20, 20))), 78, 70, 30, 18)
$g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 200, 20, 20))), 148, 70, 30, 18)
$font = New-Object System.Drawing.Font 'Georgia', 40, ([System.Drawing.FontStyle]::Bold)
$fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = 'Center'
$g.DrawString('HAUNT', $font, (New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 220, 220, 220))), (New-Object System.Drawing.RectangleF 0, 150, 256, 70), $fmt)
$g.Dispose(); $bmp.Save((Join-Path $pkg 'icon.png'), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
$zip1 = Join-Path $dist "VotV_Haunt-$ver.zip"
if (Test-Path $zip1) { Remove-Item $zip1 }
Compress-Archive -Path (Join-Path $pkg '*') -DestinationPath $zip1

# HauntBot: exe + its source + setup guide
$exe = Join-Path $dist 'HauntBot\HauntBot.exe'
if (-not (Test-Path $exe)) { throw 'run scripts\build-bot.ps1 first' }
$bot = Join-Path $stage 'HauntBot'
New-Item -ItemType Directory -Force $bot | Out-Null
Copy-Item $exe $bot
Copy-Item (Join-Path $root 'bot\HauntBot.cs') $bot
Copy-Item (Join-Path $root 'docs\DISCORD-SETUP.md') (Join-Path $bot 'README.md')
Copy-Item (Join-Path $root 'LICENSE') $bot
Copy-Item (Join-Path $root 'docs\MULTIPLAYER.md') (Join-Path $bot 'MULTIPLAYER.md')
$logo = Join-Path $root 'assets\haunter.png'
if (Test-Path $logo) { Copy-Item $logo $bot }
$zip2 = Join-Path $dist "HauntBot-$ver.zip"
if (Test-Path $zip2) { Remove-Item $zip2 }
Compress-Archive -Path (Join-Path $bot '*') -DestinationPath $zip2

$lines = foreach ($f in @($zip1, $zip2, $exe, $lua)) { "$((Get-FileHash $f -Algorithm SHA256).Hash.ToLower())  $(Split-Path $f -Leaf)" }
$lines | Set-Content (Join-Path $dist 'SHA256SUMS.txt') -Encoding ascii
Remove-Item $stage -Recurse -Force
Write-Host "release $ver in ${dist}:"; $lines | ForEach-Object { Write-Host "  $_" }
