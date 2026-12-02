# Sharing Haunt safely (maintainer notes)

Goal: a friend who has never used AI tools can install Haunt with normal, well-known steps, and nothing gets
flagged as a virus.

## Short version

1. **The game mod needs no .exe from us at all.** Publish `VotV_Haunt-<ver>.zip` on Thunderstore (Voices of the
   Void community). Your friend installs **r2modman** (the standard, widely used open-source mod manager), clicks
   *Online*, searches *Haunt*, *Download*, then *Start modded*. r2modman is the install wizard. It also shows
   updates for the mod by itself. Until it is on Thunderstore: *Settings > Import local mod* with the zip from the
   GitHub release.
2. **HauntBot is only for the person being haunted, and only if they want Discord scares.** Friends who do the
   scaring only use Discord. Random scares work without HauntBot.
3. **HauntBot comes from GitHub Releases, built by GitHub, not on your PC.** Push a tag (`git tag v1.6.0`,
   `git push origin v1.6.0`). `.github/workflows/release.yml` builds it on GitHub's Windows machine from the public
   source, attaches the zips and `SHA256SUMS.txt`, and adds a build provenance attestation. The public build log
   shows exactly what went in.
4. **No custom install wizard for now.** An installer is just another unsigned .exe. It gets the same warnings and
   is often flagged *more*, not less. HauntBot is one portable .exe that installs nothing.

## Why the old tool got flagged (likely, not proven)

Antivirus programs judge new, unsigned .exe files that almost nobody has run yet ("low reputation"). Small
programs that download files or start other programs look like droppers to the AI-based scanners, which name them
generic labels like `Wacatac` or `Trojan:Win32/...!ml`. A zip doesn't change that. Things that make it worse:
packers or obfuscators, self-extracting archives, `.bat` or PowerShell launchers, `-ExecutionPolicy Bypass`, and
downloading and running code. Haunt avoids all of them. HauntBot is plain C# built with Windows' own compiler. The
release zips contain no scripts.

## What your friend will see, and what to tell him

- **Windows SmartScreen** ("Windows protected your PC") on the first start of HauntBot.exe: *More info > Run
  anyway*. This shows for every unsigned program from the internet until enough people have run it. It is not a
  virus finding.
- **If Defender or another antivirus flags it:** don't tell him to turn the antivirus off. Instead:
  1. Look the file up on VirusTotal by its SHA-256 (from `SHA256SUMS.txt`): `https://www.virustotal.com/gui/file/<sha256>`.
     Put that link in the release notes, so he can see how many scanners flag it.
  2. Report a false positive to Microsoft: https://www.microsoft.com/wdsi/filesubmission ("Software developer",
     "incorrectly detected"). It is free and usually takes a few days. Other vendors have similar forms.

## Code signing (the real fix for warnings; not needed to start)

| Option | Cost | Notes |
|---|---|---|
| Unsigned + GitHub build + SHA-256 + VirusTotal link | free | What we do now. SmartScreen warning on first run. |
| SignPath Foundation (signpath.org) | free for open-source | Signs builds made by GitHub Actions. Needs an OSI license (MIT is fine) and an application they review. Best next step if flags keep happening. |
| Microsoft Trusted Signing (Azure) | about $10 per month | Identity check, and not every country or individual is accepted. Check their current rules. |
| Classic OV/EV certificate | about $200–500 per year | Since 2024 even EV no longer skips SmartScreen right away. Not worth it here. |

## HauntBot update button

Off by default, a tick box in the window ("Check for updates (github.com)"). When it's on, HauntBot asks
`api.github.com` once per start for this project's newest release number and changelog. Nothing about the user is
sent: no token, no ids, no telemetry. If there is a newer one, green *Update available: x.y.z* text shows over an
*Update now* button.

Pressing it shows the version and changelog and asks Yes/No. On Yes it downloads `HauntBot-<ver>.zip` and
`SHA256SUMS.txt` from that release and checks the zip and the exe inside against the list. Only then does it swap
the exe (the old one becomes `HauntBot.old.exe` and is deleted on the next start) and restart. A failed check
changes nothing. Limit: the hash list comes from the same release, so it catches broken or swapped downloads, not
a stolen GitHub account. Code signing would cover that too.

The game mod is updated by r2modman (Thunderstore), not by HauntBot.

## Release checklist

1. Bump `VERSION` in `mod/Scripts/main.lua` and `Version` + `AssemblyVersion` in `bot/HauntBot.cs`. Add a
   `## x.y.z` section to `CHANGELOG.md`.
2. Commit, push `main`, then `git tag vx.y.z` and `git push origin vx.y.z`. The workflow makes the release.
3. Add the VirusTotal link for `HauntBot.exe` to the release notes.
4. Upload `VotV_Haunt-x.y.z.zip` from the release to Thunderstore.
