# NEW tag release check (user rule 2026-12-10, docs/NEW-SPOOKS.md).
# Reads HauntBot.cs NewSpooks (id -> version added) and the git release tags, and flags:
#  - STALE: added before the previous release (the newest v* tag below this build's Version) -> remove the entry
#  - UNKNOWN: id not in the Scares list; FUTURE: version newer than this build
# -Keep N: how many earlier releases still count as new (default 1 = this build + the previous release).
# -Strict: exit 1 when anything is flagged (pack.ps1 runs it without -Strict, as a warning).
param([int]$Keep = 1, [switch]$Strict)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$cs = Get-Content -Raw -Encoding UTF8 (Join-Path $root 'bot\HauntBot.cs')
function V([string]$s) { try { [version]($s.TrimStart('v')) } catch { $null } }
$cur = V ([regex]::Match($cs, 'const string Version = "([0-9.]+)"').Groups[1].Value)
$block = [regex]::Match($cs, '(?s)NewSpooks = new Dictionary<string, string> \{(.*?)\};').Groups[1].Value
$entries = [regex]::Matches($block, '\{\s*"([a-z0-9_]+)",\s*"([0-9.]+)"\s*\}') | ForEach-Object { [pscustomobject]@{ Id = $_.Groups[1].Value; Ver = V $_.Groups[2].Value } }
$ids = [regex]::Matches(([regex]::Match($cs, '(?s)static readonly string\[\]\[\] Scares = \{(.*?)\n    \};').Groups[1].Value), 'new\[\] \{ "([a-z0-9_]+)"') | ForEach-Object { $_.Groups[1].Value }
$tags = @(git -C $root tag -l 'v*' 2>$null | ForEach-Object { V $_ } | Where-Object { $_ -and $_ -lt $cur } | Sort-Object -Descending)
$bad = 0
Write-Host "NEW tag check: build $cur, $($entries.Count) new spook(s)."
if ($tags.Count -lt $Keep) { Write-Host "  No release tags found (shallow clone?): skipped the age check." }
else {
    $prev = $tags[$Keep - 1]
    Write-Host "  Spooks added before $prev are not new any more."
    foreach ($e in $entries) { if ($e.Ver -lt $prev) { Write-Warning "STALE: $($e.Id) (added $($e.Ver)) - remove it from NewSpooks"; $bad++ } }
}
foreach ($e in $entries) {
    if ($ids -notcontains $e.Id) { Write-Warning "UNKNOWN: $($e.Id) is not in the Scares list"; $bad++ }
    if ($e.Ver -gt $cur) { Write-Warning "FUTURE: $($e.Id) says $($e.Ver), this build is $cur"; $bad++ }
}
if ($bad -eq 0) { Write-Host "  OK: $(($entries | ForEach-Object { "$($_.Id) $($_.Ver)" }) -join ', ')" }
if ($Strict -and $bad -gt 0) { exit 1 }
