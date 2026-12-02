# Haunt (Voices of the Void mod)

Lets your friends scare you while you play Voices of the Void: sounds from somewhere around you, flickering
lights, doors, creepy items behind you, and many more scares you are better off not reading about (the full list
with spoilers is in [docs/SCARES.md](docs/SCARES.md)). Works in normal (flat) play and in VR.

Friends scare you through Discord (optional companion app, see below), or the mod scares you on its own at random
times. Every scare is time-limited, never hurts you, never touches story events and never deletes anything.

## Is this safe?

- **The game mod has no network code at all.** It is one readable Lua script (`mod/Scripts/main.lua`) run by
  UE4SS, the standard VotV mod loader. It only reads and writes small text files in the game's own save folder
  `%LOCALAPPDATA%\VotV\`: `haunt_settings.txt`, `haunt_inbox.txt`, `haunt_status.txt` and `haunt.log`.
- **The Discord companion (HauntBot) is optional and separate.** Only the player who hosts it runs it. It connects
  only to Discord (`gateway.discord.gg`, `discord.com`), only while its window is open, and only writes scare
  commands into `haunt_inbox.txt`. It also downloads the soundboard sounds friends play and the voice clips they
  attach (from `cdn.discordapp.com`, cached in `%LOCALAPPDATA%\VotV\haunt_sounds\`) and plays them with
  Windows' own media player. It never joins a voice call and never hears anyone's live voice. While a soundboard sound plays it can mute
  Discord's own audio in the Windows volume mixer for those seconds (toggle in the Haunt menu); no other app is touched.
  It asks for no Windows permissions and installs nothing. Its whole source is
  one file, `bot/HauntBot.cs`, and it is built with the C# compiler that comes with Windows.
- **Your bot token stays on your PC**, in `%LOCALAPPDATA%\VotV\haunt_discord.txt`. It is never logged, never
  uploaded anywhere except to Discord when the bot logs in, and never part of this repository or a release.
- **No scripts or .bat files** in the release. Check the files against `SHA256SUMS.txt` on the release page.
- Made with AI assistance (Claude), reviewed and tested in game by a human. MIT license.

## Install (players)

1. Install [r2modman](https://thunderstore.io/package/ebkr/r2modman/), pick Voices of the Void, make a profile.
2. Import `VotV_Haunt-<version>.zip` (Settings > Import local mod), or install Haunt from Thunderstore when it is
   there. r2modman also installs its one dependency, `unreal_shimloader` (UE4SS).
3. Press **Start modded**.

## Menus (every change saves at once)

- **Flat:** in game press **F7**. Up/Down pick a row, Left/Right change it, Enter presses it, F7 closes.
- **VR (with the VotV VR mod):** hold left grip + B > **Haunt**.

Both menus edit the same file. The main switches:

| Setting | Default | What it does |
|---|---|---|
| Haunt mod | off | Master switch. Off = only test buttons do anything. |
| Allow Discord friends | on | Off = Discord scares are refused. |
| Random scares | off | A random scare every few minutes, no Discord needed. |
| Surprise mode | on | Your menu shows numbers instead of what the newer scares are. Friends on Discord see names. |
| Fear budget / seconds per point / max per minute | 10 / 20 / 6 | Stops friends from spamming you. Big scares cost more. |
| Scare 1..25 | on | Turn single scare types off. |
| Discord soundboard / voice clips | on | Friends' soundboard sounds and voice clips play from a random spot around you. |
| PANIC | | Stops everything at once, puts lights and power back, turns Haunt off. |

Test buttons fire 3 seconds after you press them (time to close the menu) and skip the budget and cooldowns.

Scares never happen while the game is paused, loading, in a menu, while you sleep, dream, are dead, or use a
screen (terminal, keypad, mini game).

## Discord (optional)

Setup for the host and friends: [docs/DISCORD-SETUP.md](docs/DISCORD-SETUP.md). In short: make your own Discord
bot (5 minutes, free), start `HauntBot.exe`, paste the token once, give friends a role named **Haunter**.
Friends then use `/scare` or the button panel; only they see the answer.

## For developers

- `mod/`: the game mod (UE4SS Lua). `bot/`: HauntBot source. `docs/`: design, scare list, Discord setup.
- `scripts/deploy.ps1`: copies the mod into your r2modman VotV profiles (dev install).
- `scripts/build-bot.ps1`: builds `dist\HauntBot\HauntBot.exe` with Windows' own C# compiler.
- `scripts/pack.ps1`: builds the release zips and `SHA256SUMS.txt` in `dist\`.
- Inbox commands (one per line): `test <id>`, `panic`, `reload`, `fx <scare> [sound kind] [from=<who>] [id=<n>]`.
- Every game call follows the game's own code (decompiled with the VotV modding dumps): see docs/DESIGN.md.

## Credits

- Voices of the Void by MrDrNose (all sounds, figures and items used are the game's own).
- [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) and Thunderstore's `unreal_shimloader` (mod loading).
- Ideas from Phasmophobia (Kinetic Games), the Twitch game Daylight, Crowd Control and the VotV Chaos Mod.
- Discord API (discord.com/developers).
- HauntBot logo: Haunter fan art by [u/shadknight20](https://www.reddit.com/user/shadknight20/), lightly edited.
  Haunter is a Pokémon character (Nintendo / Game Freak). The logo is used with credit but without the artist's or
  Nintendo's permission, so it is kept out of this repository and out of the release zips by default; HauntBot shows
  two glowing eyes instead. Put your own `haunter.png` next to `HauntBot.exe` to show a logo.
