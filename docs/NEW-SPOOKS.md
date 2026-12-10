# NEW tag on new spooks

User rule (2026-12-10): in Discord, the HauntBot window and the Android app, a spook that is new in the current
build shows a yellow **\*NEW\*** before its name.

## Where it lives

- **One list:** `NewSpooks` in `bot/HauntBot.cs` (right under `Scares`): spook id -> version it was added.
  Nothing else holds the list.
- **Discord** can't colour text, so it shows a yellow square: `🟨 *NEW* Name` in buttons, slash-command choices,
  search lists and pot/vote lists; `🟨 **\*NEW\*** Name` in /haunt-search and discount card text.
- **HauntBot window:** Pick a scare page, bold yellow `*NEW*` (colour `NewYellow` 255,235,0) first on the button.
- **Android app:** gets the ids as `"new"` in the phone `info` answer (PhoneGate `PhInfo`); bold yellow `*NEW*` on the
  Pick a scare page and in fear pot/vote lists (`C.NewYellow`), and on Discord buttons whose label starts with the
  yellow square. An older app ignores the field; a newer app with an older HauntBot shows no tags.

## Release rule (every Haunt release, same version for bot, mod and app)

1. Add every spook this build adds: `{ "<id>", "<this version>" },`.
2. Run `powershell -File scripts\check-new-spooks.ps1` (pack.ps1 also runs it, as a warning). It flags:
   - **STALE**: added before the previous release (newest `v*` tag below this build's version). Remove it.
     So a spook is NEW in the build that adds it and the next release, then the tag goes.
     `-Keep N` widens that to N earlier releases if the user asks for longer.
   - **UNKNOWN** (id not in `Scares`) and **FUTURE** (version newer than this build): fix the entry.
3. Mention added/removed tags in the CHANGELOG line of the release.

## Exceptions

- 1.9.84 (user 2026-12-10): sk_mann (1.9.82) kept NEW once, so the check flags it STALE in 1.9.84 on purpose. Removed in 1.9.87 (with phone, 1.9.84: older than the last release v1.9.85).
