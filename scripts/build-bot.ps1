# Builds dist\HauntBot\HauntBot.exe from bot\HauntBot.cs with the C# compiler that ships with Windows
# (.NET Framework 4.x, C# 5). No downloads, no packages.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "C# compiler not found at $csc (.NET Framework 4.x is part of Windows 10/11)" }
$out = Join-Path $root 'dist\HauntBot'
New-Item -ItemType Directory -Force $out | Out-Null
& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$(Join-Path $out 'HauntBot.exe')" /r:System.Web.Extensions.dll /r:System.IO.Compression.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Xaml.dll "/lib:$(Join-Path (Split-Path $csc) 'WPF')" /r:PresentationCore.dll /r:WindowsBase.dll (Join-Path $root 'bot\HauntBot.cs')
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
# Optional logo (fan art, credited in README): shown by the window when it sits next to the exe. Never in git.
$logo = Join-Path $root 'assets\haunter.png'
if (Test-Path $logo) { Copy-Item $logo (Join-Path $out 'haunter.png') -Force }
Write-Host "built: $(Join-Path $out 'HauntBot.exe')  sha256: $((Get-FileHash (Join-Path $out 'HauntBot.exe')).Hash.Substring(0,12))"
