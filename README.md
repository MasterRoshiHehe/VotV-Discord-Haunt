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
  It asks for no Windows permissions and installs nothing. **"Start with the game" is on by default** (untick it
  in HauntBot's window): HauntBot then adds one visible Windows startup entry, `HauntBot` (see Task Manager >
  Startup apps, where you can also turn it off), in your own user's Run list (`HKCU\...\CurrentVersion\Run`).
  At Windows start it waits hidden in the tray with no network use, connects to Discord only while Voices of the
  Void runs, and disconnects and hides again when the game closes. Right-click the tray icon to open or quit it.
  The game mod never starts HauntBot. If you'd rather not have a startup entry, untick it and start HauntBot
  yourself before playing. **Update check** ("Check for updates", on by default since 1.9.20, untick it to stop):
  HauntBot asks `api.github.com` for this project's newest version number at start and every 6 hours (nothing
  about you is sent). If HauntBot or the Haunt mod is older, a red bar shows across the top of its window (and a
  tray message if it waits in the tray). Nothing is downloaded until you press *Update now* (or the red bar) and say
  Yes. Then it downloads only from this project's own GitHub release, checks every file against the release's
  `SHA256SUMS.txt`, and updates:
  - HauntBot itself (then it restarts), and
  - the Haunt mod in your mod manager profile. HauntBot finds it in r2modman's or Thunderstore Mod Manager's
    usual folder, or you pick the profile with *Mod folder...* (r2modman: Settings > Browse profile folder).
    The old mod files are copied to `%LOCALAPPDATA%\VotV\haunt_mod_backup` first, and put back if anything fails.
    The game uses the new mod from its next start.
  The game mod itself still has no network code: only HauntBot downloads. HauntBot's whole source is
  two files, `bot/HauntBot.cs` and `bot/PhoneGate.cs`, built with the C# compiler that comes with Windows.
  Its *Player board* opens no port, no web page and no new connection. If you make a private Discord channel named
  `haunt-bus`, every player's HauntBot keeps one message there with its game's state (online, Haunt on/off, Spook
  Points, cooldowns, asleep/paused), and board scares travel there as short bot messages that are deleted after use.
  Only people who can see that channel see them; no token, file path or Discord user data is in them.
- **Phone app (Haunt Companion, optional, off by default).** Friends can scare you from an Android phone directly if
  you tick *Phone app* in HauntBot's window (button *Phone app*). Then HauntBot keeps one outgoing connection to the
  Haunt relay (`haunt-relay.votvhaunt.workers.dev`, a small open-source program in `relay/` on Cloudflare) and
  answers phone commands exactly like Discord's slash commands: same role check, blocks, prices and cooldowns
  (no PANIC: only the player can press it). If you leave it off, a friend's phone can still reach you through *their own* HauntBot, which passes the scare on in
  #haunt-bus like its window does (their Spook Points, your HauntBot's usual checks; no voice clips or sounds that way). Your bot token never leaves your PC. The relay key in `%LOCALAPPDATA%\VotV\haunt_phone.txt` only lets
  HauntBot join that relay. Phones log in with Discord (only your name and server list, scopes `identify guilds`);
  the relay keeps no Discord token. Controlling *your own* HauntBot from the phone (the *Your PC* page) needs a
  6-digit code shown in your HauntBot window. The app (`android/`) is built by GitHub from this repository and
  checks its own updates against `SHA256SUMS.txt`; it talks only to the relay, `discord.com` (login page) and
  `github.com` (update check, on by default like HauntBot's; untick it on the app's You page).
- **Your bot token stays on your PC**, in `%LOCALAPPDATA%\VotV\haunt_discord.txt`. It is never logged, never
  uploaded anywhere except to Discord when the bot logs in, and never part of this repository or a release. The one
  exception is your choice: to haunt several players with one bot, you give the token to those friends
  ([docs/MULTIPLAYER.md](docs/MULTIPLAYER.md) explains what that allows and how to reset it).
- **No scripts or .bat files** in the release, no packers, no installer. Every release is built by GitHub from the
  public source in this repository (the build log is public). Check the files against `SHA256SUMS.txt` on the
  release page.
- **Windows may say "Windows protected your PC"** the first time you start HauntBot.exe. That shows for any new
  program that isn't code-signed: *More info > Run anyway*. More in [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md).
- Made with AI assistance (Claude), reviewed and tested in game by a human. MIT license.

## Install (players)

The game mod is installed with r2modman, the usual mod manager for this game. No .exe from this project is needed.

