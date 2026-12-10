# Builds dist\HauntBot\HauntBot.exe from bot\HauntBot.cs with the C# compiler that ships with Windows
# (.NET Framework 4.x, C# 5). No downloads, no packages.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "C# compiler not found at $csc (.NET Framework 4.x is part of Windows 10/11)" }
$out = Join-Path $root 'dist\HauntBot'
New-Item -ItemType Directory -Force $out | Out-Null
# Exe icon from the logo (assets\haunter.png, fan art credited in README).
# The .ico holds PNG images (256/48/32/16), which Windows Vista and later show.
$logo = Join-Path $root 'assets\haunter.png'
$iconArg = @()
if (Test-Path $logo) {
    Add-Type -AssemblyName System.Drawing
    $src = [System.Drawing.Image]::FromFile($logo)
    $imgs = foreach ($n in 256, 48, 32, 16) {
        $bmp = New-Object System.Drawing.Bitmap $n, $n
        $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'; $g.DrawImage($src, 0, 0, $n, $n); $g.Dispose()
        $ms = New-Object System.IO.MemoryStream; $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
        , @($n, $ms.ToArray())
    }
    $src.Dispose()
    $ico = New-Object System.IO.MemoryStream; $w = New-Object System.IO.BinaryWriter $ico
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$imgs.Count)
    $off = 6 + 16 * $imgs.Count
    foreach ($i in $imgs) {
        $b = [byte]($i[0] % 256)   # 256 is written as 0
        $w.Write($b); $w.Write($b); $w.Write([byte]0); $w.Write([byte]0); $w.Write([uint16]1); $w.Write([uint16]32)
        $w.Write([uint32]$i[1].Length); $w.Write([uint32]$off); $off += $i[1].Length
    }
    foreach ($i in $imgs) { $w.Write([byte[]]$i[1]) }
    $w.Flush()
    $icoPath = Join-Path $root 'dist\haunter.ico'
    [IO.File]::WriteAllBytes($icoPath, $ico.ToArray())
    $iconArg = @("/win32icon:$icoPath")
}
& $csc /nologo @iconArg /target:winexe /optimize+ /platform:anycpu "/out:$(Join-Path $out 'HauntBot.exe')" /r:System.Web.Extensions.dll /r:System.IO.Compression.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Xaml.dll "/lib:$(Join-Path (Split-Path $csc) 'WPF')" /r:PresentationCore.dll /r:WindowsBase.dll (Join-Path $root 'bot\HauntBot.cs') (Join-Path $root 'bot\PhoneGate.cs') (Join-Path $root 'bot\PhoneAlerts.cs')
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
# Optional logo (fan art, credited in README): shown by the window when it sits next to the exe.
if (Test-Path $logo) { Copy-Item $logo (Join-Path $out 'haunter.png') -Force }
Write-Host "built: $(Join-Path $out 'HauntBot.exe')  sha256: $((Get-FileHash (Join-Path $out 'HauntBot.exe')).Hash.Substring(0,12))"