1. Install [r2modman](https://github.com/ebkr/r2modmanPlus/releases), pick Voices of the Void, make a profile.
2. Download `VotV_Haunt-<version>.zip` from this project's [Releases](../../releases) page. In r2modman:
   *Settings > Import local mod*, pick that zip. r2modman also installs its one dependency, `unreal_shimloader` (UE4SS).
3. Press **Start modded**. In game, F7 opens the Haunt menu: turn **Haunt mod** on.

Only if you want friends to scare you through Discord: download `HauntBot-<version>.zip` from
[Releases](../../releases), unzip it anywhere and start `HauntBot.exe` (setup: [docs/DISCORD-SETUP.md](docs/DISCORD-SETUP.md)).
Friends who do the scaring need nothing but Discord.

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
| Spook Points wallet / seconds per point / max per minute | 10 / 600 / 6 | Stops friends from spamming you. Big scares cost more. Every friend has one wallet for every player they haunt, kept across restarts (1.9.36). |
| Scare 1..27 | on | Turn single scare types off. |
| Discord soundboard / voice clips | on | Friends' soundboard sounds and voice clips play from a random spot around you. |
| PANIC | | Stops every running and waiting scare at once and puts lights and power back. Haunt stays on. Only the player can press it (not from Discord). |

Test buttons fire 3 seconds after you press them (time to close the menu) and skip the budget and cooldowns.

Scares never happen while the game is paused, loading, in a menu, while you sleep, dream, are dead, or use a
screen (terminal, keypad, mini game).

## Discord (optional)

Setup for the host and friends: [docs/DISCORD-SETUP.md](docs/DISCORD-SETUP.md). In short: make your own Discord
bot (5 minutes, free), start `HauntBot.exe`, paste the token once, give friends a role named **Haunter**.
Friends then use `/spook` (search every scare by a word, any price), `/spook1` to `/spook10` (one command per price: `/spook1` costs 1 Spook Point, `/spook10` the most), `/spook-random`, or the button panel; only they see the answer.

Out-of-date popup in the game: when HauntBot's update check finds a newer version, or the mod and HauntBot
versions differ, the game shows one popup per session through the game's own hint popup (its Popups setting must
be on). It starts with the player name you typed in HauntBot. Only HauntBot goes online; the game mod never does.
Turn it off in the game: F7 > Out-of-date notice in game.

HauntBot and the mod share one version number. When the game runs, HauntBot checks the mod's version and says in its
log if one of the two needs updating (also right after HauntBot's own Update now).

Several players at once, one bot: [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md).

## Something broke?

Press **Bug report** in the HauntBot window: it saves one text file on the desktop (versions, settings, recent logs,
crash records; user name and tokens masked, nothing uploaded). Send that file.

## For developers

- `mod/`: the game mod (UE4SS Lua). `bot/`: HauntBot source. `docs/`: design, scare list, Discord setup.
- `scripts/deploy.ps1`: copies the mod into your r2modman VotV profiles (dev install).
- `scripts/build-bot.ps1`: builds `dist\HauntBot\HauntBot.exe` with Windows' own C# compiler.
- `scripts/pack.ps1`: builds the release zips and `SHA256SUMS.txt` in `dist\`.
- Releases: push a tag `vX.Y.Z`; `.github/workflows/release.yml` builds and publishes on GitHub. Checklist and
  code-signing notes: [docs/DISTRIBUTION.md](docs/DISTRIBUTION.md).
- Inbox commands (one per line): `test <id>`, `panic`, `reload`, `fx <scare> [sound kind] [from=<who>] [id=<n>]`.
- Every game call follows the game's own code (decompiled with the VotV modding dumps): see docs/DESIGN.md.

## Credits

- Voices of the Void by MrDrNose (all sounds, figures and items used are the game's own, except the scare 42 model and Sikke).
- Scare 42 tall figure model: Noah Summers, [nsmmrs.itch.io/slender-man-character-model](https://nsmmrs.itch.io/slender-man-character-model) (free for any use).
- Sikke model: made by [Alexander Gjerdevik](https://www.instagram.com/alexander.gjerdevik/). Sikke's animations: Adobe [Mixamo](https://www.mixamo.com).
- [RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) and Thunderstore's `unreal_shimloader` (mod loading).
- Ideas from Phasmophobia (Kinetic Games), the Twitch game Daylight, Crowd Control and the VotV Chaos Mod.
- Discord API (discord.com/developers).
- Phone money jingles (Upgrade, Promo, Success): sound files supplied by the project owner (source to be added).
- Haunt Companion font: [Creepster](https://fonts.google.com/specimen/Creepster) by Sideshow (SIL Open Font License 1.1).
- HauntBot logo: Haunter fan art by [u/shadknight20](https://www.reddit.com/user/shadknight20/), lightly edited.
  Haunter is a Pokémon character (Nintendo / Game Freak). The logo is used with credit but without the artist's or
  Nintendo's permission. It is HauntBot's icon and window logo (`assets/haunter.png`). Without `haunter.png` next to
  `HauntBot.exe` the window shows two glowing eyes instead.
